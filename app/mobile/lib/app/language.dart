/// Idioma de la app (R33.1): el del iPhone, o el que se elija en Ajustes.
///
/// [languageProvider] deja puesto el catálogo de textos. Todo lo que arma frases fuera de
/// una pantalla (sugerencias, avisos, planes) lo observa para rehacerlas al cambiar.
library;

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import 'providers.dart';

/// Lo que se elige en Ajustes.
enum LanguageChoice {
  system,
  es,
  en;

  static LanguageChoice from(String? name) => LanguageChoice.values.where((c) => c.name == name).firstOrNull ?? system;
}

class LanguageChoiceController extends Notifier<LanguageChoice> {
  @override
  LanguageChoice build() => LanguageChoice.from(ref.read(localStoreProvider).language);

  void set(LanguageChoice choice) {
    state = choice;
    ref.read(localStoreProvider).setLanguage(choice == LanguageChoice.system ? null : choice.name);
  }
}

final languageChoiceProvider = NotifierProvider<LanguageChoiceController, LanguageChoice>(LanguageChoiceController.new);

/// Idiomas del iPhone, en orden de preferencia, y si usa el reloj de 24 horas.
typedef SystemLanguage = ({List<Locale> locales, bool clock24});

class SystemLanguageController extends Notifier<SystemLanguage> with WidgetsBindingObserver {
  static SystemLanguage _read() {
    final d = WidgetsBinding.instance.platformDispatcher;
    return (locales: d.locales, clock24: d.alwaysUse24HourFormat);
  }

  @override
  SystemLanguage build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return _read();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => state = _read();
}

final systemLanguageProvider = NotifierProvider<SystemLanguageController, SystemLanguage>(SystemLanguageController.new);

/// El primer idioma del iPhone que la app habla; si no habla ninguno, inglés.
AppLanguage languageFor(List<Locale> locales) {
  for (final l in locales) {
    for (final a in AppLanguage.values) {
      if (l.languageCode == a.name) return a;
    }
  }
  return AppLanguage.en;
}

final languageProvider = Provider<AppLanguage>((ref) {
  final system = ref.watch(systemLanguageProvider);
  final language = switch (ref.watch(languageChoiceProvider)) {
    LanguageChoice.system => languageFor(system.locales),
    LanguageChoice.es => AppLanguage.es,
    LanguageChoice.en => AppLanguage.en,
  };
  useLanguage(language, clock24: system.clock24);
  return language;
});

/// Idioma y región para lo que dibuja Flutter (calendarios, menús del texto). Conserva la
/// región del iPhone cuando es de ese idioma: en-GB escribe las fechas distinto que en-US.
Locale materialLocale(AppLanguage language, [List<Locale>? locales]) =>
    (locales ?? PlatformDispatcher.instance.locales).where((l) => l.languageCode == language.name).firstOrNull ??
    switch (language) { AppLanguage.es => const Locale('es', 'CL'), AppLanguage.en => const Locale('en', 'US') };

/// Vuelve a dibujar todo lo que cuelga de `context`, incluidos los widgets `const`: los
/// textos no se leen de un InheritedWidget, así que nada se entera solo del cambio.
void redrawEverything(BuildContext context) {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  (context as Element).visitChildren(mark);
}
