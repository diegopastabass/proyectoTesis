import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/account/consent.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';

/// CU-26: aceptar los términos de uso y el aviso legal. El router la muestra antes que
/// nada a quien no aceptó la versión vigente; desde Ajustes se abre solo para leerla.
class TermsPage extends ConsumerStatefulWidget {
  const TermsPage({super.key, this.state});

  /// Estado que se quiere ver sin haber pasado por él: `nuevo`, `cambios`, `rechazo` o
  /// `listo`. Lo usan la demostración y el modo de capturas.
  final String? state;

  @override
  ConsumerState<TermsPage> createState() => _TermsPageState();
}

class _TermsPageState extends ConsumerState<TermsPage> {
  late bool _terms = widget.state == 'listo';
  late bool _legal = widget.state == 'listo';
  late bool _refused = widget.state == 'rechazo';
  bool _saving = false;

  /// Adónde seguir cuando la aceptación quede guardada.
  String? _next;

  Future<void> _accept({required bool isNew}) async {
    setState(() => _saving = true);
    // Quien ya usaba la app vuelve a ella; quien recién llega sigue con el cuestionario.
    _next = isNew ? '/bienvenida/cuestionario?nuevo=1' : '/';
    final ok = await runGuarded(context, () => ref.read(nutritionActionsProvider).acceptTerms());
    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
    } else if (ref.read(consentPendingProvider) == false) {
      _continue();
    }
  }

  /// El router no deja salir de aquí hasta que el perfil trae la aceptación.
  void _continue() {
    final next = _next;
    _next = null;
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(next);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.welcome;
    ref.listen(consentPendingProvider, (_, pending) {
      if (pending == false && _saving) _continue();
    });
    final consent = ref.watch(consentProvider).value;
    final asking = _saving || widget.state != null || !(consent?.current ?? false);
    final updated = widget.state == 'cambios' || (widget.state == null && !_saving && consent != null && !consent.current);
    final sections = [...t.termsSections, if (ref.watch(previewEnabledProvider)) (t.publishing, t.publishingText)];
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.terms), automaticallyImplyLeading: !asking || context.canPop()),
      bottomNavigationBar: !asking
          ? null
          : BottomActions(children: [
              FilledButton(onPressed: _terms && _legal && !_saving ? () => _accept(isNew: !updated) : null, child: Text(t.accept)),
              if (_refused && widget.state == null)
                TextButton(
                  onPressed: () => ref.read(backendProvider).auth.signOut(),
                  child: Text(t.leave, style: TextStyle(color: c.danger)),
                )
              else
                OutlinedButton(onPressed: () => setState(() => _refused = true), child: Text(t.refuse)),
            ]),
      body: PageBody(children: [
        if (!asking)
          InfoNote(icon: Icons.check_circle, color: c.success, text: t.termsAccepted(consent!.version, fullDate(consent.date)))
        else if (updated)
          InfoNote(icon: Icons.update, color: c.warning, title: t.termsUpdated, text: t.termsUpdatedText)
        else
          Text(t.beforeStarting, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong)),
        CardList(children: [
          for (final (title, text) in sections)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
                const SizedBox(height: 3),
                Text(text, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
              ]),
            ),
        ]),
        if (asking) ...[
          Text(t.termsVersion(termsVersion), style: TextStyle(fontSize: 12, color: c.muted)),
          AppCard(
            child: Column(children: [
              CheckboxListTile(
                value: _terms,
                onChanged: (v) => setState(() => _terms = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(t.acceptTerms, style: TextStyle(fontSize: 15, color: c.fgStrong)),
              ),
              const Divider(indent: 14),
              CheckboxListTile(
                value: _legal,
                onChanged: (v) => setState(() => _legal = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(t.acceptNotice, style: TextStyle(fontSize: 15, color: c.fgStrong)),
              ),
            ]),
          ),
          if (_refused) InfoNote(icon: Icons.error_outline, color: c.danger, title: t.refusedTitle, text: updated ? t.refusedUpdate : t.refusedText),
        ],
      ]),
    );
  }
}
