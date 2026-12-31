import '../core/common/numbers.dart';
import '../core/groups/group_challenge.dart';

/// Retos en grupo (R36). Sin puestos ni comparaciones: el grupo se acompaña, no compite.
class GroupsTexts {
  const GroupsTexts();

  // --- Entrada y lista ---
  String get title => 'Retos en grupo';
  String get entryHint => 'Un grupo privado, con un código para entrar';
  String active(int n) => n == 1 ? '1 reto en marcha' : '$n retos en marcha';
  String get inviteTitle => 'Una meta compartida';
  String get intro => 'Entra solo quien tenga el código. No hace falta que se sigan ni que abran un perfil.';
  String get point1 => 'Metas de entrenar o de anotar, nunca de peso.';
  String get point2 => 'El grupo ve el nombre que elijas y tu cifra. Nada más.';
  String get point3 => 'Sales cuando quieras, y tu cifra se borra.';
  String get create => 'Crear un reto';
  String get join => 'Entrar con un código';
  String get ended => 'Terminados';
  String tooMany(int max) => 'Puedes estar en $max retos a la vez. Sal de uno para entrar a otro.';

  // --- Metas ---
  String metric(GroupMetric m) => switch (m) {
        GroupMetric.sessions => 'Sesiones',
        GroupMetric.km => 'Kilómetros',
        GroupMetric.loggedDays => 'Días anotados',
        GroupMetric.fullWeeks => 'Semanas completas',
      };
  String metricHint(GroupMetric m) => switch (m) {
        GroupMetric.sessions => 'Cuenta cada sesión de fuerza y cada actividad de cardio.',
        GroupMetric.km => 'Suma los kilómetros de todo tu cardio.',
        GroupMetric.loggedDays => 'Cuenta los días con alguna comida anotada, sin decir qué comiste.',
        GroupMetric.fullWeeks => 'Cuenta las semanas en que cumples tu plan. Sin plan, las de $fullWeekDays días entrenados.',
      };
  String _unit(GroupMetric m, num n) => switch (m) {
        GroupMetric.sessions => n == 1 ? 'sesión' : 'sesiones',
        GroupMetric.km => 'km',
        GroupMetric.loggedDays => n == 1 ? 'día anotado' : 'días anotados',
        GroupMetric.fullWeeks => n == 1 ? 'semana completa' : 'semanas completas',
      };
  String _n(num n) => formatNumber(n, maxFractionDigits: 1);
  String amount(GroupMetric m, num value) => '${_n(value)} ${_unit(m, value)}';
  String of(GroupMetric m, num value, int target) => '${_n(value)} de ${amount(m, target)}';
  String goal(GroupMetric m, int target, {required bool together}) => '${amount(m, target)} ${together ? 'entre todo el grupo' : 'por persona'}';
  String reached(int n, int total) => n == 1 ? '1 de $total ya cumplió su parte' : '$n de $total ya cumplieron su parte';

  // --- Fechas ---
  String left(int days) => days == 1 ? 'Último día' : 'Quedan $days días';
  String startsOn(String date) => 'Parte el $date';
  String endedOn(String date) => 'Terminó el $date';
  String dates(String from, String to) => 'Del $from al $to';

  // --- Crear ---
  String get name => 'Nombre del reto';
  String get nameHint => 'Por ejemplo: Enero en movimiento';
  String get goalLabel => 'Meta';
  String get howCounts => 'Cómo se cumple';
  String get together => 'Todo el grupo';
  String get each => 'Cada persona';
  String get togetherHint => 'Se suma lo que hace cada persona.';
  String get eachHint => 'Cada persona llega a su meta. El grupo cumple cuando llegan todas.';
  String get target => 'Cuánto';
  String get duration => 'Duración';
  String weeks(int n) => n == 1 ? '1 semana' : '$n semanas';
  String get start => 'Empieza';
  String get today => 'Hoy';
  String get monday => 'El lunes';
  String get myName => 'Tu nombre en el grupo';
  String get myNameHint => 'Nombre o apodo';
  String get sharedTitle => 'Qué ve el grupo';
  String get sharedText => 'Este nombre y tu cifra del reto. No ve tu peso, tus comidas, tus rutas ni tu correo.';
  String get createIt => 'Crear el reto';
  String get created => 'Reto creado. Ahora comparte el código.';
  String get needsName => 'Ponle un nombre al reto.';
  String get needsMyName => 'Elige el nombre con que te verá el grupo.';
  String needsTarget(int max) => 'Escribe un número entre 1 y ${_n(max)}.';

