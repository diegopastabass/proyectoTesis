// Canal `nutriapp/device`: elegir un archivo de texto (importar el historial), pedir Face ID
// (fotos y medidas), sacar la foto de progreso con guía (PoseCamera.swift) y decir los avisos
// por voz del cardio sin cortar la música.
// Ver lib/platform/device/device_service.dart.

import AVFoundation
import Flutter
import LocalAuthentication
import UIKit
import UniformTypeIdentifiers

final class DevicePlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate, AVSpeechSynthesizerDelegate {
  private var pending: FlutterResult?
  private let voice = AVSpeechSynthesizer()
  private var camera: PoseCamera?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "nutriapp/device", binaryMessenger: registrar.messenger())
    let instance = DevicePlugin()
    instance.voice.delegate = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "pickTextFile":
      pickTextFile(result)
    case "canAuthenticate":
      result(LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil))
    case "authenticate":
      let reason = call.arguments as? String ?? ""
      LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
        DispatchQueue.main.async { result(ok) }
      }
    case "speak":
      let data = call.arguments as? [String: Any] ?? [:]
      speak(data["text"] as? String ?? "", language: data["language"] as? String ?? "es-CL")
      result(nil)
    case "stopSpeaking":
      voice.stopSpeaking(at: .immediate)
      result(nil)
    case "hasCamera":
      result(UIImagePickerController.isSourceTypeAvailable(.camera))
    case "posePhoto":
      posePhoto(call.arguments as? [String: Any] ?? [:], result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Archivo

  private func pickTextFile(_ result: @escaping FlutterResult) {
    guard pending == nil, let top = topController() else {
      result(FlutterError(code: "busy", message: "Ya hay un archivo por elegir", details: nil))
      return
    }
    pending = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.commaSeparatedText, .plainText, .text], asCopy: true)
    picker.delegate = self
    picker.allowsMultipleSelection = false
    top.present(picker, animated: true)
  }

  private func topController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    var top = window?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let reply = pending
    pending = nil
    guard let url = urls.first else {
      reply?(nil)
      return
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    do {
      let data = try Data(contentsOf: url)
      // Hojas de cálculo antiguas guardan en Latin-1.
      guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
        reply?(FlutterError(code: "encoding", message: "El archivo no es de texto", details: nil))
        return
      }
      reply?(text)
    } catch {
      reply?(FlutterError(code: "read", message: error.localizedDescription, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pending?(nil)
    pending = nil
  }

  // MARK: - Foto con la silueta encima

  private func posePhoto(_ data: [String: Any], _ result: @escaping FlutterResult) {
    guard camera == nil, let top = topController(), UIImagePickerController.isSourceTypeAvailable(.camera) else {
      result(FlutterError(code: "no_camera", message: "La cámara no está disponible", details: nil))
      return
    }
    func image(_ key: String) -> UIImage? { (data[key] as? FlutterStandardTypedData).flatMap { UIImage(data: $0.data) } }
    let next = PoseCamera(guide: image("guide"), ghost: image("ghost"), labels: PoseCamera.Labels(data)) { [weak self] photo in
      self?.camera = nil
      result(photo.map { FlutterStandardTypedData(bytes: $0) })
    }
    camera = next
    top.present(next.picker, animated: true)
  }

  // MARK: - Voz

  private func speak(_ text: String, language: String) {
    guard !text.isEmpty else { return }
    let session = AVAudioSession.sharedInstance()
    // Baja la música mientras habla y la deja como estaba al terminar.
    try? session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
    try? session.setActive(true)
    let phrase = AVSpeechUtterance(string: text)
    phrase.voice = AVSpeechSynthesisVoice(language: language) ?? AVSpeechSynthesisVoice(language: String(language.prefix(2)))
    voice.speak(phrase)
  }

  private func release() {
    guard !voice.isSpeaking else { return }
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { release() }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { release() }
}
