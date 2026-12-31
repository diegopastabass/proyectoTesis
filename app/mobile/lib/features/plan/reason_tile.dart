import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/suggestions/reason.dart';

/// Una razón de una sugerencia, con su fuente (RNF-14).
class ReasonTile extends StatelessWidget {
  const ReasonTile(this.reason, {super.key});

  final Reason reason;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 16, color: c.primary)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(reason.text, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.fg)),
            if (reason.source != null) Text(Sources.label(reason.source!), style: TextStyle(fontSize: 12, color: c.muted)),
          ]),
        ),
      ]),
    );
  }
}
