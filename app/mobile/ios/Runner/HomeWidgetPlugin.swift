// Canal `nutriapp/home_widget`: la app entrega el resumen del día y se piden
// redibujar los widgets. Ver lib/platform/home_widget/home_widget_service.dart.

import Flutter
import UIKit
import WidgetKit

final class HomeWidgetPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "nutriapp/home_widget", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(HomeWidgetPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "update", let data = call.arguments as? [String: Any] else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard HomeWidgetStore.defaults != nil else {
      result(FlutterError(code: "app-group", message: "Falta el grupo de apps \(HomeWidgetStore.appGroup) en las capacidades", details: nil))
      return
    }
    HomeWidgetStore.save(data)
    WidgetCenter.shared.reloadTimelines(ofKind: HomeWidgetKind.summary)
    result(nil)
  }
}

enum HomeWidgetKind {
  static let summary = "HomeSummaryWidget"
}
