// Cámara para las fotos de progreso: la del sistema, con la silueta de la pose y la foto
// anterior encima para repetir el encuadre, y un temporizador para sacársela sin ayuda.
// La foto no se guarda en el carrete: vuelve a la app, que la deja solo en el teléfono.

import UIKit

final class PoseCamera: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
  struct Labels {
    let cancel: String
    let shoot: String
    let timer: String
    let flip: String
    let previous: String

    init(_ data: [String: Any]) {
      cancel = data["cancel"] as? String ?? "Cancelar"
      shoot = data["shoot"] as? String ?? "Sacar foto"
      timer = data["timer"] as? String ?? "Temporizador"
      flip = data["flip"] as? String ?? "Cambiar de cámara"
      previous = data["previous"] as? String ?? "Foto anterior"
    }
  }

  let picker = UIImagePickerController()
  private let labels: Labels
  private let guide = UIImageView()
  private let ghost = UIImageView()
  private let countLabel = UILabel()
  private let timerButton = UIButton(type: .system)
  private let shootButton = UIButton(type: .custom)
  private let done: (Data?) -> Void
  private var seconds = 0
  private var countdown: Timer?
  private var finished = false

  init(guide guideImage: UIImage?, ghost ghostImage: UIImage?, labels: Labels, done: @escaping (Data?) -> Void) {
    self.labels = labels
    self.done = done
    super.init()
    guide.image = guideImage
    ghost.image = ghostImage
    picker.sourceType = .camera
    picker.cameraCaptureMode = .photo
    picker.showsCameraControls = false
    picker.modalPresentationStyle = .fullScreen
    picker.delegate = self
    picker.cameraOverlayView = buildOverlay()
  }

  private func buildOverlay() -> UIView {
    let screen = UIScreen.main.bounds
    let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    let top = window?.safeAreaInsets.top ?? 44
    // Sin sus controles, el sistema dibuja la imagen (3:4) pegada arriba: se baja al área segura.
    let preview = CGRect(x: 0, y: top, width: screen.width, height: screen.width * 4 / 3)
    picker.cameraViewTransform = CGAffineTransform(translationX: 0, y: top)

    let overlay = UIView(frame: screen)
    overlay.backgroundColor = .clear
    ghost.frame = preview
    ghost.contentMode = .scaleAspectFill
    ghost.clipsToBounds = true
    ghost.alpha = 0.35
    guide.frame = preview
    guide.contentMode = .scaleAspectFit
    guide.alpha = 0.85
    countLabel.frame = preview
    countLabel.textAlignment = .center
    countLabel.textColor = .white
    countLabel.font = .systemFont(ofSize: 120, weight: .bold)
    countLabel.shadowColor = .black
    countLabel.isHidden = true
    overlay.addSubview(ghost)
    overlay.addSubview(guide)
    overlay.addSubview(countLabel)

    shootButton.backgroundColor = .white
    shootButton.layer.cornerRadius = 36
    shootButton.layer.borderWidth = 4
    shootButton.layer.borderColor = UIColor.lightGray.cgColor
    shootButton.accessibilityLabel = labels.shoot
    shootButton.addTarget(self, action: #selector(shoot), for: .touchUpInside)

    let cancel = button(title: labels.cancel, action: #selector(cancelled))
    let flip = button(symbol: "arrow.triangle.2.circlepath.camera", label: labels.flip, action: #selector(flipCamera))
    configureTimer()
    timerButton.tintColor = .white
    timerButton.addTarget(self, action: #selector(nextTimer), for: .touchUpInside)

    var right: [UIView] = [timerButton, flip]
    if ghost.image != nil {
      right.insert(button(symbol: "person.2", label: labels.previous, action: #selector(toggleGhost)), at: 0)
    }
    let leftStack = UIStackView(arrangedSubviews: [cancel])
    let rightStack = UIStackView(arrangedSubviews: right)
    rightStack.spacing = 4
    for view in [leftStack, rightStack, shootButton] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      overlay.addSubview(view)
    }
    let centerY = min(preview.maxY + (screen.height - preview.maxY) / 2, screen.height - 70)
    NSLayoutConstraint.activate([
      shootButton.widthAnchor.constraint(equalToConstant: 72),
      shootButton.heightAnchor.constraint(equalToConstant: 72),
      shootButton.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
      shootButton.centerYAnchor.constraint(equalTo: overlay.topAnchor, constant: centerY),
      leftStack.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 8),
      leftStack.centerYAnchor.constraint(equalTo: shootButton.centerYAnchor),
      rightStack.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -8),
      rightStack.centerYAnchor.constraint(equalTo: shootButton.centerYAnchor),
    ])
    return overlay
  }

  private func button(title: String? = nil, symbol: String? = nil, label: String? = nil, action: Selector) -> UIButton {
    let b = UIButton(type: .system)
    b.tintColor = .white
    if let title { b.setTitle(title, for: .normal) }
    if let symbol { b.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)), for: .normal) }
    b.accessibilityLabel = label ?? title
    b.addTarget(self, action: action, for: .touchUpInside)
    // Al menos 44 puntos para el dedo.
    b.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    b.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    return b
  }

  private func configureTimer() {
    timerButton.setImage(UIImage(systemName: "timer", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)), for: .normal)
    timerButton.setTitle(seconds == 0 ? nil : " \(seconds) s", for: .normal)
    timerButton.accessibilityLabel = labels.timer
    timerButton.accessibilityValue = seconds == 0 ? "0 s" : "\(seconds) s"
    if timerButton.constraints.isEmpty {
      timerButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
      timerButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    }
  }

  @objc private func nextTimer() {
    seconds = seconds == 0 ? 5 : seconds == 5 ? 10 : 0
    configureTimer()
  }

  @objc private func toggleGhost() { ghost.isHidden.toggle() }

  @objc private func flipCamera() {
    let next: UIImagePickerController.CameraDevice = picker.cameraDevice == .rear ? .front : .rear
    if UIImagePickerController.isCameraDeviceAvailable(next) { picker.cameraDevice = next }
  }

  @objc private func shoot() {
    guard countdown == nil else { return }
    guard seconds > 0 else {
      shootButton.isEnabled = false
      picker.takePicture()
      return
    }
    var left = seconds
    countLabel.text = "\(left)"
    countLabel.isHidden = false
    shootButton.isEnabled = false
    countdown = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
      guard let self else {
        timer.invalidate()
        return
      }
      left -= 1
      if left > 0 {
        self.countLabel.text = "\(left)"
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        return
      }
      timer.invalidate()
      self.countdown = nil
      self.countLabel.isHidden = true
      self.picker.takePicture()
    }
  }

  @objc private func cancelled() { finish(nil) }

  private func finish(_ data: Data?) {
    guard !finished else { return }
    finished = true
    countdown?.invalidate()
    picker.dismiss(animated: true) { self.done(data) }
  }

  func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
    guard let image = info[.originalImage] as? UIImage else {
      finish(nil)
      return
    }
    finish(PoseCamera.jpeg(image, maxSide: 1440))
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }

  /// Derecha, sin datos de lugar y con un tamaño razonable.
  static func jpeg(_ image: UIImage, maxSide: CGFloat) -> Data? {
    let scale = min(1, maxSide / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }.jpegData(compressionQuality: 0.85)
  }
}
