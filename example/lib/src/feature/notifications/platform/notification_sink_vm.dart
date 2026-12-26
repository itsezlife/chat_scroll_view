import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_answers_vm.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notice_channels_vm.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notice_avatar.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// The notice board drawn by the local notifications plugin.
///
/// | Platform | One chat's notification | Actions | Badge |
/// | --- | --- | --- | --- |
/// | Android | a conversation: the user and each message's sender as people with their initials' picture, the chat's title for a group, the last messages, under the summary when two or more chats show | Reply (not in a channel), Mark as read; a swipe is reported | the summary's number |
/// | iOS, macOS | the newest message, the thread the chat, a category per kind (`r`, `gr`, `c`) | Reply (not in a channel), Mark as read | the app's |
/// | Linux | the newest message | Mark as read | none |
/// | Windows | the newest message | Reply (not in a channel), Mark as read | none |
///
/// Every call waits for the plugin ([ready]); the user's answers come
/// through [answers].
final class NotificationSink$VM implements NotificationSink {
  /// Draws through [plugin] on [platform], worded by [strings] under
  /// [policy], its Android channels made by [channels].
  NotificationSink$VM({
    required this.strings,
    required this.policy,
    required this.platform,
    required this.ready,
    required this.answers,
    required this.channels,
    this.toneUri,
    required FlutterLocalNotificationsPlugin plugin,
  }) : _plugin = plugin;

  /// The words.
  final NoticeStrings strings;

  /// The platform's rules (the title form).
  final NotificationPolicy policy;

  /// The platform drawn on.
  final TargetPlatform platform;

  /// Completes once the plugin is up; asked before every call.
  final Future<void> Function() ready;

  /// The user's answers.
  final NoticeAnswers answers;

  /// Android's channels.
  final NoticeChannels channels;

  /// Where a channel finds a chosen tone; null where there are none.
  final NoticeToneUri? toneUri;

  final FlutterLocalNotificationsPlugin _plugin;
  final NoticeAvatars _avatars = NoticeAvatars();
  final Map<CachedChatId, ChatNotices> _$shown = {};
  NoticeSummary? _$summary;

  /// Android's status bar icon, a drawable of the app's.
  static const String smallIcon = 'ic_stat_message';

  static const String _group = 'messages';
  static const int _summaryId = 0x7ffffff0;

  bool get _android => platform == TargetPlatform.android;
  bool get _apple =>
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

  @override
  Future<void> post(ChatNotices chat, {required NoticeAlert alert}) async {
    await ready();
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
    await ready();
    _$shown.remove(chat);
    await _plugin.cancel(id: idOf(chat));
  }

  @override
  Future<void> removeAll() async {
    await ready();
    _$shown.clear();
    _$summary = null;
    await _plugin.cancelAll();
  }

  @override
  Future<void> summarize(NoticeSummary? summary) async {
    await ready();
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
  void Function() listen(void Function(NoticeResponse response) onResponse) =>
      answers.listen(onResponse);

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
    final tone = await switch (alert) {
      NoticeAlert$InApp(sound: NoticeSound$Tone(:final id)) ||
      NoticeAlert$System(
        sound: NoticeSound$Tone(:final id),
      ) => toneUri?.call(id),
      _ => null,
    };
    final channel = switch (alert) {
      NoticeAlert$InApp(:final sound, :final vibrate, :final preview) =>
        NoticeChannel.inApp(
          chat.kind,
          strings,
          sound: !sound.isSilent,
          vibrate: vibrate,
          preview: preview,
          tone: tone,
        ),
      NoticeAlert$System(:final sound) => NoticeChannel.system(
        chat.kind,
        strings,
        sound: !sound.isSilent,
        tone: tone,
      ),
      _ => NoticeChannel.system(chat.kind, strings),
    };
    await channels.make(channel);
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
      icon: smallIcon,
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
            NoticeAnswers.replyAction,
            strings.reply,
            inputs: [AndroidNotificationActionInput(label: strings.reply)],
            semanticAction: SemanticAction.reply,
          ),
        AndroidNotificationAction(
          NoticeAnswers.readAction,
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
          NoticeChannel.other(strings).id,
          strings.other,
          icon: smallIcon,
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
      presentSound: alert.isAudible,
      interruptionLevel: quiet
          ? InterruptionLevel.passive
          : InterruptionLevel.active,
      dismissIsolate: NotificationDismissedIsolate.main,
    );
  }

  LinuxNotificationDetails? _linuxDetails(NoticeAlert alert) =>
      platform == TargetPlatform.linux
      ? LinuxNotificationDetails(
          category: LinuxNotificationCategory.imReceived,
          suppressSound: !alert.isAudible,
          actions: [
            LinuxNotificationAction(
              key: NoticeAnswers.readAction,
              label: strings.markAsRead,
            ),
          ],
        )
      : null;

  WindowsNotificationDetails? _windowsDetails(
    ChatNotices chat,
    NoticeAlert alert,
  ) {
    if (platform != TargetPlatform.windows) return null;
    final newest = chat.newest.messageId;
    String action(String id) =>
        NoticePayload(chat.chat, newest, action: id).encode();
    return WindowsNotificationDetails(
      inputs: [
        if (chat.kind != ChatKind.channel)
          WindowsTextInput(
            id: NoticeAnswers.replyAction,
            placeHolderContent: strings.reply,
          ),
      ],
      actions: [
        if (chat.kind != ChatKind.channel)
          WindowsAction(
            content: strings.reply,
            arguments: action(NoticeAnswers.replyAction),
            inputId: NoticeAnswers.replyAction,
          ),
        WindowsAction(
          content: strings.markAsRead,
          arguments: action(NoticeAnswers.readAction),
        ),
      ],
      audio: alert.isAudible ? null : WindowsNotificationAudio.silent(),
    );
  }
}
