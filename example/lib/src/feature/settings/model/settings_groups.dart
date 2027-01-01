import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_settings.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:content_model/content_model.dart' show RichClipboard;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// What the settings page shows, one group per feature that owns it. A
/// group left out leaves its section out.
@immutable
final class SettingsGroups {
  /// The groups.
  const SettingsGroups({
    required this.messages,
    required this.clipboard,
    this.chatList,
    this.lastSeen,
    this.notifications,
    this.audio,
    this.once,
    this.speech,
    this.language,
    this.pictures,
    this.data = const DataSettingsGroup(),
  });

  /// How messages look.
  final MessageSettingsGroup messages;

  /// The chat list, its folders and the contacts.
  final ChatListSettingsGroup? chatList;

  /// Who sees the user's last seen time and online status.
  final StoredSetting<LastSeenPrivacy>? lastSeen;

  /// The notifications.
  final NotificationSettingsGroup? notifications;

  /// The app's short sounds and haptics.
  final AppAudio? audio;

  /// What is opened once.
  final OnceSettings? once;

  /// Speech turned into text.
  final AppSpeech? speech;

  /// The app's language.
  final StoredSetting<AppLanguage>? language;

  /// The profile picture and the chats' background.
  final PicturesSettingsGroup? pictures;

  /// The app's data and diagnostics.
  final DataSettingsGroup data;

  /// The clipboard of the notes field.
  final RichClipboard clipboard;
}

/// The pictures the user makes for the app.
@immutable
final class PicturesSettingsGroup {
  /// The pictures of the user called [name].
  const PicturesSettingsGroup({required this.pictures, required this.name});

  /// What is kept, and how it is made.
  final AppPictures pictures;

  /// The user's name, whose initials stand without a picture.
  final String name;
}

/// The settings of how messages look, and of a press on one.
@immutable
final class MessageSettingsGroup {
  /// The settings.
  const MessageSettingsGroup({
    required this.largeEmoji,
    required this.largeEmojiDesktopLimit,
    required this.corners,
    required this.quickReaction,
    required this.availableReactions,
  });

  /// Whether an emoji-only message is enlarged.
  final StoredSetting<bool> largeEmoji;

  /// How many regular emoji a message may hold and still be enlarged on
  /// desktop.
  final StoredSetting<int> largeEmojiDesktopLimit;

  /// How round the bubbles' corners are.
  final StoredSetting<int> corners;

  /// The quick reaction, and what a double press on a message does.
  final QuickReactionSetting quickReaction;

  /// The reactions the quick one is chosen from.
  final ValueListenable<AvailableReactions> availableReactions;
}

/// The settings of the chat list, and the pages it links to.
@immutable
final class ChatListSettingsGroup {
  /// The settings.
  const ChatListSettingsGroup({
    required this.swipeAction,
    this.folders = false,
    this.foldersPage,
    this.contactsPage,
  });

  /// The list's swipe action.
  final StoredSetting<ChatSwipeAction?> swipeAction;

  /// Whether the account has folders: "Change folder" is offered, and is
  /// the default.
  final bool folders;

  /// Makes the folders' page; no row when null.
  final Route<void> Function()? foldersPage;

  /// Makes the contacts' page; no row when null.
  final Route<void> Function()? contactsPage;
}

/// The settings of the notifications.
@immutable
final class NotificationSettingsGroup {
  /// The settings kept in [store].
  const NotificationSettingsGroup({
    required this.store,
    this.access,
    this.sounds,
  });

  /// The settings.
  final NotificationSettingsStore store;

  /// The notification permission, for its row; none when null.
  final NotificationAccessPort? access;

  /// Opens the choice of a kind of chats' sound; no such row when null.
  final NoticeSoundPickers? sounds;
}

/// The app's data and diagnostics.
@immutable
final class DataSettingsGroup {
  /// The rows of what is given.
  const DataSettingsGroup({this.journal, this.clearMessageCache});

  /// The diagnostics journal the logs row opens; no row when null.
  final DiagnosticsJournal? journal;

  /// Drops the device's copy of the chats' messages; no row when null.
  final Future<void> Function()? clearMessageCache;

  /// Whether there is nothing to show.
  bool get isEmpty => journal == null && clearMessageCache == null;
}
