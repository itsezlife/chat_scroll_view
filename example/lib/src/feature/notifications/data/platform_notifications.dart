import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/platform_notifications.dart'
    as environment_specific;
import 'package:content_model/content_model.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;

/// Makes the platform's notifications: the one the build picks for the
/// platform it runs on, or a test's.
typedef PlatformNotificationsStarter =
    PlatformNotifications Function({
      required NoticeStrings strings,
      required NotificationPolicy policy,
      required KeyValueStore store,
      TransferEnvelope? envelope,
      NoticeToneUri? toneUri,
    });

/// How the system names the tone [id] so that a notification of its own can
/// play it; null for one it cannot.
typedef NoticeToneUri = Future<Uri?> Function(NoticeToneId id);

/// What one platform gives the message notifications: the sink that draws
/// them, the permission they need, and when it is asked.
///
/// Nothing in [start] or [afterFirstFrame] is awaited by the app's start:
/// the plugin and its channels come up behind the first frame, and a call
/// to the sink meanwhile waits for them.
abstract interface class PlatformNotifications {
  /// The platform's notifications as the build picks them (the local
  /// notifications plugin on a device, the browser's on the web).
  static const PlatformNotificationsStarter platform =
      environment_specific.$platformNotifications;

  /// Draws the notices, the badge, and reports the user's answers.
  NotificationSink get sink;

  /// The permission notifications need, or null where none is asked.
  NotificationAccessPort? get access;

  /// Whether the permission is asked when the chat list first shows
  /// (Android, iOS, macOS); a browser asks only from a click.
  bool get asksAtStart;

  /// Whether a refusal is explained and asked again (Android); iOS and
  /// macOS ask once.
  bool get explainsRefusals;

  /// Brings the platform's notifications up: the plugin, its channels and
  /// categories.
  Future<void> start();

  /// What waits for the first frame: the tap that launched the app, the
  /// answers given while it was not running.
  Future<void> afterFirstFrame();

  /// Stops reporting answers.
  void dispose();
}

/// Notifications drawn by a given [sink], with nothing to ask: a test's
/// fake, or a platform without notifications.
final class HeadlessNotifications implements PlatformNotifications {
  /// Draws through [sink].
  const HeadlessNotifications(this.sink);

  @override
  final NotificationSink sink;

  @override
  NotificationAccessPort? get access => null;

  @override
  bool get asksAtStart => false;

  @override
  bool get explainsRefusals => false;

  @override
  Future<void> start() async {}

  @override
  Future<void> afterFirstFrame() async {}

  @override
  void dispose() {}
}
