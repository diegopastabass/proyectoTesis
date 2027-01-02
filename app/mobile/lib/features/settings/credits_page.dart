import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// Autores y licencias de lo que la app no hizo (RNF-28). El registro completo, con la
/// versión de cada cosa, está en `docs/licencias.md`.
class CreditsPage extends StatelessWidget {
  const CreditsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.settings;
    final credits = [
      (t.creditFigures, t.creditFiguresText, const [
        ('Ryan Graves', 'https://www.figma.com/community/file/1320468164820924031'),
        ('CC BY 4.0', 'https://creativecommons.org/licenses/by/4.0/'),
        ('muscle_mapper', 'https://pub.dev/packages/muscle_mapper'),
      ]),
      (t.creditExercises, t.creditExercisesText, const [('free-exercise-db', 'https://github.com/yuhonas/free-exercise-db')]),
      (t.creditFoods, t.creditFoodsText, const [
        ('FoodData Central', 'https://fdc.nal.usda.gov'),
        ('Open Food Facts', 'https://world.openfoodfacts.org'),
        ('ODbL', 'https://opendatacommons.org/licenses/odbl/'),
      ]),
      (t.creditMaps, t.creditMapsText, const [('OpenStreetMap', 'https://www.openstreetmap.org/copyright')]),
    ];
    Widget card(String title, String text, Widget links) => AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
            const SizedBox(height: 4),
            Text(text, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
            links,
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.credits)),
      body: PageBody(gap: 12, children: [
        Text(t.creditsIntro, style: TextStyle(fontSize: 15, height: 1.4, color: c.fg)),
        for (final (title, text, links) in credits)
          card(
            title,
            text,
            Wrap(spacing: 16, children: [
              for (final (name, url) in links)
                Semantics(
                  container: true,
                  link: true,
                  label: t.openLink(name),
                  excludeSemantics: true,
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(44, 44)),
                    onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                    child: Text(name),
                  ),
                ),
            ]),
          ),
        card(
          t.creditCode,
          t.creditCodeText,
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(44, 44)),
              onPressed: () => showLicensePage(context: context, applicationName: 'NutriApp'),
              child: Text(t.creditCodeLink),
            ),
          ),
        ),
      ]),
    );
  }
}
