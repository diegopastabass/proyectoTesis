/// Los retos en grupo (R36): en cuáles está la persona, cómo va cada uno y su cifra, que se calcula
/// aquí y es lo único que se envía.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../core/common/date.dart';
import '../core/groups/group_challenge.dart';
import '../data/repositories.dart';
import 'cardio_providers.dart';
import 'plan_providers.dart';
import 'providers.dart';

/// Retos en marcha a la vez: cada uno mantiene una consulta abierta.
const maxGroups = 5;

/// Días después del final en que la app borra las cifras (RNF-23).
const groupKeptDays = 30;

List<JoinedGroup> _joined(Map<String, dynamic> doc) => [for (final g in doc['groups'] is List ? doc['groups'] as List : const []) ?JoinedGroup.fromMap(g)];

/// Los retos en que participa, en el orden en que entró.
final joinedGroupsProvider = Provider<List<JoinedGroup>>((ref) => _joined(ref.watch(settingsDocProvider(SettingsDoc.groups)).value ?? const {}));

/// El último nombre que usó, para no volver a escribirlo.
final groupNameProvider = Provider<String>((ref) => switch (ref.watch(settingsDocProvider(SettingsDoc.groups)).value?['name']) { final String s => s, _ => '' });

/// Un reto por su código; null si ya no existe. Se vuelve a pedir al entrar de nuevo y con otra cuenta:
/// la base corta la consulta de quien no puede ver algo.
final groupChallengeProvider = StreamProvider.autoDispose.family<GroupChallenge?, String>((ref, code) => _repo(ref).watch(code));

/// Quienes participan; null si la persona ya no está dentro.
final groupMembersProvider = StreamProvider.autoDispose.family<List<GroupMember>?, String>((ref, code) => _repo(ref).watchMembers(code));

GroupRepository _repo(Ref ref) {
  ref.watch(sessionUserProvider.select((u) => u?.uid));
  return ref.watch(backendProvider).groups;
}

/// Un reto con su grupo; `gone` si lo terminaron o la sacaron.
class GroupState {
  const GroupState({required this.joined, this.progress, this.gone = false});

  final JoinedGroup joined;
  final GroupProgress? progress;
  final bool gone;
}

final groupStateProvider = Provider.autoDispose.family<GroupState?, String>((ref, code) {
  final joined = ref.watch(joinedGroupsProvider).where((g) => g.code == code).firstOrNull;
  if (joined == null) return null;
  final challenge = ref.watch(groupChallengeProvider(code)), members = ref.watch(groupMembersProvider(code));
  if (challenge.hasValue && challenge.value == null || members.hasValue && members.value == null) return GroupState(joined: joined, gone: true);
  final g = challenge.value, m = members.value;
  return GroupState(joined: joined, progress: g == null || m == null ? null : GroupProgress(g, m));
});

/// Todos los retos de la persona, con su grupo.
final groupStatesProvider = Provider<List<GroupState>>((ref) => [for (final g in ref.watch(joinedGroupsProvider)) ?ref.watch(groupStateProvider(g.code))]);

/// La cifra de la persona con lo que hay en este teléfono; null mientras algo carga.
double? _myValue(T Function<T>(ProviderListenable<T> provider) read, GroupChallenge g) {
  final workouts = read(workoutsProvider).value, cardio = read(cardioActivitiesProvider).value, days = read(loggedDaysProvider).value;
  if (workouts == null || cardio == null || days == null) return null;
  // Sin saber si hay plan no se sabe qué era una semana completa.
  if (g.metric == GroupMetric.fullWeeks && !read(weeklyPlanProvider).hasValue) return null;
  return groupValue(
    g,
    today: read(todayProvider),
    workouts: workouts,
    cardio: cardio,
    days: days,
    fullWeek: (monday) => switch (read(weekProgressProvider(monday))) { final p? when p.expected > 0 => p.doneCount >= p.expected, _ => null },
  );
}

/// Lo que «Hoy» muestra de los retos: los que están en marcha y no se silenciaron.
final todayGroupsProvider = Provider<List<GroupProgress>>((ref) {
  final today = ref.watch(todayProvider);
  return [
    for (final s in ref.watch(groupStatesProvider))
      if (s.progress case final p? when !s.joined.muted && p.challenge.started(today) && !p.challenge.ended(today)) p,
  ];
});

/// El reto cumplido que aún no se celebra en este teléfono (R36.7). Una semana después ya no es noticia.
final groupDoneProvider = Provider<GroupProgress?>((ref) => [
      for (final s in ref.watch(groupStatesProvider))
        if (s.progress case final p? when p.done && !s.joined.celebrated && !s.joined.muted && daysBetween(p.challenge.to, ref.watch(todayProvider)) <= 7) p,
    ].firstOrNull);

/// La víspera del final de cada reto en marcha sin silenciar: su fecha y lo que se avisa.
final groupEndsProvider = Provider<List<({String date, String code, String name})>>((ref) => [
      for (final p in ref.watch(todayGroupsProvider))
        if (!p.done) (date: addDays(p.challenge.to, -1), code: p.challenge.code, name: p.challenge.name),
    ]);

/// Lo que falta enviar: las cifras que ya no son las que ve el grupo, y los retos que terminaron hace
/// un mes, de los que se borra lo compartido.
typedef GroupPending = ({List<(String code, GroupMember me)> updates, List<String> expired});