  // --- Entrar ---
  String get code => 'Código';
  String get codeHint => 'ABCD-2345';
  String get codeText => 'Son ocho letras y números. También puedes pegar la invitación completa.';
  String get find => 'Buscar';
  String get badCode => 'Ese código no está completo. Revísalo con quien te invitó.';
  String get notFound => 'No hay un reto con ese código. Puede que ya lo hayan terminado.';
  String get offline => 'No hay conexión. Revísala e inténtalo de nuevo.';
  String get notAllowed => 'El servidor todavía no acepta retos. Inténtalo más tarde.';
  String get alreadyIn => 'Ya estás en ese reto.';
  String get alreadyEnded => 'Ese reto ya terminó.';
  String get enter => 'Aceptar y entrar';
  String get entered => 'Ya estás dentro';
  String demoCode(String code) => 'En la demostración puedes probar con $code.';

  // --- Un reto ---
  String get you => 'Tú';
  String people(int n) => n == 1 ? '1 persona' : '$n personas';
  String get groupProgress => 'Avance del grupo';
  String get updates => 'Tu cifra se actualiza sola con lo que anotas. Sin señal, se envía al volver la conexión.';
  String get nobody => 'Por ahora no hay nadie más. Comparte el código para que entren.';
  String get codeTitle => 'Código para entrar';
  String get copy => 'Copiar';
  String get copied => 'Código copiado';
  String get invite => 'Invitar';
  /// `where`: por dónde se llega en la app.
  String invitation(String name, String goal, String code, {required String where}) =>
      'Te invito a «$name», un reto en NutriApp: $goal. Para entrar, abre $where y escribe el código $code.';
  String done(int people) => people == 1 ? '¡Lo lograste!' : '¡Lo lograron!';
  String doneText(String goal) => 'Meta cumplida: $goal.';
  String get options => 'Opciones del reto';
  String get rename => 'Cambiar mi nombre';
  String get renamed => 'Nombre cambiado';
  String get mute => 'Silenciar avisos';
  String get unmute => 'Volver a avisar';
  String get muted => 'Sin avisos ni tarjeta en «Hoy»';
  String get unmuted => 'Vuelve a verse en «Hoy»';
  String get leave => 'Salir del reto';
  String leaveConfirm({String? heir}) => 'Tu nombre y tu cifra se borran del grupo.${heir == null ? '' : ' $heir queda a cargo del reto.'}';
  String get leaveLast => 'Eres la última persona: al salir, el reto se borra.';
  String get leftIt => 'Saliste del reto';
  String get close => 'Terminarlo para todos';
  String get closeConfirm => 'El reto se borra para todo el grupo, con las cifras de cada persona. No se puede deshacer.';
  String get closed => 'Reto terminado';
  String get removeSomeone => 'Quitar a alguien';
  String removeMember(String name) => 'Quitar a $name';
  String removeConfirm(String name) => '¿Quitar a $name? Su cifra se borra del grupo. Si guarda el código, puede volver a entrar.';
  String get gone => 'Este reto ya no está';
  String get goneText => 'Lo terminó quien estaba a cargo, o ya no estás en el grupo.';
  String get forget => 'Quitar de mi lista';
  String keptUntil(String date) => 'Tu cifra se borra sola del grupo después del $date.';

