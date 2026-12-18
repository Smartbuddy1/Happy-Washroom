import Flutter
import UIKit
import UserNotifications
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  private var pending: FlutterResult?
  private var temporaryDirectory: URL?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    WorkmanagerPlugin.registerPeriodicTask(withIdentifier: "happywashroom.outlet.alerts", earliestBeginInSeconds: 900)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ bridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: bridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "smartbuddy/reports", binaryMessenger: bridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterError(code: "unavailable", message: "App unavailable", details: nil)); return }
      switch call.method {
      case "openPrivacyPolicy":
        guard let raw = call.arguments as? String, let url = URL(string: raw), url.scheme == "https", url.host != nil else {
          result(FlutterError(code: "policy", message: "Invalid policy URL", details: nil)); return
        }
        UIApplication.shared.open(url) { ok in
          if ok { result(nil) } else { result(FlutterError(code: "browser", message: "Cannot open policy", details: nil)) }
        }
      case "savePdf", "saveCsv":
        self.export(call, result: result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func export(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard pending == nil, let args = call.arguments as? [String: Any],
          let name = args["name"] as? String, !name.contains("/"), !name.isEmpty,
          let bytes = args["bytes"] as? FlutterStandardTypedData else {
      result(FlutterError(code: "export", message: "Cannot start export", details: nil)); return
    }
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard var presenter = scenes.first(where: { $0.activationState == .foregroundActive })?.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      result(FlutterError(code: "window", message: "No active window", details: nil)); return
    }
    while let next = presenter.presentedViewController { presenter = next }
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    pending = result
    temporaryDirectory = directory
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appendingPathComponent(name).appendingPathExtension(call.method == "saveCsv" ? "csv" : "pdf")
      try bytes.data.write(to: file, options: .atomic)
      let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
      picker.delegate = self
      picker.presentationController?.delegate = self
      presenter.present(picker, animated: true)
    } catch { finish(FlutterError(code: "export", message: error.localizedDescription, details: nil)) }
  }

  private func finish(_ value: Any) {
    let callback = pending
    pending = nil
    if let directory = temporaryDirectory { try? FileManager.default.removeItem(at: directory) }
    temporaryDirectory = nil
    callback?(value)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { finish(!urls.isEmpty) }
  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(false) }
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { finish(false) }
}
