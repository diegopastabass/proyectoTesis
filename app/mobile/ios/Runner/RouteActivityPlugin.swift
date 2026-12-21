// Canal `nutriapp/route_activity`: la app muestra, actualiza y quita la ruta en
// curso en la pantalla bloqueada y la isla dinámica (ActivityKit). El botón "Comí"
// de la actividad llega de vuelta como `action`. Ver
// lib/platform/route_activity/route_activity_service.dart.

import ActivityKit
import Flutter
import UIKit

final class RouteActivityPlugin: NSObject, FlutterPlugin {
  private var channel: FlutterMethodChannel?
  private var observer: NSObjectProtocol?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = RouteActivityPlugin()
    let channel = FlutterMethodChannel(name: "nutriapp/route_activity", binaryMessenger: registrar.messenger())
    instance.channel = channel
    registrar.addMethodCallDelegate(instance, channel: channel)
    instance.observer = NotificationCenter.default.addObserver(forName: RouteActionStore.notification, object: nil, queue: .main) { [weak instance] _ in
      // Con la app viva se entregan al tiro; si no, quedan para `drain`.
      for action in RouteActionStore.drain() {
        instance?.channel?.invokeMethod("action", arguments: action)
      }
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "update":
      guard let args = call.arguments as? [String: Any] else { return result(FlutterError(code: "args", message: "Faltan datos", details: nil)) }
      guard #available(iOS 16.2, *) else { return result(nil) }
      Task { @MainActor in
        await RouteActivityController.update(args)
        result(nil)
      }
    case "end":
      guard #available(iOS 16.2, *) else { return result(nil) }
      Task { @MainActor in
        await RouteActivityController.end()
        result(nil)
      }
    case "drain":
      result(RouteActionStore.drain())
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

@available(iOS 16.2, *)
@MainActor
enum RouteActivityController {
  private static func date(_ v: Any?) -> Date? {
    guard let ms = v as? Int else { return nil }
    return Date(timeIntervalSince1970: Double(ms) / 1000)
  }

  static func update(_ args: [String: Any]) async {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let state = RouteActivityAttributes.ContentState(
      elapsedFrom: date(args["elapsedFrom"]) ?? Date(),
      elapsedS: args["elapsedS"] as? Int ?? 0,
      paused: args["paused"] as? Bool ?? false,
      distanceM: args["distanceM"] as? Int ?? 0,
      nextFuelAt: date(args["nextFuelAt"]),
      dose: args["dose"] as? String
    )
    let discipline = args["discipline"] as? String ?? "running"
    let content = ActivityContent(state: state, staleDate: nil)
    if let current = Activity<RouteActivityAttributes>.activities.first {
      if current.attributes.discipline == discipline {
        await current.update(content)
        return
      }
      // Cambió la disciplina (el ícono va en los atributos): se reemplaza.
      await current.end(nil, dismissalPolicy: .immediate)
    }
    let attributes = RouteActivityAttributes(discipline: discipline, title: args["title"] as? String ?? "Ruta")
    do {
      _ = try Activity.request(attributes: attributes, content: content, pushType: nil)
    } catch {
      NSLog("No se pudo mostrar la ruta en la pantalla bloqueada: \(error)")
    }
  }

  static func end() async {
    for activity in Activity<RouteActivityAttributes>.activities {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }
}
