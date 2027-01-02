import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/strength/plan.dart';
import '../../core/strength/programs.dart';
import '../../core/suggestions/profile.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// "L, X, V".
String weekdaysLabel(Set<int> days) => (days.toList()..sort()).map((d) => l10n.format.weekdayInitials[d - 1]).join(', ');

/// Cuestionario y programas sugeridos. Las sugerencias se actualizan con cada respuesta.
class ProgramsPage extends ConsumerStatefulWidget {
  const ProgramsPage({super.key});

  @override
  ConsumerState<ProgramsPage> createState() => _ProgramsPageState();
}

class _ProgramsPageState extends ConsumerState<ProgramsPage> {
  /// Lo que se cambió aquí; mientras no se toque nada, vale lo del perfil (R23.10).
  ProgramAnswers? _changed;

  void _set(ProgramAnswers a) => setState(() => _changed = a);

  /// Las respuestas del perfil, llevadas a las opciones que ofrece esta pantalla.
  static ProgramAnswers _fromProfile(AthleteProfile p) {
    final a = programAnswersFor(p, classify(p));
    const minutes = [45, 60, 90];
    return a.copyWith(
      days: a.days.clamp(2, 6),
      cardioDays: a.cardioDays.clamp(0, 6),
      minutes: minutes.reduce((best, m) => (m - a.minutes).abs() < (best - a.minutes).abs() ? m : best),
    );
  }

  Future<void> _adopt(Program p) async {
    final weekdays = defaultWeekdays(p.days);
    final ok = await confirm(
      context,
      l10n.plan.programConfirm(p.routines.length, p.routines.map((r) => r.name).join(', '), weekdaysLabel(weekdays)),
      accept: l10n.plan.useProgram,
    );
    if (!ok || !mounted) return;
    var created = 0;
    final done = await runGuarded(context, () async => created = await ref.read(strengthActionsProvider).adoptProgram(p, weekdays: weekdays));
    if (done && mounted) {
      context.go('/fuerza');
      showToast(context, l10n.plan.programReady(created));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final profile = ref.watch(athleteProfileProvider).value;
    final a = _changed ?? (profile == null ? const ProgramAnswers() : _fromProfile(profile));
    final matches = recommendPrograms(a);
    final tips = concurrentTips(a);
    final current = ref.watch(trainingPlanProvider).value?.programId;
    final names = ref.watch(exercisesProvider).value?.byId;

    Widget question(String text, Widget pills) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong),
        ),
        const SizedBox(height: 6),
        pills,
      ],
    );

    return PageBody(
      gap: 16,
      children: [
        PageHeader(title: l10n.plan.programsTitle, onBack: () => context.backOr('/fuerza')),
        Text(
          profile == null ? l10n.plan.programsIntro : l10n.gym.fromProfile,
          style: TextStyle(fontSize: 13, color: c.muted, height: 1.4),
        ),
        question(
          l10n.plan.qStrengthDays,
          ChoicePills<int>(
            options: const [2, 3, 4, 5, 6],
            selected: a.days,
            label: (d) => l10n.plan.nDays(d),
            onSelected: (d) => _set(a.copyWith(days: d)),
          ),
        ),
        question(
          l10n.plan.qStrengthTime,
          ChoicePills<Experience>(
            options: Experience.values,
            selected: a.experience,
            label: (e) => e.label,
            onSelected: (e) => _set(a.copyWith(experience: e)),
          ),
        ),
        question(
          l10n.plan.qGoal,
          ChoicePills<TrainingGoal>(
            options: TrainingGoal.values,
            selected: a.goal,
            label: (g) => g.label,
            onSelected: (g) => _set(a.copyWith(goal: g)),
          ),
        ),
        question(
          l10n.plan.qSessionTime,
          ChoicePills<int>(
            options: const [45, 60, 90],
            selected: a.minutes,
            label: (m) => m == 90 ? l10n.plan.ninetyOrMore : l10n.plan.upTo(m),
            onSelected: (m) => _set(a.copyWith(minutes: m)),
          ),
        ),
        question(
          l10n.plan.qEquipment,
          ChoicePills<Equipment>(
            options: Equipment.values,
            selected: a.equipment,
            label: (e) => e.label,
            onSelected: (e) => _set(a.copyWith(equipment: e)),
          ),
        ),
        question(
          l10n.plan.qCardioDays,
          ChoicePills<int>(
            options: const [0, 1, 2, 3, 4, 5, 6],
            selected: a.cardioDays,
            label: (d) => d == 0 ? l10n.plan.none : (d == 6 ? l10n.plan.sixOrMore : '$d'),
            onSelected: (d) => _set(a.copyWith(cardioDays: d)),
          ),
        ),
        if (a.cardioDays > 0)
          question(
            l10n.plan.qCardioType,
            ChoicePills<CardioType>(
              options: CardioType.values,
              selected: a.cardio,
              label: (t) => t.label,
              onSelected: (t) => _set(a.copyWith(cardio: t)),
            ),
          ),
        SectionTitle(l10n.plan.suggestedForYou),
        if (matches.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.search_off,
              title: l10n.plan.noPrograms,
              message: l10n.plan.noProgramsHint,
            ),
          ),
        for (var i = 0; i < matches.length; i++)
          _ProgramCard(
            match: matches[i],
            best: i == 0,
            current: matches[i].program.id == current,
            nameOf: (id) => names?[id]?.name ?? id.replaceAll('_', ' '),
            onAdopt: () => _adopt(matches[i].program),
          ),
        if (tips.isNotEmpty)
          CardList(
            header: CardHeader(l10n.plan.strengthAndCardio, icon: Icons.tips_and_updates_outlined),
            children: [
              for (final t in tips)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(t, style: TextStyle(fontSize: 13, color: c.fg, height: 1.4)),
                ),
            ],
          ),
      ],
    );
  }
}

