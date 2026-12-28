import 'package:chat_scroll_view_example/src/feature/notifications/controller/app_notification_sink.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/chat_open_requests.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/visible_chat.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/platform_notifications.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatCues, ChatNoticeCueSink, InAppNoticeController;
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;

/// The account's message notifications ([notifications]) wired to the
/// app: the sync's commits, the lifecycle as in front or not, the chat
/// being read ([visibleChat]), the settings ([settings]), the platform's
/// notifications and the in-app banner ([banner]), and the user's answers.
///
/// | Answer | What the app does |
/// | --- | --- |
/// | a tap on a notification or the banner | [opens] opens the chat as a row does |
/// | Reply | [reply] sends the words to the chat (not to a channel); the chat is read up to the message |
/// | Mark as read | [read] reads the chat up to the message |
///
/// ## Lifecycle
///
/// | App | Notifications |
/// | --- | --- |
/// | resumed | in front |
/// | inactive, hidden, paused, detached | not in front |
///
/// A phone's inactive is a passing shade; it still counts as leaving here,
/// as a notice that arrives under the shade must post.
final class AccountNotifications {
  /// The notifications of the account [engine] follows, drawn by
  /// [platform] under [policy].
  ///
  /// [chats] answers the chat list (titles, kinds, mutes, unread counts);
  /// [reply] and [read] are the chat's own send and read paths. What a notice
  /// inside the app sounds and feels like is [cues]', and with [playsPosted]
  /// so does one the system draws. [activity] is what the app's sound is busy
  /// with, and [quietModes] what the device asks for.
  AccountNotifications({
    required this.platform,
    required this.policy,
    required this.settings,
    required SyncEngine engine,
    required Iterable<ChatSummary> Function() chats,
    required this.reply,
    required this.read,
    required ChatCues cues,
    bool playsPosted = false,
    NoticeActivity Function()? activity,
    QuietModes? quietModes,
    this.opens,
  }) : _chats = chats {
    banner = InAppNoticeController(
      duration: policy.bannerDuration,
      onOpen: (notice) => opens?.request(notice.chat),
    );
    sink = ChatNoticeCueSink(
      AppNotificationSink(
        platform: platform.sink,
        banner: banner,
        plays: playsPosted ? cues : null,
      ),
      cues: cues,
    );
    notifications = MessageNotifications(
      sink: sink,
      policy: policy,
      settings: settings.value,
      visibleChat: visibleChat.value,
      readsOnArrival: visibleChat.readsOnArrival,
      activity: activity,
      quietModes: quietModes,
      chats: _chats,
      senderOf: _senderOf,
      onResponse: _onResponse,
    );
    _$stops
      ..add(notifications.follow(engine))
      ..add(settings.follow(engine));
    visibleChat.value.addListener(_onVisible);
  }

  /// The platform's notifications.
  final PlatformNotifications platform;

  /// The platform's rules.
  final NotificationPolicy policy;

  /// What the user chose.
  final NotificationSettingsStore settings;

  /// The chat being read now, which the chat screen reports.
  final VisibleChat visibleChat = VisibleChat();

  /// Where a tapped notice's chat opens.
  final ChatOpenRequests? opens;

  /// Sends [text] to [chat] as a reply from a notification.
  final void Function(CachedChatId chat, String text) reply;

  /// Reads [chat] up to the message [upTo].
  final void Function(CachedChatId chat, int upTo) read;

  /// The in-app banner's behaviour (iOS in front).
  late final InAppNoticeController banner;

  /// The platform's notifications with the app's own alerts and cues.
  late final NotificationSink sink;

  /// The model.
  late final MessageNotifications notifications;

  final Iterable<ChatSummary> Function() _chats;
  final List<void Function()> _$stops = [];
  AppLifecycleListener? _$lifecycle;
  bool _$disposed = false;

  /// Follows the app's lifecycle from now on (in front now when the app
  /// is, or before its first frame).
  void start() {
    if (_$disposed || _$lifecycle != null) return;
    _$lifecycle = AppLifecycleListener(onStateChange: _onState);
    notifications.foregroundChanged(
      foreground: switch (WidgetsBinding.instance.lifecycleState) {
        null || AppLifecycleState.resumed => true,
        _ => false,
      },
    );
  }

  void _onState(AppLifecycleState state) => notifications.foregroundChanged(
    foreground: state == AppLifecycleState.resumed,
  );

  void _onVisible() => banner.chatVisible(visibleChat.value.value);

  // A private chat's notice is named by the chat: the peer is its title.
  NoticeSender _senderOf(CachedChatId chat, CachedMessage message) {
    for (final summary in _chats()) {
      if (summary.chat != chat) continue;
      return NoticeSender(
        name: switch (summary.kind) {
          ChatKind.direct => summary.title,
          ChatKind.group || ChatKind.channel => message.sender,
        },
        id: summary.peer,
      );
    }
    return NoticeSender(name: message.sender);
  }

  void _onResponse(NoticeResponse response) {
    switch (response) {
      case NoticeResponse$Opened(:final chat):
        opens?.request(chat);
      case NoticeResponse$Replied(:final chat, :final text, :final toMessage):
        reply(chat, text);
        read(chat, toMessage);
      case NoticeResponse$MarkedRead(:final chat, :final maxId):
        read(chat, maxId);
      case NoticeResponse$Swiped():
        break;
    }
  }

  /// Stops every input and frees the banner; the notifications drawn stay.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$lifecycle?.dispose();
    visibleChat.value.removeListener(_onVisible);
    for (final stop in _$stops) {
      stop();
    }
    notifications.dispose();
    banner.dispose();
    platform.dispose();
    visibleChat.dispose();
  }
}
