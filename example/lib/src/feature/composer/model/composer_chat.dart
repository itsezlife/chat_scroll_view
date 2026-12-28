import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_composer/chat_composer.dart'
    show ComposerPanelActionResolver;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDataSource, ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:listen/listen.dart' as listen;

/// The chat a composer writes to, as the composer needs it. What takes a read
/// may come after the composer: its messages, its selection and its draft.
@immutable
final class ComposerChat {
  /// The chat [id].
  const ComposerChat({
    required this.id,
    this.messages,
    this.drafts,
    this.selection,
    this.capabilities,
    this.feedback = CapabilityFeedback.none,
    this.panelFeedback,
    this.accessAction,
  });

  /// The chat's id: its draft's, and the one its diagnostics name.
  final ChatId id;

  /// The chat's messages: an edit ends, its text with it, when its message
  /// is deleted here. Null follows none.
  final ChatDataSource? messages;

  /// Where the unsent text is kept; null keeps none.
  final ComposerDrafts? drafts;

  /// The chat's selection: back clears it before it closes the panel.
  final ChatSelectionController? selection;

  /// The chat's rights, read live by the composer and by the sticker and GIF
  /// pages; null allows everything.
  final listen.ValueListenable<ChatCapabilities>? capabilities;

  /// Where the composer's denials go.
  final CapabilityFeedback feedback;

  /// Where a try on a denied sticker or GIF page goes; [feedback] when null.
  final CapabilityFeedback? panelFeedback;

  /// The action on the composer's default write-access panels.
  final ComposerPanelActionResolver? accessAction;
}

/// A chat's unsent text: the [store] that keeps it and what it holds now.
@immutable
final class ComposerDrafts {
  /// Drafts in [store], where [saved] is the chat's (null for none).
  const ComposerDrafts({required this.store, required this.saved});

  /// The store every change is written to.
  final DraftStore store;

  /// The draft read before the composer was made, put back into it.
  final ComposerDraft? saved;
}
