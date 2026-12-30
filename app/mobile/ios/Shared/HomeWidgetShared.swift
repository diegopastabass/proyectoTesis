// Resumen del día que la app comparte con los widgets de la pantalla de inicio.
// Se guarda en el grupo de apps (App Group) que tienen en común el Runner y la
// extensión: la extensión no puede leer los datos propios de la app.

import Foundation

enum HomeWidgetStore {
  static let appGroup = "group.cl.asistentedeportivo.asistenteDeportivo"
  static let key = "home-widget.summary"

  static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

  static func save(_ data: [String: Any]) {
    guard let json = try? JSONSerialization.data(withJSONObject: data) else { return }
    defaults?.set(json, forKey: key)
    if let language = data["language"] as? String { defaults?.set(language, forKey: AppText.key) }
  }

  static func load() -> HomeSummary? {
    guard let json = defaults?.data(forKey: key) else { return nil }
    return try? JSONDecoder().decode(HomeSummary.self, from: json)
  }
}

struct HomeSummary: Codable {
  var date: String
  var streak: Int
  var activeToday: Bool
  var kcal: Int
  var kcalMin: Int
  var kcalMax: Int
  var protein: Int
  var proteinMin: Int
  var waterMl: Int
  var waterGoalMl: Int
  var nextRoutine: String?
  // Opcionales: los resúmenes guardados por versiones anteriores de la app no los traen.
  var carbs: Int?
  var carbsMin: Int?
  var fat: Int?
  var fatMax: Int?
  var fiber: Int?
  var fiberMin: Int?
  var steps: Int?
  var stepsGoal: Int?
  var routeBonusKcal: Int?
  var updatedAt: Int?

  /// Hoy en el formato de la app (YYYY-MM-DD, hora local).
  static func todayKey(_ date: Date = Date()) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  /// Pasada la medianoche, lo del día anterior ya no vale: se muestra en cero.
  func forToday(_ now: Date = Date()) -> HomeSummary {
    guard date != HomeSummary.todayKey(now) else { return self }
    var s = self
    // -1 = la persona no quiere ver las calorías.
    if s.kcal >= 0 { s.kcal = 0 }
    s.protein = 0
    s.waterMl = 0
    s.carbs = 0
    s.fat = 0
    s.fiber = 0
    s.steps = nil
    s.routeBonusKcal = 0
    s.activeToday = false
    return s
  }

  static var example: HomeSummary { HomeSummary(
    date: todayKey(), streak: 12, activeToday: true, kcal: 1450, kcalMin: 2000, kcalMax: 2300,
    protein: 95, proteinMin: 140, waterMl: 1250, waterGoalMl: 2000, nextRoutine: appText("Pierna A"),
    carbs: 160, carbsMin: 240, fat: 45, fatMax: 75, fiber: 18, fiberMin: 30, steps: 6400, stepsGoal: 8000,
    routeBonusKcal: 0, updatedAt: nil) }
}
