import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let paths = FlutterMethodChannel(
      name: "chat_scroll_view_example/paths",
      binaryMessenger: engineBridge.pluginRegistry.registrar(
        forPlugin: "AppPaths"
      )!.messenger()
    )
    paths.setMethodCallHandler { call, result in
      guard call.method == "cacheDir" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
          .first?.path
      )
    }
    let channel = FlutterMethodChannel(
      name: "chat_scroll_view_example/selection_cap_haptic",
      binaryMessenger: engineBridge.pluginRegistry.registrar(
        forPlugin: "SelectionCapHaptic"
      )!.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "playError" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let generator = UINotificationFeedbackGenerator()
      generator.prepare()
      generator.notificationOccurred(.error)
      result(nil)
    }
  }
}
