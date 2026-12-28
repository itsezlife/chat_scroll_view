import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_copy.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/controller/scrolling_surfaces.dart';
import 'package:content_model/content_model.dart' show RichClipboard;
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter_md/flutter_md.dart'
    show MarkdownPainterCache, MarkdownSpoilerController;
import 'package:mpx_core/mpx_core.dart' show PlaybackClock;

/// The open chat's viewport: its scroll, its selection and the bodies it laid
/// out.
final class ChatSession$Viewport {
  /// The viewport of [chatId]. [onInteraction] hears what the user does in
  /// it; what [isOwn] says is the user's stays in place as messages are
  /// selected; a copy goes to [clipboard]; [scrolling] is told when it moves (the
  /// texture pool creates nothing while the list does), and the dust of a
  /// spoiler moves on [clock], the asset cache's frames and pause layers.
  ChatSession$Viewport(
    TeardownStack teardowns, {
    required ChatId chatId,
    required RichClipboard clipboard,
    required ScrollingSurfaces scrolling,
    required PlaybackClock clock,
    required bool Function(int messageId) isOwn,
    required void Function(ChatSelectionInteraction interaction) onInteraction,
  }) : _isOwn = isOwn {
    spoilers = teardowns.own(
      MarkdownSpoilerController(),
      (spoilers) => spoilers.dispose(),
    );
    selection = teardowns.own(
      ChatSelectionController(
          onInteraction: onInteraction,
          chatId: chatId,
          // Selections and code taps keep their formatting on the clipboard.
          copyWriter: (copy) => clipboard.write(ChatCopy.of(copy)),
          // A tap on an embed means something here (a pack).
          handlesEmbedHits: true,
          spoilers: spoilers,
          spoilerClock: clock,
        )
        ..selectionCap = selectionCap
        ..selectionAllowed = _allowed,
      (selection) => selection.dispose(),
    );
    teardowns.add(bodyPainters.clear);
    scroll = teardowns.own(
      ChatScrollController(),
      (scroll) => scroll.dispose(),
    );
    teardowns.add(scrolling.followChat(scroll));
  }

  /// The most messages selected at once.
  static const int selectionCap = 100;

  /// Which messages have their spoilers revealed. The chat owns it (the
  /// selection is only given it) to turn the dust's motion off with the
  /// chrome's motion speed.
  late final MarkdownSpoilerController spoilers;

  /// The selected messages and text.
  late final ChatSelectionController selection;

  /// Laid-out message bodies that scrolled away, for when they scroll back: a
  /// little more than a screen of rows each way.
  final MarkdownPainterCache bodyPainters = MarkdownPainterCache(capacity: 96);

  /// The list's scroll.
  late final ChatScrollController scroll;

  /// Whether no message may be selected: a preview's span gesture finds no
  /// row.
  void setSelectable({required bool selectable}) {
    _isSelectable = selectable;
    selection.reapplySelectionAllowed();
    if (!selectable) selection.clear();
  }

  /// Leaves the messages that [isLine] says are a line of the chat out of the
  /// selection, one that became it while selected too; asked again on each of
  /// [changes] and as [source]'s messages change, until [teardowns].
  void leaveOut(
    TeardownStack teardowns, {
    required bool Function(int messageId) isLine,
    required Listenable changes,
    required ChatDataSource source,
  }) {
    void onData() {
      if (selection.selectedIds.any(isLine)) {
        selection.reapplySelectionAllowed();
      }
    }

    _isLine = isLine;
    changes.addListener(selection.reapplySelectionAllowed);
    source.addDataListener(onData);
    teardowns.add(() {
      changes.removeListener(selection.reapplySelectionAllowed);
      source.removeDataListener(onData);
    });
  }

  final bool Function(int messageId) _isOwn;
  bool _isSelectable = true;
  bool Function(int messageId)? _isLine;

  ChatSelectionAllowed _allowed(int messageId) =>
      _isSelectable && !(_isLine?.call(messageId) ?? false)
      ? _isOwn(messageId)
            ? ChatSelectionAllowed.full.add(ChatSelectionAllowed.stays)
            : ChatSelectionAllowed.full
      : ChatSelectionAllowed.none;
}
