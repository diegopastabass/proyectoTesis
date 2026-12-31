/// Entrar a un reto con su código (CU-48): primero se ve la invitación y qué se comparte.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/group_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/groups/group_challenge.dart';
import '../../data/memory/memory_backend.dart' show demoGroupCode;
import '../../data/repositories.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import 'group_widgets.dart';

class GroupJoinPage extends ConsumerStatefulWidget {
  const GroupJoinPage({super.key});

  @override
  ConsumerState<GroupJoinPage> createState() => _GroupJoinPageState();
}

class _GroupJoinPageState extends ConsumerState<GroupJoinPage> {
  final _code = TextEditingController();
  final _mine = TextEditingController();
  final _mineFocus = FocusNode();
  GroupChallenge? _found;
  String? _error;
  var _nameless = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _mine.text = ref.read(groupNameProvider);
  }

  @override
  void dispose() {
    _code.dispose();
    _mine.dispose();
    _mineFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n.groups;
    final c = context.colors;
    final g = _found;
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.join)),
      bottomNavigationBar: BottomActions(children: [
        g == null
            ? FilledButton(onPressed: _busy ? null : _find, child: Text(t.find))
            : FilledButton(onPressed: _busy ? null : () => _join(g), child: Text(t.enter)),
      ]),
      body: PageBody(children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _code,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _find(),
              // Con otro código, la invitación anterior ya no vale.
              onChanged: (_) => setState(() => _found = _error = null),
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: c.fgStrong, fontFeatures: tabular),
              // El ejemplo va delgado, para que no parezca un código ya escrito.
              decoration: InputDecoration(
                labelText: t.code,
                hintText: t.codeHint,
                hintStyle: TextStyle(fontWeight: FontWeight.w400, color: c.faint),
                errorText: _error,
                errorMaxLines: 4,
              ),
            ),
            const SizedBox(height: 8),
            Text(t.codeText, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
          ]),
        ),
        if (g == null && ref.watch(backendProvider).kind == BackendKind.memory) InfoNote(icon: Icons.info_outline, text: t.demoCode(formatCode(demoGroupCode))),
        if (g != null) ...[
          AppCard(
            borderColor: c.primary.withValues(alpha: 0.5),
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(g.name, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
              const SizedBox(height: 4),
              Text(g.goalText, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.primary)),
              const SizedBox(height: 4),
              Text(t.dates(longDate(g.from), longDate(g.to)), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
              const SizedBox(height: 6),
              Text(t.metricHint(g.metric), style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
            ]),
          ),
          GroupNameField(_mine, focusNode: _mineFocus, error: _nameless ? t.needsMyName : null, onChanged: () => setState(() => _nameless = false)),
        ],
      ]),
    );
  }

  Future<void> _find() async {
    final t = l10n.groups;
    final code = parseCode(_code.text);
    if (code == null) return setState(() => _error = t.badCode);
    if (ref.read(joinedGroupsProvider).any((g) => g.code == code)) return setState(() => _error = t.alreadyIn);
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    GroupChallenge? found;
    String? error;
    try {
      found = await ref.read(groupActionsProvider).find(code);
      if (found == null) {
        error = t.notFound;
      } else if (found.ended(ref.read(todayProvider))) {
        found = null;
        error = t.alreadyEnded;
      }
    } on GroupError catch (e) {
      error = groupErrorText(e);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _found = found;
      _error = error;
      if (found != null) _code.text = formatCode(code);
    });
  }

  Future<void> _join(GroupChallenge g) async {
    final t = l10n.groups;
    if (cleanName(_mine.text, maxMemberName).isEmpty) {
      _mineFocus.requestFocus();
      return setState(() => _nameless = true);
    }
    setState(() => _busy = true);
    try {
      await ref.read(groupActionsProvider).join(g, _mine.text);
      if (!mounted) return;
      showToast(context, t.entered);
      context.pushReplacement('/retos/${g.code}');
    } on GroupError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, groupErrorText(e), error: true);
    }
  }
}