class _ProgramCard extends StatelessWidget {
  const _ProgramCard({required this.match, required this.best, required this.current, required this.nameOf, required this.onAdopt});

  final ProgramMatch match;
  final bool best;
  final bool current;
  final String Function(String exerciseId) nameOf;
  final VoidCallback onAdopt;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = match.program;
    final levels = p.levels.length == Experience.values.length
        ? l10n.plan.allLevels
        : l10n.plan.levels(p.levels);

    return AppCard(
      borderColor: best ? c.primary.withValues(alpha: 0.6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (best)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      l10n.plan.bestMatch,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.primary),
                    ),
                  ),
                Text(
                  p.name,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong),
                ),
                const SizedBox(height: 2),
                Text(l10n.plan.programLine(p.days, p.minutes, levels), style: TextStyle(fontSize: 12, color: c.muted)),
                const SizedBox(height: 8),
                Text(p.summary, style: TextStyle(fontSize: 13, color: c.fg, height: 1.4)),
                const SizedBox(height: 4),
                Text(p.forWhom, style: TextStyle(fontSize: 12, color: c.muted, height: 1.4)),
                const SizedBox(height: 8),
                for (final r in match.reasons)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check, size: 14, color: c.success),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(r, style: TextStyle(fontSize: 12, color: c.fg)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 12),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              title: Text(l10n.plan.seeRoutines(p.routines.length), style: TextStyle(fontSize: 13, color: c.primary)),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.rotation, style: TextStyle(fontSize: 12, color: c.muted, height: 1.4)),
                for (final day in p.routines) ...[
                  const SizedBox(height: 10),
                  Text(
                    day.name,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong),
                  ),
                  for (final e in day.exercises)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: MediaQuery.textScalerOf(context).scale(64),
                            child: Text(
                              '${e.sets} × ${e.reps}',
                              style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular),
                            ),
                          ),
                          Expanded(
                            child: ShortText(
                              nameOf(e.exerciseId),
                              style: TextStyle(fontSize: 12, color: c.fg),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: current
                ? OutlinedButton(onPressed: null, child: Text(l10n.plan.isCurrentProgram))
                : best
                ? FilledButton(onPressed: onAdopt, child: Text(l10n.plan.useThisProgram))
                : FilledButton.tonal(onPressed: onAdopt, child: Text(l10n.plan.useThisProgram)),
          ),
        ],
      ),
    );
  }
}
