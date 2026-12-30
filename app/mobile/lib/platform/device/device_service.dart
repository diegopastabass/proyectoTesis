/// Funciones chicas del teléfono, sobre el canal `nutriapp/device` (ver
/// ios/Runner/DevicePlugin.swift): elegir un archivo de texto, pedir Face ID, sacar una foto
/// con guía y decir una frase.
library;

import 'package:flutter/services.dart';

abstract interface class DeviceService {
  /// ¿Se pueden elegir archivos en este dispositivo?
  bool get picksFiles;

  /// El contenido del archivo elegido; null si se cerró sin elegir.
  Future<String?> pickTextFile();

  /// ¿Hay Face ID, Touch ID o código con que proteger algo?
  Future<bool> canAuthenticate();

  /// Pide Face ID, Touch ID o el código del iPhone. false si se canceló o falló.
  Future<bool> authenticate(String reason);

  /// Dice una frase bajando el volumen de lo que suena, sin detenerlo. `language` es "es-CL"
  /// o "en-US".
  Future<void> speak(String text, {required String language});

  Future<void> stopSpeaking();

  /// ¿Hay una cámara que pueda mostrar la guía de la pose?
  Future<bool> hasCamera();

  /// Abre la cámara con la silueta (`guide`, PNG) y la foto anterior (`ghost`) encima.
  /// Devuelve la foto en JPEG, o null si se canceló. `labels`: textos de sus botones.
  Future<Uint8List?> posePhoto({required Uint8List guide, Uint8List? ghost, required Map<String, String> labels});
}

class IosDeviceService implements DeviceService {
  static const _channel = MethodChannel('nutriapp/device');

  @override
  bool get picksFiles => true;

  @override
  Future<String?> pickTextFile() => _channel.invokeMethod<String>('pickTextFile');

  @override
  Future<bool> canAuthenticate() async => await _channel.invokeMethod<bool>('canAuthenticate') ?? false;

  @override
  Future<bool> authenticate(String reason) async => await _channel.invokeMethod<bool>('authenticate', reason) ?? false;

  @override
  Future<void> speak(String text, {required String language}) => _channel.invokeMethod('speak', {'text': text, 'language': language});

  @override
  Future<void> stopSpeaking() => _channel.invokeMethod('stopSpeaking');

  @override
  Future<bool> hasCamera() async => await _channel.invokeMethod<bool>('hasCamera') ?? false;

  @override
  Future<Uint8List?> posePhoto({required Uint8List guide, Uint8List? ghost, required Map<String, String> labels}) =>
      _channel.invokeMethod<Uint8List>('posePhoto', {'guide': guide, 'ghost': ghost, ...labels});
}

/// Web y pruebas: nada de esto existe.
class NoDeviceService implements DeviceService {
  const NoDeviceService();

  @override
  bool get picksFiles => false;

  @override
  Future<String?> pickTextFile() async => null;

  @override
  Future<bool> canAuthenticate() async => false;

  @override
  Future<bool> authenticate(String reason) async => true;

  @override
  Future<void> speak(String text, {required String language}) async {}

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<bool> hasCamera() async => false;

  @override
  Future<Uint8List?> posePhoto({required Uint8List guide, Uint8List? ghost, required Map<String, String> labels}) async => null;
}
