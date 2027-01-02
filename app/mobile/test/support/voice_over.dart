/// Lo que VoiceOver anunciaría mal en una pantalla (RNF-18): algo que se toca y no se presenta como
/// un control, que no tiene nombre o que figura como desactivado aunque responde. También los
/// textos de varias partes que se leen de corrido, lejos de lo que nombran.
library;

import 'dart:ui' show CheckedState, SemanticsAction, Tristate;

import 'package:flutter/rendering.dart';

/// Los textos que puede juntar una sola parada: más que eso es media pantalla leída de una vez.
/// Una tarjeta que se toca entera (una publicación) se lee completa, pero con menos.
const _maxTexts = 20, _maxInControl = 14;

final _letters = RegExp('[a-zA-Z]{2}');

/// Los problemas de la pantalla a la vista, uno por control.
List<String> voiceOverProblems() {
  final out = <String>{};
  void visit(SemanticsNode n) {
    final data = n.getSemanticsData();
    final flags = data.flagsCollection;
    if (data.hasAction(SemanticsAction.tap) && !flags.isHidden) {
      final name = [data.label, data.value, data.tooltip, data.hint].firstWhere((t) => t.trim().isNotEmpty, orElse: () => '').replaceAll('\n', ' · ');
      final isControl = flags.isButton || flags.isLink || flags.isTextField || flags.isSlider ||
          data.hasAction(SemanticsAction.increase) || data.hasAction(SemanticsAction.decrease) ||
          flags.isToggled != Tristate.none || flags.isChecked != CheckedState.none || flags.isSelected != Tristate.none;
      if (name.isEmpty) out.add('se toca y no tiene nombre (${n.rect.size})');
      // «55» solo no dice si son kilos o repeticiones: es el ejemplo del campo, no su nombre.
      if (flags.isTextField && !data.label.contains(_letters)) out.add('campo sin nombre: «${data.label} = ${data.value}»');
      if (!isControl) out.add('se toca y no se anuncia como control: «$name»');
      // iOS dibuja como desactivado un interruptor que no dice si está disponible.
      final isSwitch = flags.isToggled != Tristate.none || flags.isChecked != CheckedState.none;
      if (flags.isEnabled == Tristate.isFalse || (isSwitch && flags.isEnabled != Tristate.isTrue)) out.add('responde y se anuncia como desactivado: «$name»');
    }
    final texts = data.label.split('\n').where((t) => t.trim().isNotEmpty).length;
    if (texts > (data.hasAction(SemanticsAction.tap) ? _maxInControl : _maxTexts) && !flags.isHidden) out.add('lee $texts textos de corrido: «${data.label.replaceAll('\n', ' · ').substring(0, 60)}…»');
    // Una fila con su interruptor se lee como una sola cosa: lo de adentro ya se contó.
    if (n.mergeAllDescendantsIntoThisNode) return;
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  final root = RendererBinding.instance.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
  if (root != null) visit(root);
  return out.toList();
}
