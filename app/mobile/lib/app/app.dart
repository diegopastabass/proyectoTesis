import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/keyboard_bar.dart';
import 'config.dart';
import 'language.dart';
import 'notification_host.dart';
import 'privacy.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

const _delegates = [
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

class AsistenteApp extends ConsumerWidget {
  const AsistenteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Se observa primero: deja puestos los textos con que se arma todo lo de abajo.
    final language = ref.watch(languageProvider);
    ref.listen(languageProvider, (_, _) => redrawEverything(context));
    // Igual con los números que la persona prefiere no ver.
    ref.watch(shownProvider);
    ref.listen(shownProvider, (_, _) => redrawEverything(context));
    final locale = materialLocale(language, ref.watch(systemLanguageProvider).locales);
    return MaterialApp.router(
      title: 'NutriApp',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      locale: locale,
      supportedLocales: [locale],
      localizationsDelegates: _delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => NotificationHost(child: KeyboardBar(child: child ?? const SizedBox())),
    );
  }
}

/// Se muestra cuando se compila para Firebase sin su configuración.
class SetupNoticeApp extends StatelessWidget {
  const SetupNoticeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.dark),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: const [
              Text(missingFirebaseTitle, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              SizedBox(height: 12),
              Text(missingFirebaseCause),
              SizedBox(height: 8),
              Text(missingFirebaseSteps),
            ]),
          ),
        ),
      ),
    );
  }
}
