import AVFoundation
import SwiftUI
import UIKit

/// Sheet presenting a live camera QR scanner for provisioning the 32-byte PSK.
struct QRScannerView: View {
  let onCodeScanned: (String) -> Void

  @Environment(\.dismiss) private var dismiss
  @State private var cameraState: CameraState = .checking

  private enum CameraState: Equatable {
    case checking
    case ready
    case denied
    case unavailable(String)
  }

  var body: some View {
    NavigationStack {
      ZStack {
        Color.black.ignoresSafeArea()

        switch cameraState {
        case .checking:
          ProgressView("Requesting camera access...")
            .tint(.white)
            .foregroundStyle(.white)

        case .ready:
          QRCameraPreview(
            onCodeScanned: { code in
              onCodeScanned(code)
              dismiss()
            },
            onFailure: { reason in
              cameraState = .unavailable(reason)
            }
          )
          .ignoresSafeArea()

          VStack(spacing: 20) {
            Spacer()
            RoundedRectangle(cornerRadius: 24, style: .continuous)
              .strokeBorder(Color.white.opacity(0.85), lineWidth: 3)
              .frame(width: 240, height: 240)
              .shadow(color: .black.opacity(0.4), radius: 12)
            Text("Point at your 32-byte PSK QR code")
              .font(.subheadline.weight(.medium))
              .foregroundStyle(.white)
              .padding(.horizontal, 16)
              .padding(.vertical, 8)
              .background(.ultraThinMaterial, in: Capsule())
            Spacer()
          }

        case .denied:
          ContentUnavailableView {
            Label("Camera Access Denied", systemImage: "camera.slash")
          } description: {
            Text(
              "Enable camera access in iOS Settings to scan a QR code, or paste the 64-character hex key directly."
            )
          } actions: {
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
              Link("Open Settings", destination: settingsURL)
                .buttonStyle(.borderedProminent)
            }
          }
          .preferredColorScheme(.dark)

        case .unavailable(let reason):
          ContentUnavailableView(
            "Camera Unavailable",
            systemImage: "qrcode.viewfinder",
            description: Text(reason)
          )
          .preferredColorScheme(.dark)
        }
      }
      .navigationTitle("Scan Key QR")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
      }
      .task {
        await checkCameraPermission()
      }
    }
  }

  @MainActor
  private func checkCameraPermission() async {
    guard AVCaptureDevice.default(for: .video) != nil else {
      cameraState = .unavailable(
        "No camera is available on this device. Paste the 64-character hex key instead.")
      return
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      cameraState = .ready
    case .notDetermined:
      let granted = await AVCaptureDevice.requestAccess(for: .video)
      cameraState = granted ? .ready : .denied
    case .denied, .restricted:
      cameraState = .denied
    @unknown default:
      cameraState = .denied
    }
  }
}

private struct QRCameraPreview: UIViewControllerRepresentable {
  let onCodeScanned: (String) -> Void
  let onFailure: (String) -> Void

  func makeUIViewController(context: Context) -> QRScannerViewController {
    let controller = QRScannerViewController()
    controller.onCodeScanned = onCodeScanned
    controller.onFailure = onFailure
    return controller
  }

  func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {
    uiViewController.onCodeScanned = onCodeScanned
    uiViewController.onFailure = onFailure
  }
}

private final class QRScannerViewController: UIViewController {
  var onCodeScanned: ((String) -> Void)? {
    didSet { camera.onCodeScanned = onCodeScanned }
  }
  var onFailure: ((String) -> Void)? {
    didSet { camera.onFailure = onFailure }
  }

  private let camera = QRCameraController()
  private var previewLayer: AVCaptureVideoPreviewLayer?

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black

    let layer = AVCaptureVideoPreviewLayer(session: camera.captureSession)
    layer.videoGravity = .resizeAspectFill
    layer.frame = view.bounds
    view.layer.addSublayer(layer)
    previewLayer = layer

    camera.configureAndStart()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    previewLayer?.frame = view.bounds
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    camera.resume()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    camera.stop()
  }
}

private final class QRCameraController: NSObject, AVCaptureMetadataOutputObjectsDelegate {
  let captureSession = AVCaptureSession()
  var onCodeScanned: ((String) -> Void)?
  var onFailure: ((String) -> Void)?

  private let sessionQueue = DispatchQueue(label: "com.danielsuo.pacificakey.qr-session")
  private var isConfigured = false
  private var hasScanned = false

  func configureAndStart() {
    sessionQueue.async { [weak self] in
      self?.configureAndStartSession()
    }
  }

  func resume() {
    sessionQueue.async { [weak self] in
      guard let self, self.isConfigured, !self.captureSession.isRunning else { return }
      self.captureSession.startRunning()
    }
  }

  func stop() {
    sessionQueue.async { [weak self] in
      guard let self, self.captureSession.isRunning else { return }
      self.captureSession.stopRunning()
    }
  }

  private func configureAndStartSession() {
    guard !isConfigured else { return }

    guard let device = AVCaptureDevice.default(for: .video) else {
      reportFailure("No video capture device found.")
      return
    }

    let input: AVCaptureDeviceInput
    do {
      input = try AVCaptureDeviceInput(device: device)
    } catch {
      reportFailure("Could not open camera: \(error.localizedDescription)")
      return
    }

    captureSession.beginConfiguration()
    guard captureSession.canAddInput(input) else {
      captureSession.commitConfiguration()
      reportFailure("Could not attach camera input.")
      return
    }
    captureSession.addInput(input)

    let metadataOutput = AVCaptureMetadataOutput()
    guard captureSession.canAddOutput(metadataOutput) else {
      captureSession.commitConfiguration()
      reportFailure("Could not attach QR metadata output.")
      return
    }
    captureSession.addOutput(metadataOutput)
    metadataOutput.setMetadataObjectsDelegate(self, queue: .main)

    guard metadataOutput.availableMetadataObjectTypes.contains(.qr) else {
      captureSession.commitConfiguration()
      reportFailure("QR code scanning is not supported by this camera.")
      return
    }
    metadataOutput.metadataObjectTypes = [.qr]
    captureSession.commitConfiguration()

    isConfigured = true
    captureSession.startRunning()
  }

  private func reportFailure(_ message: String) {
    DispatchQueue.main.async { [weak self] in
      self?.onFailure?(message)
    }
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput,
    didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    guard !hasScanned else { return }
    guard
      let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
      object.type == .qr,
      let value = object.stringValue,
      !value.isEmpty
    else {
      return
    }
    hasScanned = true
    sessionQueue.async { [weak self] in
      self?.captureSession.stopRunning()
    }
    onCodeScanned?(value)
  }
}
