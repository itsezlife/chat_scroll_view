import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_answers_vm.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_channels_vm.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notification_access_vm.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notification_sink_vm.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;

/// The platform hook: the local notifications plugin (Android, iOS, macOS,
/// Linux, Windows).
PlatformNotifications $platformNotifications({
  required NoticeStrings strings,
  required NotificationPolicy policy,
  required KeyValueStore store,
  TransferEnvelope? envelope,
  NoticeToneUri? toneUri,
}) => PlatformNotifications$VM(
  strings: strings,
  policy: policy,
  store: store,
  envelope: envelope,
  toneUri: toneUri,
);

/// The local notifications plugin's life in the app: brought up with its
/// channels and categories, asked what launched the app, let go.
///
/// | Role | Type |
/// | --- | --- |
/// | drawing the notices and the badge | [NotificationSink$VM] |
/// | the permission | `NotificationAccessPort$Envelope`, `$Android`, `$Apple` |
/// | Android's channels | [NoticeChannels] |
/// | the user's answers, across isolates and runs | [NoticeAnswers] |
final class PlatformNotifications$VM implements PlatformNotifications {
  /// The notifications worded by [strings] under [policy]; [envelope] is
  /// Android's transfer envelope, whose permission is the notices'.
  PlatformNotifications$VM({
    required this.strings,
    required this.policy,
    required KeyValueStore store,
    TransferEnvelope? envelope,
    this.toneUri,
  }) : _store = store,
       _envelope = envelope;

  /// The words.
  final NoticeStrings strings;

  /// The platform's rules (the title form).
  final NotificationPolicy policy;

  /// Where Android's channels find a chosen tone.
  final NoticeToneUri? toneUri;

  final KeyValueStore _store;
  final TransferEnvelope? _envelope;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final TargetPlatform _platform = defaultTargetPlatform;
  final NoticeAnswers _answers = NoticeAnswers();
  late final NoticeChannels _channels = NoticeChannels(_plugin);

  Future<void>? _$started;

  bool get _android => _platform == TargetPlatform.android;

  @override
  late final NotificationSink sink = NotificationSink$VM(
    strings: strings,
    policy: policy,
    platform: _platform,
    ready: start,
    answers: _answers,
    channels: _channels,
    toneUri: toneUri,
    plugin: _plugin,
  );

  @override
  late final NotificationAccessPort? access = switch (_platform) {
    TargetPlatform.android => switch (_envelope) {
      final envelope? => NotificationAccessPort$Envelope(envelope),
      null => NotificationAccessPort$Android(_plugin),
    },
    TargetPlatform.iOS || TargetPlatform.macOS => NotificationAccessPort$Apple(
      _plugin,
      _store,
      macOS: _platform == TargetPlatform.macOS,
    ),
    _ => null,
  };

  @override
  bool get asksAtStart => access != null;

  @override
  bool get explainsRefusals => _android;

  @override
  Future<void> start() => _$started ??= _start();

  Future<void> _start() async {
    _answers.open();
    final reply = DarwinNotificationAction.text(
      NoticeAnswers.replyAction,
      strings.reply,
      buttonTitle: strings.reply,
      // The macOS plugin crashes without one.
      placeholder: '',
    );
    final read = DarwinNotificationAction.plain(
      NoticeAnswers.readAction,
      strings.markAsRead,
    );
    final darwin = DarwinInitializationSettings(
      // Asked once, when the chat list first shows (the prompt).
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory('r', actions: [reply, read]),
        DarwinNotificationCategory('gr', actions: [reply, read]),
        DarwinNotificationCategory('c', actions: [read]),
      ],
    );
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings(
          NotificationSink$VM.smallIcon,
        ),
        iOS: darwin,
        macOS: darwin,
        linux: LinuxInitializationSettings(defaultActionName: strings.reply),
        windows: const WindowsInitializationSettings(
          appName: 'Chat',
          appUserModelId: 'dev.itsezlife.chat',
          guid: 'b6f3c1e2-5a4d-4f7e-9c21-8d0e3a6b7f15',
        ),
      ),
      onDidReceiveNotificationResponse: _answers.received,
      onDidReceiveBackgroundNotificationResponse: $noticeResponseInBackground,
    );
    if (_android) {
      for (final kind in ChatKind.values) {
        await _channels.make(NoticeChannel.system(kind, strings));
      }
      await _channels.make(NoticeChannel.other(strings));
    }
  }

  @override
  Future<void> afterFirstFrame() async {
    await start();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch case NotificationAppLaunchDetails(
      didNotificationLaunchApp: true,
      :final notificationResponse?,
    )) {
      _answers.received(notificationResponse);
    }
    await _answers.readKept();
  }

  @override
  void dispose() => _answers.dispose();
}
