import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationWillFinishLaunching(_ notification: Notification) {
    leaveSpeechModelsOutOfBackups()
    super.applicationWillFinishLaunching(notification)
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
    var folder = support
      .appendingPathComponent(Bundle.main.bundleIdentifier ?? "")
      .appendingPathComponent(
      "speech-models", isDirectory: true)
    try? files.createDirectory(at: folder, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? folder.setResourceValues(values)
  }
}
