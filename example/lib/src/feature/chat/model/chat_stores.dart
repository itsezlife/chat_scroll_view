import 'package:chat_scroll_view_example/src/feature/chat/data/chat_center_band_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store_stored.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_documents.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:flutter/foundation.dart' show immutable;

/// What the device keeps of the chats beside their messages.
@immutable
final class ChatStores {
  /// The loaded stores.
  const ChatStores({
    required this.centerBands,
    required this.drafts,
    required this.messages,
    required this.sentDocuments,
  });

  /// The saved reading position of each chat.
  final ChatCenterBandStore centerBands;

  /// The unsent text of each chat's composer.
  final DraftStore$Stored drafts;

  /// How the user wants messages to look.
  final MessageSettingsGroup messages;

  /// The files the user sent as documents this session.
  final SentDocuments sentDocuments;
}
