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
    leaveSpeechModelsOutOfBackups()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // The models of speech can be fetched again, so no backup holds them: the
  // folder is there, marked, before the app puts anything in it.
  private func leaveSpeechModelsOutOfBackups() {
    let files = FileManager.default
    guard
      let support = files.urls(
        for: .applicationSupportDirectory, in: .userDomainMask
      ).first
    else { return }
    var folder = support.appendingPathComponent(
      "speech-models", isDirectory: true)
    try? files.createDirectory(at: folder, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? folder.setResourceValues(values)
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
    screenLight = ScreenLight(
      over: engineBridge.pluginRegistry.registrar(forPlugin: "AppScreenLight")!
        .messenger()
    )
  }

  private var screenLight: ScreenLight?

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

/// The screen as a light: its brightness goes up in a fifth of a second, and
/// back to what it was. The system keeps an app's brightness as the app is
/// left, so it is put back then too, at once.
private final class ScreenLight {
  private static let change: CFTimeInterval = 0.2

  private var before: CGFloat?
  private var link: CADisplayLink?
  private var way: (start: CFTimeInterval, from: CGFloat, to: CGFloat)?

  init(over messenger: FlutterBinaryMessenger) {
    let light = FlutterMethodChannel(
      name: "chat_scroll_view_example/light",
      binaryMessenger: messenger
    )
    light.setMethodCallHandler { [weak self] call, result in
      guard call.method == "bright" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.set(bright: call.arguments as? Bool == true)
      result(nil)
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(onLeft),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
  }

  private func set(bright: Bool) {
    if bright, before == nil {
      // One still on its way down goes to where it was before.
      before = way?.to ?? UIScreen.main.brightness
      go(to: 1)
    } else if !bright, let before {
      self.before = nil
      go(to: before)
    }
  }

  private func go(to brightness: CGFloat) {
    way = (CACurrentMediaTime(), UIScreen.main.brightness, brightness)
    guard link == nil else { return }
    let link = CADisplayLink(target: self, selector: #selector(onFrame))
    link.add(to: .main, forMode: .common)
    self.link = link
  }

  @objc private func onFrame() {
    guard let way else { return stop() }
    let share = min(1, (CACurrentMediaTime() - way.start) / Self.change)
    UIScreen.main.brightness = way.from + (way.to - way.from) * CGFloat(share)
    if share >= 1 { stop() }
  }

  @objc private func onLeft() {
    guard let last = before ?? way?.to else { return }
    before = nil
    stop()
    UIScreen.main.brightness = last
  }

  private func stop() {
    link?.invalidate()
    link = nil
    way = nil
  }
}
