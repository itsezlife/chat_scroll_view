// ignore_for_file: prefer_expression_function_bodies

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/side_controls/chat_side_control_fab.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/side_controls/chat_side_controls_stack.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Drop-in side-controls overlay: search up/down, unread reactions and
/// page-down in one stack.
///
/// While [searching] is true, search chevrons animate in and page-down
/// animates out (search mode). Slots share one layout so they
/// move together.
class ChatSideControlsBar extends StatelessWidget {
  /// Creates the demo side-controls bar.
  const ChatSideControlsBar({
    required this.pageDown,
    required this.pageDownVisible,
    required this.searching,
    this.pageDownHasBadge = false,
    this.reactions,
    this.reactionsVisible = false,
    this.bottomInset,
    this.onSearchUp,
    this.onSearchDown,
    this.searchHitCount = 0,
    this.searchUpEnabled = true,
    this.searchDownEnabled = true,
    super.key,
  });

  /// Page-down control built with [ChatScrollToBottomButton.embedded].
  final Widget pageDown;

  /// Whether the page-down control is to be on screen.
  final bool pageDownVisible;

  /// Whether the page-down shows a count, which stands in the gap over it.
  final bool pageDownHasBadge;

  /// The unread reactions control; null keeps its slot empty.
  final Widget? reactions;

  /// Whether there are unread reactions to go to.
  final bool reactionsVisible;

  /// When true, show search up/down and hide page-down chrome.
  final bool searching;

  /// Composer / keyboard inset.
  final ValueListenable<double>? bottomInset;

  /// Jump to an older search hit (search-up / flipped chevron).
  final VoidCallback? onSearchUp;

  /// Jump to a newer search hit (search-down).
  final VoidCallback? onSearchDown;

  /// Optional badge on search-up (hit count).
  final int searchHitCount;

  /// Whether search-up should respond to taps.
  final bool searchUpEnabled;

  /// Whether search-down should respond to taps.
  final bool searchDownEnabled;

  @override
  Widget build(BuildContext context) {
    // Bottom → top: page-down, reactions, search-down, search-up.
    return ChatSideControlsStack(
      bottomInset: bottomInset,
      slots: [
        ChatSideControlSlot(
          visible: pageDownVisible && !searching,
          gap: pageDownHasBadge ? ChatSideControlFab.stackGapWithBadge : null,
          child: pageDown,
        ),
        ChatSideControlSlot(
          visible: reactionsVisible,
          gap: ChatSideControlFab.stackGapWithBadge,
          child: reactions ?? const SizedBox.shrink(),
        ),
        ChatSideControlSlot(
          visible: searching,
          child: ChatSideControlFab(
            key: const ValueKey<String>('search_down'),
            onTap: searchDownEnabled ? (onSearchDown ?? () {}) : () {},
            semanticLabel: context.l10n.actionSearchDown,
          ),
        ),
        ChatSideControlSlot(
          visible: searching,
          child: ChatSideControlFab(
            key: const ValueKey<String>('search_up'),
            count: searchHitCount,
            onTap: searchUpEnabled ? (onSearchUp ?? () {}) : () {},
            semanticLabel: context.l10n.actionSearchUp,
            flipIconY: true,
          ),
        ),
      ],
    );
  }
}
