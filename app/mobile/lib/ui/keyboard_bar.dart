/// Barra sobre el teclado numérico del iPhone, que no trae tecla para seguir ni para cerrarse:
/// «Siguiente» pasa al próximo campo y «Listo» cierra el teclado.
library;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../l10n/l10n.dart';

const _height = 58.0;

class KeyboardBar extends StatefulWidget {
  const KeyboardBar({super.key, required this.child});

  /// La app completa: así la barra está en todas las pantallas, hojas y diálogos.
  final Widget child;

  @override
  State<KeyboardBar> createState() => _KeyboardBarState();
}

class _KeyboardBarState extends State<KeyboardBar> {
  bool _numeric = false;
  bool _hasNext = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    super.dispose();
  }

  void _focusChanged() {
    final node = FocusManager.instance.primaryFocus;
    final type = _fieldOf(node)?.keyboardType;
    // Con signo, iOS usa otro teclado, que sí trae la tecla para cerrarlo.
    final numeric = type?.index == TextInputType.number.index && !(type?.signed ?? false);
    final hasNext = numeric && _nextField(node!) != null;
    if (!mounted || (numeric == _numeric && hasNext == _hasNext)) return;
    setState(() {
      _numeric = numeric;
      _hasNext = hasNext;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = MediaQuery.of(context);
    final keyboard = data.viewInsets.bottom;
    final on = _numeric && keyboard > 0 && Theme.of(context).platform == TargetPlatform.iOS;
    return Stack(fit: StackFit.expand, children: [
      // La barra cuenta como parte del teclado: lo que se escribe nunca queda debajo de ella.
      MediaQuery(
        data: on ? data.copyWith(viewInsets: data.viewInsets.copyWith(bottom: keyboard + _height)) : data,
        child: widget.child,
      ),
      if (on)
        Positioned(
          left: 0,
          right: 0,
          bottom: keyboard,
          height: _height,
          // Tocarla no le quita el foco al campo.
          child: TextFieldTapRegion(
            child: ExcludeFocus(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (_hasNext) ...[
                    _Key(l10n.common.nextField, onPressed: () => _nextField(FocusManager.instance.primaryFocus!)?.requestFocus()),
                    const SizedBox(width: 8),
                  ],
                  _Key(l10n.common.done, primary: true, onPressed: () => FocusManager.instance.primaryFocus?.unfocus()),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _Key extends StatelessWidget {
  const _Key(this.text, {required this.onPressed, this.primary = false});

  final String text;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: primary ? c.primary : c.surface2,
        foregroundColor: primary ? c.onPrimary : c.fgStrong,
        minimumSize: const Size(64, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        // Flota sobre lo que haya detrás: la sombra la separa.
        elevation: 2,
      ),
      onPressed: onPressed,
      // Con letra grande las dos caben en una fila.
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4))),
    );
  }
}

EditableText? _fieldOf(FocusNode? node) {
  final context = node?.context;
  return context == null || !context.mounted ? null : context.findAncestorWidgetOfExactType<EditableText>();
}

/// El campo de texto que sigue en el orden en que se leen; null si es el último de la pantalla.
FocusNode? _nextField(FocusNode from) {
  final fields = [for (final n in from.nearestScope?.traversalDescendants ?? const <FocusNode>[]) if (n.canRequestFocus && _fieldOf(n) != null) n];
  // Los que van lado a lado pueden diferir en un par de puntos de altura.
  fields.sort((a, b) => (a.rect.top - b.rect.top).abs() > 12 ? a.rect.top.compareTo(b.rect.top) : a.rect.left.compareTo(b.rect.left));
  final i = fields.indexOf(from);
  return i < 0 || i + 1 >= fields.length ? null : fields[i + 1];
}
