// Prueba firestore.rules contra el emulador de este computador (R36.6). No toca el proyecto real.
//
//   npm run test:rules
//
// Ana crea un reto, Beto entra con el código e Iris no está en el grupo.
import { initializeApp } from 'firebase/app';
import {
  collection, connectFirestoreEmulator, deleteDoc, doc, getDoc, getDocs, getFirestore, query, runTransaction, setDoc, setLogLevel, terminate, updateDoc, where, writeBatch,
} from 'firebase/firestore';

setLogLevel('silent');
const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080').split(':');
const opened = [];

/** Una sesión de esa persona, o sin sesión si es null. */
function as(uid) {
  const db = getFirestore(initializeApp({ projectId: 'demo-nutricion', apiKey: 'demo' }, `${uid ?? 'nadie'}-${opened.length}`));
  connectFirestoreEmulator(db, host, Number(port), uid ? { mockUserToken: { sub: uid } } : {});
  opened.push(db);
  return db;
}

const ana = as('ana'), beto = as('beto'), iris = as('iris'), nadie = as(null);
const code = 'ABCD2345';
const reto = { name: 'Enero en movimiento', metric: 'sessions', target: 40, from: '2027-01-04', to: '2027-01-31', owner: 'ana', together: true };
const challenge = (db, c = code) => doc(db, 'challenges', c);
const member = (db, uid, c = code) => doc(db, 'challenges', c, 'members', uid);
const members = (db, c = code) => collection(db, 'challenges', c, 'members');

let failed = 0, passed = 0;
async function check(name, expected, action) {
  let result = 'permitido', detail = '';
  try {
    await action();
  } catch (e) {
    result = e.code === 'permission-denied' ? 'rechazado' : `error ${e.code ?? e}`;
    detail = e.message;
  }
  if (result === expected) passed++;
  else {
    failed++;
    console.error(`FALLA  ${name}: se esperaba ${expected} y fue ${result}. ${detail.slice(0, 300)}`);
  }
}
const allows = (name, action) => check(name, 'permitido', action);
const denies = (name, action) => check(name, 'rechazado', action);

const create = (db, data = reto, c = code, uid = data.owner) => runTransaction(db, async (tx) => {
  await tx.get(challenge(db, c));
  tx.set(challenge(db, c), data);
  tx.set(member(db, uid, c), { name: 'Ana', value: 0 });
});

// --- Crear ---
await denies('sin sesión no se crea', () => create(nadie, { ...reto, owner: 'nadie' }));
await denies('no se crea a nombre de otra persona', () => create(beto, reto, code, 'beto'));
for (const [why, change] of [
  ['con un dato de más', { email: 'ana@example.com' }],
  ['sin nombre', { name: '' }],
  ['con un nombre larguísimo', { name: 'x'.repeat(81) }],
  ['con una meta de peso', { metric: 'weight' }],
  ['con una meta en cero', { target: 0 }],
  ['con una meta con decimales', { target: 1.5 }],
  ['con una fecha que no es fecha', { from: 'mañana' }],
  ['que termina antes de empezar', { to: '2026-12-01' }],
  ['sin decir si es entre todos', { together: 'sí' }],
]) await denies(`no se crea un reto ${why}`, () => create(ana, { ...reto, ...change }));
await denies('no se crea sin un campo', () => { const { together: _, ...rest } = reto; return create(ana, rest); });
for (const bad of ['abcd2345', 'ABCD234', 'ABCD23456', 'ABCD-234', 'ABCDO345', 'ABCD1345']) {
  await denies(`no se crea con el código ${bad}`, () => create(ana, reto, bad));
}
await denies('no se entra a un reto que no existe', () => setDoc(member(beto, 'beto', 'ZZZZ9999'), { name: 'Beto', value: 0 }));
await allows('Ana crea el reto y queda dentro', () => create(ana));
await denies('nadie lo vuelve a crear encima', () => create(iris, { ...reto, owner: 'iris' }, code, 'iris'));

// --- La invitación ---
await allows('con el código se ve la invitación', () => getDoc(challenge(beto)));
await denies('sin sesión, no', () => getDoc(challenge(nadie)));
await denies('no se pueden listar los retos', () => getDocs(collection(iris, 'challenges')));
await denies('ni buscarlos por quien los creó', () => getDocs(query(collection(iris, 'challenges'), where('owner', '==', 'ana'))));
await denies('ni siquiera los propios', () => getDocs(query(collection(ana, 'challenges'), where('owner', '==', 'ana'))));

