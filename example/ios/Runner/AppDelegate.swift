import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // The message notifications' taps, actions and in-front presentation
    // reach the plugin.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // A notification action handled without the app's UI runs in an
    // engine of its own, which needs the plugins too.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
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
