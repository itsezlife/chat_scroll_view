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
    tellOfCaptures(
      over: engineBridge.pluginRegistry.registrar(forPlugin: "AppScreen")!
        .messenger()
    )
  }

  // Nothing public keeps a window out of captures here; they can be seen: a
  // screenshot once taken, a recording (or another screen) while it runs.
  private func tellOfCaptures(over messenger: FlutterBinaryMessenger) {
    let screen = FlutterMethodChannel(
      name: "chat_scroll_view_example/screen",
      binaryMessenger: messenger
    )
    screen.setMethodCallHandler { call, result in
      guard call.method == "watch" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(UIScreen.main.isCaptured)
    }
    let center = NotificationCenter.default
    center.addObserver(
      forName: UIApplication.userDidTakeScreenshotNotification,
      object: nil,
      queue: .main
    ) { _ in screen.invokeMethod("screenshot", arguments: nil) }
    center.addObserver(
      forName: UIScreen.capturedDidChangeNotification,
      object: nil,
      queue: .main
    ) { _ in
      screen.invokeMethod("recorded", arguments: UIScreen.main.isCaptured)
    }
  }
}
