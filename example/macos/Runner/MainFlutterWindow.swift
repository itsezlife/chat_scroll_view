import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Content that blocks capture: the window is left out of screenshots and
    // recordings while its sharing type is none. What it goes back to is read
    // once, here: after a none some systems keep answering none.
    let usual = sharingType
    let system = FlutterMethodChannel(
      name: "chat_scroll_view_example/system",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    system.setMethodCallHandler { [weak self] call, result in
      guard call.method == "secureWindow" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let secure = (call.arguments as? Bool) ?? false
      self?.sharingType = secure ? .none : usual
      result(true)
    }

    // The screen being locked, in which the app plays no notice.
    FlutterEventChannel(
      name: "chat_scroll_view_example/quiet_modes",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    ).setStreamHandler(QuietModesStream())

    super.awakeFromNib()
  }
}

/// Tells the Dart side which quiet modes hold: `locked` while the screen is.
final class QuietModesStream: NSObject, FlutterStreamHandler {
  private var observers: [NSObjectProtocol] = []

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    let center = DistributedNotificationCenter.default()
    let states: [(String, [String])] = [
      ("com.apple.screenIsLocked", ["locked"]),
      ("com.apple.screenIsUnlocked", []),
    ]
    observers = states.map { name, modes in
      center.addObserver(
        forName: Notification.Name(name),
        object: nil,
        queue: .main
      ) { _ in events(modes) }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    observers.forEach(DistributedNotificationCenter.default().removeObserver)
    observers = []
    return nil
  }
}