  // --- Avisos ---
  String endsTomorrow(String name) => 'Mañana termina «$name»';
  String get endsBody => 'Mira cómo va el grupo.';
  String get noticeHint => 'La tarde antes de que termine uno.';
}

class GroupsTextsEn implements GroupsTexts {
  const GroupsTextsEn();

  // --- Entrada y lista ---
  @override
  String get title => 'Group challenges';
  @override
  String get entryHint => 'A private group, with a code to join';
  @override
  String active(int n) => n == 1 ? '1 challenge going on' : '$n challenges going on';
  @override
  String get inviteTitle => 'A goal to share';
  @override
  String get intro => 'Only people with the code can join. No need to follow each other or open a profile.';
  @override
  String get point1 => 'Goals about training or logging, never about weight.';
  @override
  String get point2 => 'The group sees the name you choose and your figure. Nothing else.';
  @override
  String get point3 => 'Leave whenever you want, and your figure is deleted.';
  @override
  String get create => 'Create a challenge';
  @override
  String get join => 'Join with a code';
  @override
  String get ended => 'Finished';
  @override
  String tooMany(int max) => 'You can be in $max challenges at a time. Leave one to join another.';

  // --- Metas ---
  @override
  String metric(GroupMetric m) => switch (m) {
        GroupMetric.sessions => 'Workouts',
        GroupMetric.km => 'Kilometres',
        GroupMetric.loggedDays => 'Logged days',
        GroupMetric.fullWeeks => 'Full weeks',
      };
  @override
  String metricHint(GroupMetric m) => switch (m) {
        GroupMetric.sessions => 'Counts every strength workout and every cardio activity.',
        GroupMetric.km => 'Adds up the kilometres of all your cardio.',
        GroupMetric.loggedDays => 'Counts the days with any meal logged, without saying what you ate.',
        GroupMetric.fullWeeks => 'Counts the weeks when you complete your plan. Without a plan, those with $fullWeekDays training days.',
      };
  @override
  String _unit(GroupMetric m, num n) => switch (m) {
        GroupMetric.sessions => n == 1 ? 'workout' : 'workouts',
        GroupMetric.km => 'km',
        GroupMetric.loggedDays => n == 1 ? 'logged day' : 'logged days',
        GroupMetric.fullWeeks => n == 1 ? 'full week' : 'full weeks',
      };
  @override
  String _n(num n) => formatNumber(n, maxFractionDigits: 1);
  @override
  String amount(GroupMetric m, num value) => '${_n(value)} ${_unit(m, value)}';
  @override
  String of(GroupMetric m, num value, int target) => '${_n(value)} of ${amount(m, target)}';
  @override
  String goal(GroupMetric m, int target, {required bool together}) => '${amount(m, target)} ${together ? 'as a group' : 'per person'}';
  @override
  String reached(int n, int total) => '$n of $total have done their part';

  // --- Fechas ---
  @override
  String left(int days) => days == 1 ? 'Last day' : '$days days left';
  @override
  String startsOn(String date) => 'Starts on $date';
  @override
  String endedOn(String date) => 'Finished on $date';
  @override
  String dates(String from, String to) => 'From $from to $to';

  // --- Crear ---
  @override
  String get name => 'Challenge name';
  @override
  String get nameHint => 'For example: Moving in January';
  @override
  String get goalLabel => 'Goal';
  @override
  String get howCounts => 'How to reach it';
  @override
  String get together => 'Whole group';
  @override
  String get each => 'Each person';
  @override
  String get togetherHint => "Everyone's figures add up.";
  @override
  String get eachHint => 'Each person reaches their goal. The group gets there when everyone does.';
  @override
  String get target => 'How much';
  @override
  String get duration => 'Length';
  @override
  String weeks(int n) => n == 1 ? '1 week' : '$n weeks';
  @override
  String get start => 'Starts';
  @override
  String get today => 'Today';
  @override
  String get monday => 'On Monday';
  @override
  String get myName => 'Your name in the group';
  @override
  String get myNameHint => 'Name or nickname';
  @override
  String get sharedTitle => 'What the group sees';
  @override
  String get sharedText => "This name and your figure. It doesn't see your weight, your meals, your routes or your email.";
  @override
  String get createIt => 'Create the challenge';
  @override
  String get created => 'Challenge created. Now share the code.';
  @override
  String get needsName => 'Give the challenge a name.';
  @override
  String get needsMyName => 'Choose the name the group will see.';
  @override
  String needsTarget(int max) => 'Type a number between 1 and ${_n(max)}.';