final groupPendingProvider = Provider<GroupPending>((ref) {
  final uid = ref.watch(sessionUserProvider)?.uid, today = ref.watch(todayProvider);
  final updates = <(String, GroupMember)>[], expired = <String>[];
  for (final s in uid == null ? const <GroupState>[] : ref.watch(groupStatesProvider)) {
    final p = s.progress;
    if (p == null) continue;
    final g = p.challenge, me = p.members.where((m) => m.id == uid).firstOrNull;
    if (daysBetween(g.to, today) > groupKeptDays) {
      expired.add(g.code);
    } else if (me != null && g.open(today)) {
      final value = _myValue(ref.watch, g);
      if (value != null && value != me.value) updates.add((g.code, GroupMember(id: me.id, name: me.name, value: value)));
    }
  }
  return (updates: updates, expired: expired);
});

// ---------------------------------------------------------------------------
// Acciones
// ---------------------------------------------------------------------------

class GroupActions {
  GroupActions(this._ref);

  final Ref _ref;

  String get _uid => _ref.read(sessionUserProvider)!.uid;

  GroupRepository get _groups => _ref.read(backendProvider).groups;

  /// Lo último que se envió a cada reto: si la base lo rechaza, no se insiste con lo mismo.
  final _sent = <(String uid, String code), double>{};

  Future<void> _sending = Future.value();

  /// Envía lo pendiente, de a un envío. Lo llama `NotificationHost` cada vez que cambia. Lo que falla
  /// no frena al resto: queda registrado y se vuelve a intentar con la próxima cifra.
  Future<void> send(GroupPending pending) => _sending = _sending.then((_) async {
        final uid = _ref.read(sessionUserProvider)?.uid;
        for (final code in uid == null ? const <String>[] : pending.expired) {
          if (_ref.read(joinedGroupsProvider).any((g) => g.code == code)) await leave(code).catchError((Object _) {});
        }
        for (final (code, me) in pending.updates) {
          if (me.id != uid || _sent[(me.id, code)] == me.value) continue;
          _sent[(me.id, code)] = me.value;
          await _groups.update(code, me).catchError((Object _) {});
        }
      });

  Future<void> _list(List<JoinedGroup> Function(List<JoinedGroup> own) change, {String? name}) async {
    final doc = await readSettingsDoc(_ref, SettingsDoc.groups);
    await saveSettingsDoc(_ref, SettingsDoc.groups, {...doc, 'name': ?name, 'groups': [for (final g in change(_joined(doc))) g.toMap()]});
  }

  Future<void> _enter(String code, String name) {
    // Si ya estuvo en este reto, la consulta de esa vez quedó cortada.
    _ref
      ..invalidate(groupChallengeProvider(code))
      ..invalidate(groupMembersProvider(code));
    return _list(
      (own) => [
        for (final g in own) if (g.code != code) g,
        JoinedGroup(code: code, joinedAt: _ref.read(todayProvider)),
      ],
      name: name,
    );
  }

  /// Crea el reto y entra. Devuelve su código.
  Future<String> create({required String name, required GroupMetric metric, required int target, required String from, required String to, required bool together, required String myName}) async {
    final g = GroupChallenge(code: newCode(), name: cleanName(name, maxGroupName), metric: metric, target: target, from: from, to: to, owner: _uid, together: together);
    final mine = cleanName(myName, maxMemberName);
    await _groups.create(g, GroupMember(id: _uid, name: mine, value: _myValue(_ref.read, g) ?? 0));
    await _enter(g.code, mine);
    return g.code;
  }

  Future<GroupChallenge?> find(String code) => _groups.find(code);

  Future<void> join(GroupChallenge g, String myName) async {
    final mine = cleanName(myName, maxMemberName);
    await _groups.join(g.code, GroupMember(id: _uid, name: mine, value: _myValue(_ref.read, g) ?? 0));
    await _enter(g.code, mine);
  }

  Future<void> rename(String code, String myName) async {
    final me = _ref.read(groupMembersProvider(code)).value?.where((m) => m.id == _uid).firstOrNull;
    if (me == null) return;
    final mine = cleanName(myName, maxMemberName);
    await _groups.update(code, GroupMember(id: _uid, name: mine, value: me.value));
    await _list((own) => own, name: mine);
  }

  Future<void> _change(String code, JoinedGroup Function(JoinedGroup g) change) => _list((own) => [for (final g in own) g.code == code ? change(g) : g]);

  Future<void> setMuted(String code, bool on) => _change(code, (g) => g.copyWith(muted: on));

  Future<void> markCelebrated(String code) => _change(code, (g) => g.copyWith(celebrated: true));

  /// Quien quedaría a cargo si la persona sale; null si no lo está o si no queda nadie más.
  static GroupMember? heirOf(GroupProgress p, String me) => p.challenge.owner != me ? null : p.ordered(me).where((m) => m.id != me).firstOrNull;

  /// Sale: su nombre y su cifra se borran del grupo. Si era la última persona, el reto también.
  Future<void> leave(String code) async {
    final p = _ref.read(groupStateProvider(code))?.progress;
    // Primero se deja de escuchar: al salir, la base ya no responde.
    await forget(code);
    if (p != null && p.challenge.owner == _uid && p.members.every((m) => m.id == _uid)) return _groups.close(code);
    await _groups.remove(code, _uid, heir: p == null ? null : heirOf(p, _uid)?.id);
  }

  /// Saca a otra persona. Solo quien está a cargo.
  Future<void> removeMember(String code, String memberId) => _groups.remove(code, memberId);

  /// Lo termina para todas las personas.
  Future<void> close(String code) async {
    await forget(code);
    await _groups.close(code);
  }

  /// Lo quita de la lista, sin tocar el grupo.
  Future<void> forget(String code) => _list((own) => [for (final g in own) if (g.code != code) g]);
}

final groupActionsProvider = Provider<GroupActions>(GroupActions.new);