// --- El grupo (R36.6) ---
await denies('quien tiene el código y no ha entrado no ve al grupo', () => getDocs(members(beto)));
await denies('ni a una persona', () => getDoc(member(beto, 'ana')));
await allows('Beto entra', () => setDoc(member(beto, 'beto'), { name: 'Beto', value: 2 }));
await allows('y ve al grupo', async () => {
  const found = (await getDocs(members(beto))).docs.map((d) => d.id).sort().join();
  if (found !== 'ana,beto') throw new Error(`vio a ${found}`);
});
await allows('Ana también', () => getDocs(members(ana)));
await denies('Iris, no', () => getDocs(members(iris)));
await denies('Iris no cambia la cifra de Ana', () => updateDoc(member(iris, 'ana'), { value: 99 }));
await denies('Beto tampoco', () => updateDoc(member(beto, 'ana'), { value: 99 }));
await denies('ni Ana la de Beto', () => updateDoc(member(ana, 'beto'), { value: 0 }));
await denies('ni entra por otra persona', () => setDoc(member(ana, 'iris'), { name: 'Iris', value: 0 }));

// --- Solo un nombre y una cifra (R36.3, R36.4) ---
await allows('Beto actualiza su cifra', () => updateDoc(member(beto, 'beto'), { name: 'Beto', value: 3.5 }));
for (const [why, data] of [
  ['su peso', { name: 'Beto', value: 3, weight: 80 }],
  ['una lista', { name: 'Beto', value: [1, 2] }],
  ['una cifra negativa', { name: 'Beto', value: -1 }],
  ['un nombre vacío', { name: '', value: 1 }],
  ['un nombre larguísimo', { name: 'x'.repeat(49), value: 1 }],
  ['solo la cifra', { value: 1 }],
]) await denies(`no se puede guardar ${why}`, () => setDoc(member(beto, 'beto'), data));
await allows('un nombre de 24 emojis cabe', () => setDoc(member(beto, 'beto'), { name: '🦦'.repeat(24), value: 4 }));

// --- La meta no cambia ---
await denies('Ana no cambia la meta', () => updateDoc(challenge(ana), { target: 10 }));
await denies('Beto no se queda con el reto', () => updateDoc(challenge(beto), { owner: 'beto' }));
await denies('no se lo pasa a alguien de afuera', () => updateDoc(challenge(ana), { owner: 'iris' }));
await denies('ni cambia algo más al pasarlo', () => updateDoc(challenge(ana), { owner: 'beto', name: 'Otro' }));

// --- Salir y terminar (R36.5) ---
await denies('Beto no termina el reto de Ana', () => deleteDoc(challenge(beto)));
await denies('Beto no saca a Ana', () => deleteDoc(member(beto, 'ana')));
await denies('Iris no saca a nadie', () => deleteDoc(member(iris, 'beto')));
await allows('Beto sale', () => deleteDoc(member(beto, 'beto')));
await denies('y ya no ve al grupo', () => getDocs(members(beto)));
await allows('puede volver con el código', () => setDoc(member(beto, 'beto'), { name: 'Beto', value: 0 }));
await allows('Ana puede sacarlo', () => deleteDoc(member(ana, 'beto')));
await allows('Beto vuelve', () => setDoc(member(beto, 'beto'), { name: 'Beto', value: 0 }));
await allows('Ana sale y Beto queda a cargo', () => {
  const batch = writeBatch(ana);
  batch.update(challenge(ana), { owner: 'beto' });
  batch.delete(member(ana, 'ana'));
  return batch.commit();
});
await denies('Ana ya no puede terminarlo', () => deleteDoc(challenge(ana)));
await allows('Beto lo termina para todos', async () => {
  const batch = writeBatch(beto);
  for (const d of (await getDocs(members(beto))).docs) batch.delete(d.ref);
  batch.delete(challenge(beto));
  await batch.commit();
});
await allows('y no queda nada', async () => {
  if ((await getDoc(challenge(beto))).exists()) throw new Error('sigue existiendo');
});

// --- Lo de siempre sigue igual ---
await allows('cada persona lee lo suyo', () => getDoc(doc(ana, 'users/ana/settings/groups')));
await denies('y no lo de otra', () => getDoc(doc(beto, 'users/ana/settings/groups')));
await denies('ni sus comidas', () => getDocs(collection(beto, 'users/ana/diary')));

await Promise.all(opened.map((db) => terminate(db)));
console.log(`Reglas: ${passed} bien, ${failed} mal.`);
process.exit(failed ? 1 : 0);
