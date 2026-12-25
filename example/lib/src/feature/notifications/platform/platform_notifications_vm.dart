import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show DartPluginRegistrant, IsolateNameServer;

import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notice_avatar.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:l/l.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show TransferEnvelope;
import 'package:path_provider/path_provider.dart';

/// The platform hook: the local notifications plugin (Android, iOS, macOS,
/// Linux, Windows).
PlatformNotifications $platformNotifications({
  required NoticeStrings strings,
  required NotificationPolicy policy,
  required KeyValueStore store,
  TransferEnvelope? envelope,
}) => LocalNotifications(
  strings: strings,
  policy: policy,
  store: store,
  envelope: envelope,
);

/// The message notifications over the local notifications plugin.
///
/// | Platform | One chat's notification | Actions | Badge |
/// | --- | --- | --- | --- |
/// | Android | a conversation: the user and each message's sender as people with their initials' picture, the chat's title for a group, the last messages, under the summary when two or more chats show | Reply (not in a channel), Mark as read; a swipe is reported | the summary's number |
/// | iOS, macOS | the newest message, the thread the chat, a category per kind (`r`, `gr`, `c`) | Reply (not in a channel), Mark as read | the app's |
/// | Linux | the newest message | Mark as read | none |
/// | Windows | the newest message | Reply (not in a channel), Mark as read | none |
///
/// Android channels: one per kind of chat (`private`, `groups`,
/// `channels`) for a notice that alerts as the system does, one per kind
/// and in-app settings for a notice posted while the app is in front
/// (`private_ia_s1v0p1`: a channel keeps the sound it was made with, so a
/// change of the settings is a new channel), and `other` for the summary.
///
/// An action handled without the app's UI runs on an isolate of its own:
/// it hands the answer to the app's isolate when it runs, and otherwise
/// keeps it in a file the next run reads ([afterFirstFrame]).
final class LocalNotifications
    implements PlatformNotifications, NotificationSink {
  /// The notifications worded by [strings] under [policy]; [envelope] is
  /// Android's transfer envelope, whose permission is the notices'.
  LocalNotifications({
    required this.strings,
    required this.policy,
    required KeyValueStore store,
    TransferEnvelope? envelope,
    FlutterLocalNotificationsPlugin? plugin,
    TargetPlatform? platform,
  }) : _store = store,
       _envelope = envelope,
       _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _platform = platform ?? defaultTargetPlatform;

  /// The words.
  final NoticeStrings strings;

  /// The platform's rules (the title form).
  final NotificationPolicy policy;

  final KeyValueStore _store;
  final TransferEnvelope? _envelope;
  final FlutterLocalNotificationsPlugin _plugin;
  final TargetPlatform _platform;
  final NoticeAvatars _avatars = NoticeAvatars();

  Future<void>? _$started;
  ReceivePort? _$port;
  final List<void Function(NoticeResponse response)> _$listeners = [];
  final List<NoticeResponse> _$early = [];
  final Set<String> _$channels = {};
  final Map<CachedChatId, ChatNotices> _$shown = {};
  NoticeSummary? _$summary;

  static const String _group = 'messages';
  static const String _smallIcon = 'ic_stat_message';
  static const int _summaryId = 0x7ffffff0;
  static const String _replyAction = 'reply';
  static const String _readAction = 'read';

  /// The name the app's isolate takes answers under.
  static const String portName = 'notice_responses';

  /// The file an answer waits in when the app was not running.
  static const String pendingFile = 'notice_responses.jsonl';

  bool get _android => _platform == TargetPlatform.android;
  bool get _apple =>
      _platform == TargetPlatform.iOS || _platform == TargetPlatform.macOS;

  // --- PlatformNotifications --------------------------------------------------

  @override
  NotificationSink get sink => this;

  @override
  late final NotificationAccessPort? access = switch (_platform) {
    TargetPlatform.android => switch (_envelope) {
      final envelope? => EnvelopeNotificationAccess(envelope),
      null => _AndroidAccess(_plugin),
    },
    TargetPlatform.iOS || TargetPlatform.macOS => _AppleAccess(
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
    final port = _$port = ReceivePort();
    IsolateNameServer.removePortNameMapping(portName);
    IsolateNameServer.registerPortWithName(port.sendPort, portName);
    port.listen((message) {
      if (message case final String line) _receive(line);
    });
    final reply = DarwinNotificationAction.text(
      _replyAction,
      strings.reply,
      buttonTitle: strings.reply,
      // The plugin's macOS side takes the app down without one.
      placeholder: '',
    );
    final read = DarwinNotificationAction.plain(
      _readAction,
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
        android: const AndroidInitializationSettings(_smallIcon),
        iOS: darwin,
        macOS: darwin,
        linux: LinuxInitializationSettings(defaultActionName: strings.reply),
        windows: const WindowsInitializationSettings(
          appName: 'Chat',
          appUserModelId: 'dev.itsezlife.chat',
          guid: 'b6f3c1e2-5a4d-4f7e-9c21-8d0e3a6b7f15',
        ),
      ),
      onDidReceiveNotificationResponse: _onResponse,
      onDidReceiveBackgroundNotificationResponse: $noticeResponseInBackground,
    );
    if (_android) {
      for (final kind in ChatKind.values) {
        await _channel(_Channel.system(kind, strings));
      }
      await _channel(_Channel.other(strings));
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
      _onResponse(notificationResponse);
    }
    final file = await _pendingFile();
    if (file != null && file.existsSync()) {
      final lines = await file.readAsLines();
      await file.delete();
      lines.forEach(_receive);
    }
  }

  @override
  void dispose() {
    IsolateNameServer.removePortNameMapping(portName);
    _$port?.close();
    _$listeners.clear();
  }

  // --- NotificationSink ---------------------------------------------------------

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) async {
    await start();
    _$shown[chat.chat] = chat;
    final newest = chat.newest;
    final text = NoticeText.of(
      newest,
      strings: strings,
      form: policy.titleForm,
    );
    await _plugin.show(
      id: idOf(chat.chat),
      title: text.title,
      body: text.body,
      payload: NoticePayload(chat.chat, newest.messageId).encode(),
      notificationDetails: NotificationDetails(
        android: _android ? await _androidDetails(chat, alert) : null,
        iOS: _darwinDetails(chat, alert),
        macOS: _darwinDetails(chat, alert),
        linux: _linuxDetails(alert),
        windows: _windowsDetails(chat, alert),
      ),
    );
    if (_android && _$summary != null) await _drawSummary();
  }

  @override
  Future<void> remove(CachedChatId chat) async {
    await start();
    _$shown.remove(chat);
    await _plugin.cancel(id: idOf(chat));
  }

  @override
  Future<void> removeAll() async {
    await start();
    _$shown.clear();
    _$summary = null;
    await _plugin.cancelAll();
  }

  @override
  Future<void> summarize(NoticeSummary? summary) async {
    await start();
    _$summary = summary;
    if (summary == null) {
      await _plugin.cancel(id: _summaryId);
      return;
    }
    await _drawSummary();
  }

  @override
  Future<void> alert(NoticeAlert alert, {required CachedChatId chat}) async {
    // The app's own alerts (the banner, the in-app and in-chat sounds) are
    // the app's sink's; the platform has none.
  }

  @override
  Future<void> setBadge(int count) async {
    if (!_apple) return;
    if (!await AppBadgePlus.isSupported()) return;
    await AppBadgePlus.updateBadge(count);
  }

  @override
  void Function() listen(void Function(NoticeResponse response) onResponse) {
    _$listeners.add(onResponse);
    final early = List.of(_$early);
    _$early.clear();
    early.forEach(onResponse);
    return () => _$listeners.remove(onResponse);
  }

  // --- Ids ------------------------------------------------------------------------

  /// The notification id of [chat]: a hash of its id that stays the same
  /// across runs (a chat's notification is replaced, never doubled), below
  /// the summary's.
  static int idOf(CachedChatId chat) =>
      chat.value.codeUnits.fold(
        0x811c9dc5,
        (hash, unit) => ((hash ^ unit) * 0x01000193) & 0x7fffffff,
      ) %
      _summaryId;

  // --- Android --------------------------------------------------------------------

  Future<AndroidNotificationDetails> _androidDetails(
    ChatNotices chat,
    NoticeAlert alert,
  ) async {
    final channel = switch (alert) {
      NoticeAlert$InApp(:final sound, :final vibrate, :final preview) =>
        _Channel.inApp(
          chat.kind,
          strings,
          sound: sound,
          vibrate: vibrate,
          preview: preview,
        ),
      _ => _Channel.system(chat.kind, strings),
    };
    await _channel(channel);
    final quiet = alert.isQuiet;
    final group = chat.kind != ChatKind.direct;
    final messages = <Message>[
      for (final notice in chat.notices)
        Message(
          NoticeText.bodyOf(notice.preview, strings),
          notice.date,
          await _person(switch (chat.kind) {
            ChatKind.channel => chat.title,
            _ => notice.sender.name,
          }, key: '${notice.sender.id?.value ?? notice.sender.name}'),
        ),
    ];
    return AndroidNotificationDetails(
      channel.id,
      channel.name,
      icon: _smallIcon,
      importance: channel.importance,
      priority: quiet ? Priority.defaultPriority : Priority.high,
      category: AndroidNotificationCategory.message,
      groupKey: _group,
      groupAlertBehavior: GroupAlertBehavior.children,
      onlyAlertOnce: quiet,
      silent: quiet,
      when: chat.newest.date.millisecondsSinceEpoch,
      number: chat.unreadCount,
      styleInformation: MessagingStyleInformation(
        Person(name: strings.you, key: 'self'),
        conversationTitle: group ? chat.title : null,
        groupConversation: group,
        messages: messages,
      ),
      actions: [
        if (chat.kind != ChatKind.channel)
          AndroidNotificationAction(
            _replyAction,
            strings.reply,
            inputs: [AndroidNotificationActionInput(label: strings.reply)],
            semanticAction: SemanticAction.reply,
          ),
        AndroidNotificationAction(
          _readAction,
          strings.markAsRead,
          semanticAction: SemanticAction.markAsRead,
        ),
      ],
      dismissIsolate: NotificationDismissedIsolate.main,
    );
  }

  Future<Person> _person(String name, {required String key}) async {
    final picture = await _avatars.of(name);
    return Person(
      name: name,
      key: key,
      icon: switch (picture) {
        final bytes? => ByteArrayAndroidIcon(bytes),
        null => null,
      },
    );
  }

  Future<void> _channel(_Channel channel) async {
    if (!_$channels.add(channel.id)) return;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            channel.id,
            channel.name,
            importance: channel.importance,
            playSound: channel.sound,
            enableVibration: channel.vibrate,
          ),
        );
  }

  Future<void> _drawSummary() async {
    final summary = _$summary;
    if (summary == null) return;
    final line = strings.summary(summary.messages, summary.chats);
    final chats = _$shown.values.toList()
      ..sort((a, b) => b.newest.date.compareTo(a.newest.date));
    await _plugin.show(
      id: _summaryId,
      title: line,
      body: line,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _Channel.other(strings).id,
          strings.other,
          icon: _smallIcon,
          groupKey: _group,
          setAsGroupSummary: true,
          groupAlertBehavior: GroupAlertBehavior.children,
          onlyAlertOnce: true,
          silent: true,
          number: summary.messages,
          styleInformation: InboxStyleInformation([
            for (final chat in chats.take(10))
              strings.senderLine(
                chat.title,
                NoticeText.bodyOf(chat.newest.preview, strings),
              ),
          ], summaryText: line),
        ),
      ),
    );
  }

  // --- Apple, Linux, Windows ----------------------------------------------------

  DarwinNotificationDetails? _darwinDetails(
    ChatNotices chat,
    NoticeAlert alert,
  ) {
    if (!_apple) return null;
    final quiet = alert.isQuiet;
    return DarwinNotificationDetails(
      threadIdentifier: chat.chat.value,
      categoryIdentifier: switch (chat.kind) {
        ChatKind.direct => 'r',
        ChatKind.group => 'gr',
        ChatKind.channel => 'c',
      },
      // A quiet post (a catch-up, an update) goes to the list without a
      // banner or a sound.
      presentAlert: !quiet,
      presentBanner: !quiet,
      presentList: true,
      presentSound: !quiet,
      interruptionLevel: quiet
          ? InterruptionLevel.passive
          : InterruptionLevel.active,
      dismissIsolate: NotificationDismissedIsolate.main,
    );
  }

  LinuxNotificationDetails? _linuxDetails(NoticeAlert alert) =>
      _platform == TargetPlatform.linux
      ? LinuxNotificationDetails(
          category: LinuxNotificationCategory.imReceived,
          suppressSound: alert.isQuiet,
          actions: [
            LinuxNotificationAction(
              key: _readAction,
              label: strings.markAsRead,
            ),
          ],
        )
      : null;

  WindowsNotificationDetails? _windowsDetails(
    ChatNotices chat,
    NoticeAlert alert,
  ) {
    if (_platform != TargetPlatform.windows) return null;
    final newest = chat.newest.messageId;
    String action(String id) =>
        NoticePayload(chat.chat, newest, action: id).encode();
    return WindowsNotificationDetails(
      inputs: [
        if (chat.kind != ChatKind.channel)
          WindowsTextInput(id: _replyAction, placeHolderContent: strings.reply),
      ],
      actions: [
        if (chat.kind != ChatKind.channel)
          WindowsAction(
            content: strings.reply,
            arguments: action(_replyAction),
            inputId: _replyAction,
          ),
        WindowsAction(
          content: strings.markAsRead,
          arguments: action(_readAction),
        ),
      ],
      audio: alert.isQuiet ? WindowsNotificationAudio.silent() : null,
    );
  }

  // --- Answers --------------------------------------------------------------------

  void _onResponse(NotificationResponse response) {
    if (responseOf(response) case final answer?) _deliver(answer);
  }

  // An answer handed over by the background isolate, or read from the
  // file it kept.
  void _receive(String line) {
    try {
      if (jsonDecode(line) case final Map<String, Object?> json) {
        if (responseOf(_ResponseWire.decode(json)) case final answer?) {
          _deliver(answer);
        }
      }
    } on Object catch (error, stackTrace) {
      l.w('A notification answer did not read: $error', stackTrace);
    }
  }

  void _deliver(NoticeResponse response) {
    if (_$listeners.isEmpty) {
      _$early.add(response);
      return;
    }
    for (final listener in List.of(_$listeners)) {
      listener(response);
    }
  }

  /// [response] as the model reads it; null for one that is not a chat's
  /// (the summary).
  static NoticeResponse? responseOf(NotificationResponse response) {
    final payload = NoticePayload.decode(response.payload);
    if (payload == null) return null;
    // Windows names the action in its arguments, the others beside them.
    final action = payload.action ?? response.actionId;
    final input = response.input ?? response.data[_replyAction];
    return switch ((response.notificationResponseType, action)) {
      (NotificationResponseType.notificationDismissed, _) =>
        NoticeResponse.swiped(payload.chat, upTo: payload.messageId),
      (_, _replyAction) => switch (input) {
        final String text when text.trim().isNotEmpty => NoticeResponse.replied(
          payload.chat,
          text: text.trim(),
          toMessage: payload.messageId,
        ),
        _ => null,
      },
      (_, _readAction) => NoticeResponse.markedRead(
        payload.chat,
        maxId: payload.messageId,
      ),
      _ => NoticeResponse.opened(payload.chat, messageId: payload.messageId),
    };
  }

  static Future<File?> _pendingFile() async {
    try {
      final directory = await getApplicationSupportDirectory();
      return File('${directory.path}/$pendingFile');
    } on Object catch (error) {
      l.w('No folder for the notification answers: $error');
      return null;
    }
  }
}

