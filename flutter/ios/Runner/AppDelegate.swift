import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let diaryFiles = DiaryFiles()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "app.formadiary.forma/diary-files",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler(diaryFiles.handle)
  }
}

private final class DiaryFiles: NSObject, UIDocumentPickerDelegate {
  private let maxBytes = 32 * 1024 * 1024
  private var pending: FlutterResult?
  private var exportDirectory: URL?

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "import" || call.method == "export" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard pending == nil, let presenter = presentingController() else {
      result(FlutterError(code: "picker-unavailable", message: nil, details: nil))
      return
    }

    let picker: UIDocumentPickerViewController
    if call.method == "import" {
      picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true)
    } else {
      guard let arguments = call.arguments as? [String: String],
        let filename = arguments["filename"],
        URL(fileURLWithPath: filename).lastPathComponent == filename,
        filename.hasSuffix(".json"),
        let contents = arguments["contents"]
      else {
        result(FlutterError(code: "invalid-file", message: nil, details: nil))
        return
      }
      guard contents.utf8.count <= maxBytes else {
        result(FlutterError(code: "file-too-large", message: nil, details: nil))
        return
      }
      let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("forma-backup-" + UUID().uuidString, isDirectory: true)
      let file = directory.appendingPathComponent(filename)
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        try contents.write(to: file, atomically: true, encoding: .utf8)
      } catch {
        try? FileManager.default.removeItem(at: directory)
        result(FlutterError(code: "file-write", message: nil, details: nil))
        return
      }
      exportDirectory = directory
      picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
    }
    pending = result
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let file = urls.first else {
      finish(nil)
      return
    }
    if exportDirectory != nil {
      finish(true)
      return
    }
    let accessing = file.startAccessingSecurityScopedResource()
    defer {
      if accessing { file.stopAccessingSecurityScopedResource() }
    }
    do {
      let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      guard size <= maxBytes else {
        finish(FlutterError(code: "file-too-large", message: nil, details: nil))
        return
      }
      let data = try Data(contentsOf: file)
      guard data.count <= maxBytes else {
        finish(FlutterError(code: "file-too-large", message: nil, details: nil))
        return
      }
      finish(FlutterStandardTypedData(bytes: data))
    } catch {
      finish(FlutterError(code: "file-read", message: nil, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(nil)
  }

  private func finish(_ value: Any?) {
    let reply = pending
    pending = nil
    if let directory = exportDirectory {
      try? FileManager.default.removeItem(at: directory)
      exportDirectory = nil
    }
    reply?(value)
  }

  private func presentingController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var presenter = scene?.keyWindow?.rootViewController
    while let presented = presenter?.presentedViewController {
      presenter = presented
    }
    return presenter
  }
}