  // --- Entrar ---
  @override
  String get code => 'Code';
  @override
  String get codeHint => 'ABCD-2345';
  @override
  String get codeText => "It's eight letters and numbers. You can also paste the whole invitation.";
  @override
  String get find => 'Find it';
  @override
  String get badCode => "That code isn't complete. Check it with whoever invited you.";
  @override
  String get notFound => 'There is no challenge with that code. It may have been closed.';
  @override
  String get offline => "You're offline. Check your connection and try again.";
  @override
  String get notAllowed => 'The server does not accept challenges yet. Try again later.';
  @override
  String get alreadyIn => 'You are already in that challenge.';
  @override
  String get alreadyEnded => 'That challenge is over.';
  @override
  String get enter => 'Accept and join';
  @override
  String get entered => "You're in";
  @override
  String demoCode(String code) => 'In the demo you can try $code.';

  // --- Un reto ---
  @override
  String get you => 'You';
  @override
  String people(int n) => n == 1 ? '1 person' : '$n people';
  @override
  String get groupProgress => 'Group progress';
  @override
  String get updates => "Your figure updates by itself with what you log. Without signal, it's sent when you're back online.";
  @override
  String get nobody => 'Nobody else is here yet. Share the code so they can join.';
  @override
  String get codeTitle => 'Code to join';
  @override
  String get copy => 'Copy';
  @override
  String get copied => 'Code copied';
  @override
  String get invite => 'Invite';
  @override
  String invitation(String name, String goal, String code, {required String where}) =>
      'Join “$name”, a challenge in NutriApp: $goal. Open $where and type the code $code.';
  @override
  String done(int people) => people == 1 ? 'You did it!' : 'You all did it!';
  @override
  String doneText(String goal) => 'Goal reached: $goal.';
  @override
  String get options => 'Challenge options';
  @override
  String get rename => 'Change my name';
  @override
  String get renamed => 'Name changed';
  @override
  String get mute => 'Mute notices';
  @override
  String get unmute => 'Unmute notices';
  @override
  String get muted => 'No notices and no card in “Today”';
  @override
  String get unmuted => 'It shows in “Today” again';
  @override
  String get leave => 'Leave the challenge';
  @override
  String leaveConfirm({String? heir}) => 'Your name and your figure are deleted from the group.${heir == null ? '' : ' $heir will be in charge of the challenge.'}';
  @override
  String get leaveLast => "You're the last one: the challenge is deleted when you leave.";
  @override
  String get leftIt => 'You left the challenge';
  @override
  String get close => 'End it for everyone';
  @override
  String get closeConfirm => "The challenge is deleted for the whole group, with everyone's figures. This can't be undone.";
  @override
  String get closed => 'Challenge ended';
  @override
  String get removeSomeone => 'Remove someone';
  @override
  String removeMember(String name) => 'Remove $name';
  @override
  String removeConfirm(String name) => 'Remove $name? Their figure is deleted from the group. If they keep the code, they can join again.';
  @override
  String get gone => 'This challenge is gone';
  @override
  String get goneText => 'Whoever was in charge ended it, or you are no longer in the group.';
  @override
  String get forget => 'Remove from my list';
  @override
  String keptUntil(String date) => 'Your figure is deleted from the group automatically after $date.';

  // --- Avisos ---
  @override
  String endsTomorrow(String name) => '“$name” ends tomorrow';
  @override
  String get endsBody => 'See how the group is doing.';
  @override
  String get noticeHint => 'The evening before one ends.';
}
