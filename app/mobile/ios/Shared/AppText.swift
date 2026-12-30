// Textos de los widgets, de la isla dinámica y de la pantalla bloqueada, en el idioma de
// la app: el que se eligió en Ajustes o el del iPhone. Están en Localizable.strings (es y
// en); la clave es el texto en español.
//
// Los nombres que ve el sistema (galería de widgets, Editar widget, permisos) usan esos
// mismos archivos, pero siempre en el idioma del iPhone.

import Foundation

enum AppText {
  static let key = "app.language"

  /// "es" o "en". La app lo deja en el grupo de apps junto con el resumen del día.
  static var language: String {
    if let saved = UserDefaults(suiteName: HomeWidgetStore.appGroup)?.string(forKey: key) { return saved }
    for language in Locale.preferredLanguages {
      if language.hasPrefix("es") { return "es" }
      if language.hasPrefix("en") { return "en" }
    }
    return "en"
  }

  static func of(_ key: String) -> String {
    guard let path = Bundle.main.path(forResource: language, ofType: "lproj"), let bundle = Bundle(path: path) else { return key }
    return bundle.localizedString(forKey: key, value: key, table: nil)
  }
}

/// Un texto en el idioma de la app, con sus datos: `appText("Hoy: %@", routine)`.
func appText(_ key: String, _ args: CVarArg...) -> String {
  let text = AppText.of(key)
  return args.isEmpty ? text : String(format: text, arguments: args)
}

/// Un número con los separadores del idioma de la app, igual que `formatNumber` en Dart:
/// "2200" y "12.500" en español, "2,200" y "12,500" en inglés.
func appNumber(_ n: Int) -> String {
  let english = AppText.language == "en"
  let digits = String(abs(n))
  guard digits.count >= (english ? 4 : 5) else { return String(n) }
  var out = n < 0 ? "-" : ""
  for (i, digit) in digits.enumerated() {
    if i > 0, (digits.count - i) % 3 == 0 { out += english ? "," : "." }
    out.append(digit)
  }
  return out
}

/// Lo mismo para lo que dibuja el sistema (la alarma del descanso).
func appResource(_ key: String) -> LocalizedStringResource {
  LocalizedStringResource(stringLiteral: AppText.of(key))
}
