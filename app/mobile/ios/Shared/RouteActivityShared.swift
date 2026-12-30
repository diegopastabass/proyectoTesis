// Código compartido entre la app (Runner) y la extensión de widgets para la ruta
// en curso en la pantalla bloqueada y la isla dinámica (Live Activity): los datos
// que se muestran y el botón "Comí".
//
// El botón (LiveActivityIntent) corre en el proceso de la app aunque se toque en la
// pantalla bloqueada: deja la acción en `RouteActionStore` y avisa a la app, que la
// aplica a la grabación (ver Runner/RouteActivityPlugin.swift).

import ActivityKit
import AppIntents
import Foundation

@available(iOS 16.2, *)
struct RouteActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// Desde cuándo cuenta el tiempo activo (lo hace avanzar el sistema).
    var elapsedFrom: Date
    /// Tiempo activo en segundos (fijo en pausa).
    var elapsedS: Int
    var paused: Bool
    var distanceM: Int
    /// Próximo aviso de comer.
    var nextFuelAt: Date?
    /// "20 g de carbohidratos".
    var dose: String?
  }

  /// running, cycling o trekking.
  var discipline: String
  var title: String
}

enum RouteActivityStyle {
  static func icon(_ discipline: String) -> String {
    switch discipline {
    case "cycling": return "figure.outdoor.cycle"
    case "trekking": return "figure.hiking"
    default: return "figure.run"
    }
  }

  static func distance(_ m: Int) -> String {
    let km = Double(m) / 1000
    guard km < 10 else { return String(format: "%.0f km", km) }
    let text = String(format: "%.1f km", km)
    return AppText.language == "es" ? text.replacingOccurrences(of: ".", with: ",") : text
  }
}

/// Acciones tocadas fuera de la app que aún no se aplican a la grabación.
enum RouteActionStore {
  static let key = "route-activity.actions"
  static let notification = Notification.Name("RouteActivityAction")

  private static var defaults: UserDefaults { UserDefaults(suiteName: HomeWidgetStore.appGroup) ?? .standard }

  static func add(_ kind: String) {
    var list = defaults.array(forKey: key) as? [[String: Any]] ?? []
    list.append(["kind": kind, "atMs": Int(Date().timeIntervalSince1970 * 1000)])
    defaults.set(list, forKey: key)
    NotificationCenter.default.post(name: notification, object: nil)
  }

  static func drain() -> [[String: Any]] {
    let list = defaults.array(forKey: key) as? [[String: Any]] ?? []
    defaults.removeObject(forKey: key)
    return list
  }
}

@available(iOS 17.0, *)
struct RouteFuelEatIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Comí"
  static let isDiscoverable = false

  init() {}

  func perform() async throws -> some IntentResult {
    RouteActionStore.add("eat")
    return .result()
  }
}
