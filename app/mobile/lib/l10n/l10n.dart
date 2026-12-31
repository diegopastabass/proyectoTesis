/// Textos de la app, separados del código (RNF-25) y en dos idiomas (R33).
///
/// Cada área tiene su archivo, con una clase para el español y otra para el inglés. La
/// segunda implementa a la primera: si falta una traducción, la app no compila. Es Dart
/// puro, así que `core/` también lo usa para sus frases.
///
/// Uso: `l10n.nav.today`. Al cambiar de idioma se cambia el catálogo completo y se
/// vuelve a dibujar la app (ver `app/language.dart`).
library;

import 'account.dart';
import 'activity.dart';
import 'adapt.dart';
import 'ai.dart';
import 'awards.dart';
import 'body.dart';
import 'cardio.dart';
import 'common.dart';
import 'community.dart';
import 'format.dart';
import 'groups.dart';
import 'gym.dart';
import 'load.dart';
import 'meals.dart';
import 'muscles.dart';
import 'nav.dart';
import 'notices.dart';
import 'nutrition.dart';
import 'pace.dart';
import 'plan.dart';
import 'programs.dart';
import 'progress.dart';
import 'quick.dart';
import 'race.dart';
import 'route.dart';
import 'settings.dart';
import 'strength.dart';
import 'terms.dart';
import 'today.dart';
import 'tracking.dart';
import 'welcome.dart';

enum AppLanguage {
  es,
  en;

  /// El idioma de la app para uno del sistema ("es-CL", "en_US"…). Los que la app no
  /// habla se atienden en inglés.
  static AppLanguage of(String code) => code.toLowerCase().startsWith('es') ? es : en;
}

class L10n {
  const L10n();

  AppLanguage get language => AppLanguage.es;

  FormatTexts get format => const FormatTexts();
  TermsTexts get terms => const TermsTexts();
  NavTexts get nav => const NavTexts();
  TodayTexts get today => const TodayTexts();
  PaceTexts get pace => const PaceTexts();
  QuickTexts get quick => const QuickTexts();
  RaceTexts get race => const RaceTexts();
  GroupsTexts get groups => const GroupsTexts();
  WelcomeTexts get welcome => const WelcomeTexts();
  SettingsTexts get settings => const SettingsTexts();
  NoticesTexts get notices => const NoticesTexts();
  StrengthTexts get strength => const StrengthTexts();
  GymTexts get gym => const GymTexts();
  MealTexts get meals => const MealTexts();
  TrackingTexts get tracking => const TrackingTexts();
  MusclesTexts get muscles => const MusclesTexts();
  AwardsTexts get awards => const AwardsTexts();
  LoadTexts get load => const LoadTexts();
  PlanTexts get plan => const PlanTexts();
  AdaptTexts get adapt => const AdaptTexts();
  ProgressTexts get progress => const ProgressTexts();
  CardioTexts get cardio => const CardioTexts();
  RouteTexts get route => const RouteTexts();
  ProgramsTexts get programs => const ProgramsTexts();
  ActivityTexts get activity => const ActivityTexts();
  AiTexts get ai => const AiTexts();
  CommunityTexts get community => const CommunityTexts();
  NutritionTexts get nutrition => const NutritionTexts();
  BodyTexts get body => const BodyTexts();
  CommonTexts get common => const CommonTexts();
  AccountTexts get account => const AccountTexts();
}

class L10nEn implements L10n {
  const L10nEn();

  @override
  AppLanguage get language => AppLanguage.en;

  @override
  FormatTexts get format => const FormatTextsEn();
  @override
  TermsTexts get terms => const TermsTextsEn();
  @override
  NavTexts get nav => const NavTextsEn();
  @override
  TodayTexts get today => const TodayTextsEn();
  @override
  PaceTexts get pace => const PaceTextsEn();
  @override
  QuickTexts get quick => const QuickTextsEn();
  @override
  RaceTexts get race => const RaceTextsEn();
  @override
  GroupsTexts get groups => const GroupsTextsEn();
  @override
  WelcomeTexts get welcome => const WelcomeTextsEn();
  @override
  SettingsTexts get settings => const SettingsTextsEn();
  @override
  NoticesTexts get notices => const NoticesTextsEn();
  @override
  StrengthTexts get strength => const StrengthTextsEn();
  @override
  GymTexts get gym => const GymTextsEn();

  @override
  MealTexts get meals => const MealTextsEn();

  @override
  TrackingTexts get tracking => const TrackingTextsEn();
  @override
  MusclesTexts get muscles => const MusclesTextsEn();
  @override
  AwardsTexts get awards => const AwardsTextsEn();
  @override
  LoadTexts get load => const LoadTextsEn();
  @override
  PlanTexts get plan => const PlanTextsEn();
  @override
  AdaptTexts get adapt => const AdaptTextsEn();
  @override
  ProgressTexts get progress => const ProgressTextsEn();
  @override
  CardioTexts get cardio => const CardioTextsEn();
  @override
  RouteTexts get route => const RouteTextsEn();
  @override
  ProgramsTexts get programs => const ProgramsTextsEn();
  @override
  ActivityTexts get activity => const ActivityTextsEn();
  @override
  AiTexts get ai => const AiTextsEn();
  @override
  CommunityTexts get community => const CommunityTextsEn();
  @override
  NutritionTexts get nutrition => const NutritionTextsEn();
  @override
  BodyTexts get body => const BodyTextsEn();
  @override
  CommonTexts get common => const CommonTextsEn();
  @override
  AccountTexts get account => const AccountTextsEn();
}

L10n _current = const L10n();

/// Textos en el idioma que se está usando.
L10n get l10n => _current;

/// Cambia el idioma de todos los textos. Lo llama solo `app/language.dart` (y las pruebas).
void useLanguage(AppLanguage language, {bool clock24 = false}) {
  use24Hours = clock24;
  _current = switch (language) {
    AppLanguage.es => const L10n(),
    AppLanguage.en => const L10nEn(),
  };
}