/// An action answered without the app's UI, on an isolate of its own: the
/// answer goes to the app's isolate when it runs, else into a file the
/// next run reads.
@pragma('vm:entry-point')
Future<void> $noticeResponseInBackground(NotificationResponse response) async {
  final line = jsonEncode(_ResponseWire.encode(response));
  if (IsolateNameServer.lookupPortByName(LocalNotifications.portName)
      case final port?) {
    port.send(line);
    return;
  }
  DartPluginRegistrant.ensureInitialized();
  final file = await LocalNotifications._pendingFile();
  await file?.writeAsString('$line\n', mode: FileMode.append, flush: true);
}

/// What a notification carries to its answers: its chat and newest message,
/// and on Windows the action (its arguments are all an action carries).
@immutable
final class NoticePayload {
  /// The payload of [chat]'s notification up to [messageId].
  const NoticePayload(this.chat, this.messageId, {this.action});

  /// [source] read; null for a payload of another kind (the summary's).
  static NoticePayload? decode(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      return switch (jsonDecode(source)) {
        {'c': final String chat, 'm': final int id} => NoticePayload(
          CachedChatId(chat),
          id,
          action: switch (jsonDecode(source)) {
            {'a': final String action} => action,
            _ => null,
          },
        ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// The chat.
  final CachedChatId chat;

  /// The newest message the notification showed.
  final int messageId;

  /// The action, where the platform carries it here.
  final String? action;

  /// `{"c": chat, "m": id}`, with `"a"` when there is an action.
  String encode() =>
      jsonEncode({'c': chat.value, 'm': messageId, 'a': ?action});
}

/// A [NotificationResponse] across isolates and runs, as one JSON line.
abstract final class _ResponseWire {
  static Map<String, Object?> encode(NotificationResponse response) => {
    'type': response.notificationResponseType.name,
    'action': response.actionId,
    'input': response.input,
    'payload': response.payload,
  };

  static NotificationResponse decode(Map<String, Object?> json) =>
      NotificationResponse(
        notificationResponseType: switch (json['type']) {
          final String name => NotificationResponseType.values.byName(name),
          _ => NotificationResponseType.selectedNotificationAction,
        },
        actionId: switch (json['action']) {
          final String action => action,
          _ => null,
        },
        input: switch (json['input']) {
          final String input => input,
          _ => null,
        },
        payload: switch (json['payload']) {
          final String payload => payload,
          _ => null,
        },
      );
}

/// An Android notification channel the notices post on.
@immutable
final class _Channel {
  const _Channel._({
    required this.id,
    required this.name,
    required this.importance,
    this.sound = true,
    this.vibrate = true,
  });

  /// [kind]'s channel for a notice that alerts as the system does.
  factory _Channel.system(ChatKind kind, NoticeStrings strings) => _Channel._(
    id: _base(kind),
    name: _name(kind, strings),
    importance: Importance.high,
  );

  /// [kind]'s channel for a notice posted while the app is in front,
  /// alerting by the in-app settings.
  factory _Channel.inApp(
    ChatKind kind,
    NoticeStrings strings, {
    required bool sound,
    required bool vibrate,
    required bool preview,
  }) {
    String flag({required bool on}) => on ? '1' : '0';
    return _Channel._(
      id:
          '${_base(kind)}_ia_s${flag(on: sound)}v${flag(on: vibrate)}'
          'p${flag(on: preview)}',
      name: '${strings.inApp}: ${_name(kind, strings)}',
      importance: switch ((preview, sound || vibrate)) {
        (true, _) => Importance.high,
        (false, true) => Importance.defaultImportance,
        (false, false) => Importance.low,
      },
      sound: sound,
      vibrate: vibrate,
    );
  }

  /// The summary's channel: it never alerts.
  factory _Channel.other(NoticeStrings strings) => _Channel._(
    id: 'other',
    name: strings.other,
    importance: Importance.low,
    sound: false,
    vibrate: false,
  );

  static String _base(ChatKind kind) => switch (kind) {
    ChatKind.direct => 'private',
    ChatKind.group => 'groups',
    ChatKind.channel => 'channels',
  };

  static String _name(ChatKind kind, NoticeStrings strings) => switch (kind) {
    ChatKind.direct => strings.privateChats,
    ChatKind.group => strings.groups,
    ChatKind.channel => strings.channels,
  };

  final String id;
  final String name;
  final Importance importance;
  final bool sound;
  final bool vibrate;
}

/// Android's access without a transfer envelope: the plugin's own ask.
final class _AndroidAccess implements NotificationAccessPort {
  const _AndroidAccess(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<NotificationAccess> access() async =>
      switch (await _android?.areNotificationsEnabled()) {
        true => NotificationAccess.granted,
        _ => NotificationAccess.askable,
      };

  @override
  Future<NotificationAccess> request() async =>
      switch (await _android?.requestNotificationsPermission()) {
        true => NotificationAccess.granted,
        _ => NotificationAccess.blocked,
      };

  @override
  Future<void> openSettings() async {
    await _android?.openAppNotificationSettings();
  }
}

/// iOS and macOS: the system asks once and never again, so whether it
/// asked is kept ([KeyValueStore]); asked and not enabled is blocked.
final class _AppleAccess implements NotificationAccessPort {
  _AppleAccess(this._plugin, this._store, {required this.macOS});

  final FlutterLocalNotificationsPlugin _plugin;
  final KeyValueStore _store;
  final bool macOS;

  static const String _namespace = 'notification_access';
  static const String _askedKey = 'asked';

  Future<bool?> _enabled() async {
    final options = macOS
        ? await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.checkPermissions()
        : await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.checkPermissions();
    return options?.isEnabled;
  }

  @override
  Future<NotificationAccess> access() async {
    if (await _enabled() ?? false) return NotificationAccess.granted;
    final asked = await _store.read(_namespace, _askedKey);
    return switch (asked) {
      null => NotificationAccess.askable,
      _ => NotificationAccess.blocked,
    };
  }

  @override
  Future<NotificationAccess> request() async {
    await _store.write(
      _namespace,
      _askedKey,
      const StoredValue('1', version: 1),
    );
    final granted = macOS
        ? await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true)
        : await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, badge: true, sound: true);
    return (granted ?? false)
        ? NotificationAccess.granted
        : NotificationAccess.blocked;
  }

  @override
  Future<void> openSettings() async {
    if (macOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.openAppNotificationSettings();
    } else {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.openAppNotificationSettings();
    }
  }
}
