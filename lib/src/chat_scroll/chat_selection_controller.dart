import 'dart:async' show unawaited;
import 'dart:collection';
import 'dart:ui' show Offset, Path, Rect;

import 'package:chat_scroll_view/src/chat_scroll/chat_inline_hit.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_non_text_body.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_allowed.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_diagnostics.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_interaction.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_selection_policy.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_spoiler_dust.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_text_body.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_text_copy.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_text_selection.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_span_feedback.dart';
import 'package:content_model/content_model.dart'
    show ChatCorrelation, ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/foundation.dart'
    show
        ChangeNotifier,
        ErrorDescription,
        FlutterError,
        FlutterErrorDetails,
        Listenable,
        ValueChanged,
        ValueListenable,
        ValueNotifier,
        VoidCallback,
        setEquals;
import 'package:flutter/rendering.dart' show RenderBox, ShapeBorder;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_md/flutter_md.dart';
import 'package:meta/meta.dart' show immutable, internal;
import 'package:mpx_core/mpx_core.dart';

export 'package:chat_scroll_view/src/chat_scroll/chat_inline_hit.dart';
export 'package:chat_scroll_view/src/chat_scroll/chat_non_text_body.dart';
export 'package:chat_scroll_view/src/chat_scroll/chat_selection_allowed.dart';
export 'package:chat_scroll_view/src/chat_scroll/chat_selection_interaction.dart';
export 'package:chat_scroll_view/src/chat_scroll/chat_selection_policy.dart';
export 'package:chat_scroll_view/src/chat_scroll/chat_text_copy.dart';
export 'package:chat_scroll_view/src/chat_widgets/chat_span_feedback.dart';

/// Whether the message with [messageId] may be copied: the host's answer to
/// [ChatSelectionController.canCopy].
typedef ChatCanCopy = bool Function(int messageId);

/// Signature for observing active span feedback animation state.
typedef ChatSpanFeedbackCallback = void Function(ChatSpanFeedback? feedback);

/// Signature for handling a span feedback **begin** (pointer down) request.
typedef ChatSpanFeedbackTriggerCallback =
    void Function(int messageId, Path contourPath, Offset touchOrigin);

/// Signature for span feedback **release** (pointer up / cancel fade).
typedef ChatSpanFeedbackReleaseCallback = void Function();

/// Signature for span feedback **abort** (immediate clear on selection yield).
typedef ChatSpanFeedbackAbortCallback = void Function();

/// Action performed during a continuous pointer drag-selection gesture on
/// desktop/web platforms.
enum ChatDragSelectAction {
  /// No drag-selection is currently active.
  none,

  /// Drag is selecting candidate messages (adding to selection).
  selecting,

  /// Drag is deselecting candidate messages (removing from selection).
  deselecting,
}

/// Public selection facade for the chat viewport: **message selection**
/// membership plus **text selection** subject, range, **selection policy**,
/// and host **selection interactions**.
///
/// Long press enters message-selection mode and selects the message.
/// Taps toggle messages. Selection mode exits when the set empties.
/// [selectionCap] optionally limits how large the selected set can grow.
/// [selectionAllowed] optionally controls per-id membership and chrome
/// (see [ChatSelectionAllowed]).
///
/// **Text selection** is owned here (ADR 013), peer to membership, under
/// [selectionPolicy]. New call sites MUST NOT compose a second host
/// controller for subject, range, policy, or Copy. Continuous in-bubble text
/// gestures (mobile long-press → drag-extend; desktop mouse drag / multi-click)
/// are owned by the per-body markdown selection scope after the viewport
/// yields (ADR 015); this facade **adopts** the **text selection subject**
/// from the first non-collapsed markdown range. Programmatic
/// [enterTextSelection] / [armTextSelection] remain for hosts and tests.
/// The markdown library’s list selection scope is not the chat gesture authority.
///
/// Lives outside the render tree — survives render eviction and can be
/// queried by external UI (toolbar, copy button). Implements [Listenable]
/// so the widget-based viewport can drive `ListenableBuilder` directly.
/// [Listenable] fires on membership **or** text-selection subject/range
/// changes. Copy, link, and code outcomes use [onInteraction] /
/// [addInteractionListener] ([ChatSelectionInteraction]); feedback UI stays
/// app-side.
///
/// ### Selection interactions vs message-menu requests
///
/// [ChatSelectionInteraction] covers facade-owned Copy and inline body hits
/// (links, code). Message-menu entry
/// (`ChatScrollView.onIdleMessageTap` / `onSecondaryMessageTap` →
/// `ChatMessageMenuRequest`) stays on the viewport — slot geometry and menu
/// context, not this channel. Span-feedback listeners are engine → chrome
/// paint, not host actions.
///
/// ### Swapping conversations
///
/// Selection is a bare `Set<int>` of message ids — it has no notion of
/// *which* conversation those ids belong to. When the consumer swaps the
/// `ChatDataSource` (e.g. opening a different chat thread on the same
/// viewport) the previously-selected ids stay in the set and will now
/// silently match unrelated messages in the new conversation. Call [clear]
/// from your own dataSource-swap logic, or scope a separate
/// [ChatSelectionController] per conversation, to avoid this footgun.
///
/// ### Changing [selectionAllowed]
///
/// Assigning [selectionAllowed] (or calling
/// [reapplySelectionAllowed]) drops any selected id that is no longer
/// selectable and notifies [addSelectionAllowedListener] so the
/// viewport can rebuild selection chrome. Mutating state closed over by the
/// predicate without reassigning or calling [reapplySelectionAllowed]
/// does not notify — chrome wrap may stay stale until the next natural
/// layout that re-evaluates selection-allowed.
///
/// ### Inline hits (links, mentions, hashtags, embeds and code)
///
/// Inline body hits (hyperlinks, mentions, hashtags, inline embeds and fenced
/// code / monospace snippets) participate in engine gesture arbitration.
/// Tapping one is a first-class interaction: it is not swallowed as an idle-tap
/// selection dismiss or idle message tap. An embed is the exception until the
/// host opts in with [handlesEmbedHits]. Anything inside a hidden spoiler is no
/// hit: the tap reveals the message ([spoilers]).
///
/// Under [$Mobile], **message selection** or a live **character-range text
/// selection** suppresses *all* inline activations (links, mentions, embeds,
/// inline code, fenced COPY chrome) so row toggles / range ownership win. Idle (no message
/// membership and no live range) keeps link and code/COPY first-class. Mere
/// desktop arm-for-entry does not suppress. Under [$Desktop], message
/// membership does not suppress inline activation.
///
/// Code taps **and idle long-presses** with [copyCodeOnClick] write the
/// clipboard and, once written, emit a single [ChatCopied] (`origin: codeTap`) — not a
/// separate [ChatCodeActivated]. When [copyCodeOnClick] is `false`, only
/// [ChatCodeActivated] fires and the host owns clipboard / toast. Prefer
/// handling [ChatCopied] alone for “Copied” chrome. Under suppression
/// (mobile message selection / live text range), long-press yields to
/// message or text selection instead.
///
/// ### Copy refusal
///
/// [canCopy] is the host's answer to whether a message may be copied; null
/// (the default) allows every message. It knows no reason: the host decides
/// from its own rules (a protected chat or message, say). When it answers
/// false for a message, every copy path of the facade refuses for that
/// message:
///
/// - [copyTextSelection] (the toolbar's Copy, the copy key, a host menu)
///   when the message is the **text selection subject**; the toolbar drops
///   its Copy button;
/// - a tap or hold on inline code ([handleInlineHit]), whether or not
///   [copyCodeOnClick] is on;
/// - the fenced code block's copy chrome, which is not drawn and is no hit;
/// - a message-selection copy the host asks about through [refusesCopy].
///
/// A refusal writes nothing, leaves the selection as it was and is reported
/// once as [ChatCopyRefused] through [onInteraction] and the interaction
/// listeners, where the host tells the user why. The answer is read at each
/// copy, so a change applies to the next one; call [reapplyCanCopy] (or
/// assign a new [canCopy]) when it changes so the bodies redraw their copy
/// chrome and listeners rebuild their copy entries.
///
/// ### Policy
///
/// [selectionPolicy] is fixed at construction. Hosts MUST NOT expect to
/// swap the matrix on a live facade — construct a new controller.
class ChatSelectionController implements Listenable {
  /// Creates a selection facade.
  ///
  /// [policy] defaults to [ChatSelectionPolicy.forPlatform].
  ///
  /// [spoilers] is the reveal state of the bodies; a host passes its own to
  /// start with motion off (`MarkdownSpoilerController(animate: false)`) and
  /// owns it then (it is not disposed here). [spoilerClock] is the asset
  /// cache's playback clock (`ContentAssetScope.clock`): while a hidden spoiler
  /// is on screen the dust moves on its frames and pause layers, and without
  /// one it stands still.
  ///
  /// [canCopy] answers whether a message may be copied (see *Copy refusal*);
  /// [chatId] is only the id this facade's diagnostics events carry.
  ChatSelectionController({
    ChatSelectionPolicy? policy,
    this.onInteraction,
    ChatCanCopy? canCopy,
    this.chatId,
    this.copyCodeOnClick = true,
    this.copyWriter,
    this.handlesEmbedHits = false,
    MarkdownSpoilerController? spoilers,
    PlaybackClock? spoilerClock,
    ChatMonotonicClock? monotonicClock,
  }) : monotonicClock = monotonicClock ?? _stopwatchClock(),
       selectionPolicy = policy ?? ChatSelectionPolicy.forPlatform(),
       _text = ChatTextSelection(
         policy: policy ?? ChatSelectionPolicy.forPlatform(),
         spoilers: spoilers,
       ) {
    _canCopy = canCopy;
    _text
      ..copyAllowed = isCopyAllowed
      ..markdownSelection.addListener(_onTextRangeChanged);
    if (spoilerClock != null) {
      _spoilerDust = ChatSpoilerDust(
        spoilers: _text.spoilers,
        clock: spoilerClock,
      );
    }
  }

  /// Active **selection policy** (entry, nesting, Copy).
  final ChatSelectionPolicy selectionPolicy;

  /// The chat this facade selects in, carried by its diagnostics events as
  /// their chat id; null leaves it out. Nothing else reads it.
  final String? chatId;

  /// The monotonic clock that stamps a sticker gesture
  /// (`ChatStickerActivated.tapTime`). Injected so a host's batching and a
  /// test see the same time; by default time since this facade was created.
  /// Only differences between two readings mean anything.
  final ChatMonotonicClock monotonicClock;

  static ChatMonotonicClock _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// Optional host hook for [ChatSelectionInteraction] outcomes.
  ///
  /// Prefer [addInteractionListener] when multiple observers need the same
  /// events. Switch on the sealed variants — handle [ChatCopied] for feedback
  /// UI; do not toast again on [ChatCodeActivated].
  final ValueChanged<ChatSelectionInteraction>? onInteraction;

  /// Whether tapping a code block or monospace snippet automatically writes
  /// the code text to the system clipboard and notifies via [ChatCopied].
  ///
  /// Defaults to `true`. When `false`, [ChatCodeActivated] is emitted instead
  /// — the host owns copy (and any toast).
  final bool copyCodeOnClick;

  /// Where a copy goes when the host writes the clipboard itself: the text
  /// selection's Copy and a code tap ([copyCodeOnClick]) hand it a
  /// [ChatTextCopy] instead of writing plain text to the platform clipboard.
  ///
  /// A host that keeps formatting on the clipboard builds the rich form from
  /// [ChatTextCopy.content]. Feedback is unchanged: [ChatCopied] follows a
  /// copy once it is written. A write that fails is reported to
  /// [FlutterError.reportError] and is no copy: nothing is notified and the
  /// selection stays. Null writes plain text.
  final ChatTextCopyWriter? copyWriter;

  /// Whether the host acts on a tap on an inline embed.
  ///
  /// Off by default: an embed is then only part of the text, with the text
  /// cursor over it and no press highlight, and a tap on it is an ordinary tap
  /// on the message (a custom emoji in a bubble does nothing on its own). Turn
  /// it on when [ChatEmbedActivated] means something to the host (a sticker
  /// preview, a pack sheet).
  final bool handlesEmbedHits;

  /// Which messages have their `||spoilers||` revealed (keyed by message id),
  /// the controller the bodies of this viewport are given.
  ///
  /// It lives with the facade, not in a widget, so a revealed message stays
  /// revealed when its row is virtualised away and mounted again, and an
  /// edit-morph twin shows the state of the live body. In memory only. A text
  /// selection over a hidden spoiler leaves it hidden (the selection is
  /// painted under the particles and its copy carries the spoiler style, as on
  /// Android and Desktop); a host that wants iOS's rule, reveal on selection,
  /// calls [MarkdownSpoilerController.reveal] from its own listener.
  ///
  /// The facade owns the controller's `tapReveals`: it is false exactly while
  /// [isSelectionMode] is, so a tap that toggles a row never also reveals the
  /// spoiler under it. Do not set it from the host; it would be overwritten at
  /// the next membership change. The hold limit is the host's:
  /// `spoilers.tapTimeout` is 500 ms (a longer press is a long press and
  /// reveals nothing), and a desktop host whose pointer is a mouse sets it to
  /// null, because a click has no limit. Touch needs no change. A host that wants
  /// a long press to start at 0.3 s sets it here.
  MarkdownSpoilerController get spoilers => _text.spoilers;

  ChatSpoilerDust? _spoilerDust;

  final ChatTextSelection _text;
  final _interactionListeners = <ValueChanged<ChatSelectionInteraction>>[];

  final _selectedIds = HashSet<int>();
  Set<int>? _dragSelectedIds;
  ChatDragSelectAction _dragSelectAction = ChatDragSelectAction.none;
  final _capHits = ValueNotifier<int>(0);

  final _viewportMoves = _ViewportMoves();

  /// Fires after the viewport repositioned its messages (a scroll frame).
  ///
  /// The text selection toolbar's anchors are absolute screen points, so the
  /// body that owns the chrome re-derives them on each move; the handles ride
  /// their surfaces' layers and need nothing.
  @internal
  Listenable get viewportMoves => _viewportMoves;

  /// The viewport moved its messages. Called by the render object per scroll
  /// frame that moved content; a no-op once disposed.
  @internal
  void notifyViewportMoved() {
    if (!_disposed) _viewportMoves.fire();
  }

  final _selectionAllowedListeners = <VoidCallback>[];

  /// The active drag-selection action (selecting, deselecting, or none).
  ChatDragSelectAction get dragSelectAction => _dragSelectAction;

  /// Whether an uncommitted drag-selection preview is currently active.
  bool get hasDragSelection =>
      _dragSelectedIds != null &&
      _dragSelectedIds!.isNotEmpty &&
      _dragSelectAction != ChatDragSelectAction.none;

  /// Uncommitted drag-selected message IDs (unmodifiable view), or null when
  /// no drag selection is live.
  Set<int>? get dragSelectedIds => _dragSelectedIds == null
      ? null
      : UnmodifiableSetView<int>(_dragSelectedIds!);

  /// Whether selection mode is active (either through committed message
  /// selection or live drag-selection preview).
  bool get isSelectionMode => _selectedIds.isNotEmpty || hasDragSelection;

  /// The number of selected messages (including live drag-selection preview).
  int get count => effectiveSelectedIds.length;

  /// The set of selected message IDs (unmodifiable view of committed selection).
  Set<int> get selectedIds => UnmodifiableSetView<int>(_selectedIds);

  /// Effective selected message IDs including live drag preview.
  Set<int> get effectiveSelectedIds {
    if (!hasDragSelection) {
      return _selectedIds;
    }
    if (_dragSelectAction == ChatDragSelectAction.deselecting) {
      return _selectedIds.difference(_dragSelectedIds!);
    }
    final combined = {..._selectedIds, ..._dragSelectedIds!};
    if (selectionCap != null && combined.length > selectionCap!) {
      return combined.take(selectionCap!).toSet();
    }
    return combined;
  }

  /// Whether [messageId] is in the committed or drag-preview selection.
  bool isSelected(int messageId) {
    if (hasDragSelection && _dragSelectedIds!.contains(messageId)) {
      if (_dragSelectAction == ChatDragSelectAction.deselecting) {
        return false;
      }
      return effectiveSelectedIds.contains(messageId);
    }
    return _selectedIds.contains(messageId);
  }

  /// Updates the uncommitted drag-selection preview with [ids].
  ///
  /// Used on desktop/web during continuous pointer drag selection to preview
  /// selecting or deselecting candidate messages before commit.
  void updateDragSelection(
    Set<int> ids, {
    ChatDragSelectAction action = ChatDragSelectAction.selecting,
  }) {
    if (_disposed) return;
    final filtered = ids.where(isSelectable).toSet();
    if (filtered.isEmpty) {
      clearDragSelection();
      return;
    }
    if (setEquals(_dragSelectedIds, filtered) && _dragSelectAction == action) {
      return;
    }
    _dragSelectedIds = filtered;
    _dragSelectAction = action;
    _notify();
  }

  /// Clears the uncommitted drag-selection preview.
  ///
  /// Restores visual focus to text selection (if active) or base message
  /// selection when the mouse pointer returns within drag slop.
  void clearDragSelection() {
    if (_disposed ||
        (_dragSelectedIds == null &&
            _dragSelectAction == ChatDragSelectAction.none)) {
      return;
    }
    _dragSelectedIds = null;
    _dragSelectAction = ChatDragSelectAction.none;
    _notify();
  }

  /// Commits the uncommitted drag-selection preview into permanent [selectedIds].
  ///
  /// Clears active text selection and exits text mode, locking into message
  /// selection mode.
  void applyDragSelection() {
    if (_disposed) return;
    final drag = _dragSelectedIds;
    final action = _dragSelectAction;
    _dragSelectedIds = null;
    _dragSelectAction = ChatDragSelectAction.none;
    if (drag == null || drag.isEmpty || action == ChatDragSelectAction.none) {
      return;
    }
    if (_text.isActive) {
      _hasEstablishedTextRange = false;
      _lastSameDocTextSelection = null;
      _text.disarm();
    }
    if (action == ChatDragSelectAction.selecting) {
      for (final id in drag) {
        if (selectionCap != null && _selectedIds.length >= selectionCap!) {
          notifyCapHit();
          break;
        }
        _selectedIds.add(id);
      }
    } else if (action == ChatDragSelectAction.deselecting) {
      _selectedIds.removeAll(drag);
    }
    _onMembershipChanged();
    _notify();
  }

  /// Enter selection mode and select [messageId].
  ///
  /// No-op when [messageId] is already selected, is not selectable, or when
  /// adding it would exceed [selectionCap].
  void startSelection(int messageId) {
    if (_disposed || !isSelectable(messageId)) return;
    if (_text.isActive) {
      clearTextSelection();
    }
    if (_selectedIds.contains(messageId)) return;
    if (isAtSelectionCap) {
      notifyCapHit();
      return;
    }
    _selectedIds.add(messageId);
    _onMembershipChanged();
    _notify();
  }

  /// Toggle [messageId] in/out of selection.
  /// Exits selection mode when the set becomes empty.
  ///
  /// Adding is a no-op when [messageId] is not selectable or the set is
  /// already at [selectionCap].
  void toggle(int messageId) {
    if (_disposed) return;
    if (_text.isActive) {
      clearTextSelection();
    }
    if (_selectedIds.remove(messageId)) {
      _onMembershipChanged();
      _notify();
      return;
    }
    if (!isSelectable(messageId)) return;
    if (isAtSelectionCap) {
      notifyCapHit();
      return;
    }
    _selectedIds.add(messageId);
    _onMembershipChanged();
    _notify();
  }

  /// Clear all selection. Exits selection mode.
  ///
  /// Visual chrome freezes selected-progress on each row and only animates
  /// mode closed — see [SelectableMessage]. Empties the set and clears
  /// markdown text selection if active.
  void clear() {
    if (_disposed) return;
    final hadDrag = _dragSelectedIds != null;
    _dragSelectedIds = null;
    final hadSelected = _selectedIds.isNotEmpty;
    _selectedIds.clear();
    final textChanged = _text.disarm();
    _hasEstablishedTextRange = false;
    _pendingWordSelect = false;
    _lastSameDocTextSelection = null;
    if (hadSelected || hadDrag || textChanged) {
      _notify();
    }
  }

  /// Cancels the active selection kind.
  ///
  /// Dismisses the most specific active selection mode:
  /// - When **text selection** is active ([isTextSelectionActive]), clears text
  ///   selection and leaves message selection untouched. Under mobile policy,
  ///   this preserves the selected messages set; under desktop/web policy,
  ///   message membership is already empty due to mode exclusivity.
  /// - When text selection is inactive and **message selection** is active
  ///   ([isSelectionMode]), clears message selection.
  ///
  /// Returns `true` if an active selection was cancelled, or `false` if
  /// neither text nor message selection was active (or after [dispose]).
  bool cancelSelection() {
    if (_disposed) return false;
    if (_text.isActive) {
      clearTextSelection();
      return true;
    }
    if (_selectedIds.isNotEmpty) {
      clear();
      return true;
    }
    return false;
  }

  /// Replaces the selected set with [ids]. No-op if equal. Empty [ids]
  /// exits selection mode. Ids that are not selectable are omitted.
  void replaceSelectedIds(Set<int> ids) {
    if (_disposed) return;
    final next = _selectionAllowed == null
        ? ids
        : ids.where(isSelectable).toSet();
    if (next.length == _selectedIds.length && _selectedIds.containsAll(next)) {
      return;
    }
    _selectedIds
      ..clear()
      ..addAll(next);
    _onMembershipChanged();
    _notify();
  }

  /// Carries selection across a provisional tail move: membership of each
  /// key of [moved] goes to its value, [removed] rows leave the selection,
  /// and a text selection on any of them is cleared (its range indexes the
  /// row's old body and cannot be carried). One notification.
  ///
  /// Returns how many selected rows moved and whether a text selection was
  /// cleared. Called by the viewport for its data source's
  /// `RebaseTailMutation`; hosts never call it. A no-op once disposed.
  @internal
  ({int selectionCarried, bool textCleared}) carryRows(
    Map<int, int> moved,
    Iterable<int> removed,
  ) {
    if (_disposed) return (selectionCarried: 0, textCleared: false);
    final gone = {...moved.keys, ...removed};
    Set<int> remap(Set<int> ids) => {
      for (final id in ids)
        if (moved[id] case final to?) to else if (!gone.contains(id)) id,
    };
    final carried = _selectedIds.where(moved.containsKey).length;
    final changed = _selectedIds.any(gone.contains);
    if (changed) {
      final next = remap(_selectedIds);
      _selectedIds
        ..clear()
        ..addAll(next);
    }
    final drag = _dragSelectedIds;
    final dragChanged = drag != null && drag.any(gone.contains);
    if (dragChanged) _dragSelectedIds = remap(drag);
    final textCleared = gone.contains(_text.subjectId) && _text.disarm();
    if (textCleared) {
      _hasEstablishedTextRange = false;
      _pendingWordSelect = false;
      _lastSameDocTextSelection = null;
    }
    if (changed || dragChanged || textCleared) _notify();
    return (selectionCarried: carried, textCleared: textCleared);
  }

  void _clearMessageIds() {
    if (_selectedIds.isEmpty) return;
    _selectedIds.clear();
    _notify();
  }

  void _resetTextSelection() {
    _text.disarm();
    _hasEstablishedTextRange = false;
    _pendingWordSelect = false;
    _lastSameDocTextSelection = null;
  }

  void _onMembershipChanged() {
    if (_disposed || !_text.isActive) return;
    final subject = _text.subjectId;
    if (selectionPolicy.nestsTextSubjectInMessageSelection) {
      if (subject == null || !isSelected(subject)) {
        _resetTextSelection();
      }
    } else if (_selectedIds.isNotEmpty) {
      _resetTextSelection();
    }
  }

  // --- Text selection ---

  /// Whether character-range **text selection** is active for
  /// [textSelectionSubject].
  bool get isTextSelectionActive => _text.isActive;

  /// Message ID of the active **text selection subject**, or null when
  /// inactive.
  int? get textSelectionSubject => _text.subjectId;

  /// Which text of [textSelectionSubject] the range is in, or null when
  /// inactive. The range never leaves it.
  ChatTextBody? get textSelectionBody => _text.subjectBody;

  /// Whether [body] of [messageId] is where the active **text selection**
  /// is.
  bool isTextSelectionIn(int messageId, ChatTextBody body) =>
      _text.subjectId == messageId && _text.subjectBody == body;

  /// Character-range on the markdown selection model, or null when none.
  ///
  /// Endpoints stay on one message. A collapsed or missing range is not
  /// an active copyable selection.
  MarkdownSelection? get textSelection => _text.range;

  /// Markdown selection model used by this facade.
  ///
  /// Viewport / body mounts only. Hosts MUST observe [textSelection] /
  /// [textSelectionSubject] instead of driving this controller as a second
  /// public API.
  @internal
  MarkdownSelectionController get markdownSelection => _text.markdownSelection;

  /// Inserts or updates the markdown body for [messageId].
  ///
  /// Returns an ownership token. Pass it back on later updates and to
  /// [removeBody]. Several mounts may share one [messageId]; only the last
  /// [removeBody] drops the registry entry. Silent after [dispose].
  ///
  /// [body] says which text of the message it is: a transcript is registered
  /// beside the caption, each with its own entry.
  Object? putBody(
    int messageId,
    Markdown model, {
    int? order,
    Object? token,
    ChatTextBody body = ChatTextBody.message,
  }) => _text.putBody(messageId, model, order: order, token: token, body: body);

  /// Registers [model] for [messageId]. Convenience alias for [putBody].
  Object? registerBody(
    int messageId,
    Markdown model, {
    int? order,
    Object? token,
  }) => putBody(messageId, model, order: order, token: token);

  /// Registers a body of [messageId] that has activatable parts to arbitrate
  /// taps for (a sticker, later a media body), the way [putBody] registers a
  /// text one.
  ///
  /// Alone it is a message with nothing to select: no text surface, no
  /// character range, and a long press on it is message selection. The facade
  /// asks the body for its activatable parts ([resolveInlineHit], before the
  /// text model's own) and its bounds. A body that is also text (the text
  /// layout of an emoji-only message) registers [putBody] as well.
  /// Returns the token to pass to [removeNonTextBody]; several mounts may
  /// share one [messageId] and the last answers. Null after [dispose].
  Object? putNonTextBody(int messageId, ChatNonTextBody body) =>
      _text.putNonTextBody(messageId, body);

  /// Removes the body that [putNonTextBody] returned [token] for.
  void removeNonTextBody(int messageId, {required Object? token}) =>
      _text.removeNonTextBody(messageId, token: token);

  // --- Stickers -------------------------------------------------------------

  /// Where the sticker of [messageId] is drawn now, in global coordinates, or
  /// null when that message shows no sticker: not mounted, not laid out, or
  /// its host marked the row inactive. Read it when it is needed: a row
  /// scrolls without rebuilding.
  Rect? stickerRectOf(int messageId) =>
      _stickerBodyOf(messageId)?.stickerGlobalRect;

  /// Plays the sticker of [messageId] again and says whether it started.
  /// False for a message without a shown sticker and while its pass runs.
  bool replaySticker(int messageId) =>
      _stickerBodyOf(messageId)?.replay() ?? false;

  /// The entry point for an interaction that came from the peer: restarts the
  /// sticker of [messageId] and tells the host where to draw the effect.
  ///
  /// Returns null when the message shows no sticker now (not mounted, scrolled
  /// out of the list, or inactive): the host then drops the interaction and
  /// sends no acknowledgement. Otherwise the
  /// result carries the sticker's current rectangle and whether it restarted
  /// (it does not while a pass is running; the effect plays either way). What
  /// else belongs to receiving (which animation, how many at once, the
  /// acknowledgement, haptics) is the host's.
  ChatRemoteStickerPlay? playRemoteInteraction(int messageId) {
    final body = _stickerBodyOf(messageId);
    final rect = body?.stickerGlobalRect;
    if (body == null || rect == null) return null;
    return ChatRemoteStickerPlay(stickerRect: rect, restarted: body.replay());
  }

  ChatStickerBody? _stickerBodyOf(int messageId) =>
      switch (_text.nonTextBodyOf(messageId)) {
        final ChatStickerBody body => body,
        _ => null,
      };

  /// Returns the mounted [MarkdownSelectionSurface] for [body] of
  /// [messageId], if any.
  MarkdownSelectionSurface? surfaceFor(
    int messageId, {
    ChatTextBody body = ChatTextBody.message,
  }) => _text.surfaceFor(messageId, body: body);

  /// Whether [globalOffset] hits the selectable text of [messageId], in any
  /// of its bodies.
  ///
  /// Returns `false` when disposed, no body is registered for [messageId],
  /// or hit-testing against registered selectable document surfaces misses
  /// that message’s text.
  bool containsGlobal(int messageId, Offset globalOffset) =>
      _text.containsGlobal(messageId, globalOffset);

  /// Whether [messageId] is the live non-collapsed **text selection** subject.
  bool hasTextSelectionOnMessage(int messageId) {
    if (_disposed || !_text.isActive || _text.subjectId != messageId) {
      return false;
    }
    final range = _text.range;
    return range != null && !range.isCollapsed;
  }

  /// Whether a **message menu** for [messageId] at [globalOffset] should
  /// report live **text selection** overlap for Copy-selected.
  ///
  /// True when text selection is active, non-collapsed, [messageId] is the
  /// **text selection subject**, and [globalOffset] lands inside a painted
  /// selection highlight rect. Subject-only (tap elsewhere on the same
  /// message) returns false.
  bool textSelectionOverlapsMessage(int messageId, Offset globalOffset) {
    if (_disposed) return false;
    return _text.textSelectionContainsGlobal(messageId, globalOffset);
  }

  /// The live **text selection** as structured content (the selected blocks,
  /// their spans and the selected range of each), or `null` when disposed,
  /// inactive, collapsed or empty. What [copyWriter] is handed on Copy, for a
  /// host menu that copies the selection itself.
  MarkdownSelectedContent? textSelectionContent() {
    if (_disposed || !_text.isActive) return null;
    final range = _text.range;
    if (range == null || range.isCollapsed) return null;
    final content = _text.markdownSelection.selectedContent();
    return content.isEmpty ? null : content;
  }

  /// Plain text of the live **text selection** range, or `null` when
  /// disposed, inactive, collapsed, or empty.
  String? textSelectionPlainText() {
    if (_disposed || !_text.isActive) return null;
    final range = _text.range;
    if (range == null || range.isCollapsed) return null;
    final text = _text.getText();
    return text.isEmpty ? null : text;
  }

  /// Removes a previously registered body.
  ///
  /// When [token] is non-null, drops only that owner. When [messageId] is
  /// the active subject and the entry is fully removed, clears **text
  /// selection**. Silent after [dispose].
  void removeBody(
    int messageId, {
    Object? token,
    ChatTextBody body = ChatTextBody.message,
  }) {
    if (_text.removeBody(messageId, token: token, body: body)) {
      _notify();
    }
  }

  /// Enters **text selection** for [messageId] under [selectionPolicy].
  ///
  /// Mobile: requires an already-selected [messageId]. Preserves existing
  /// message selection membership intact. Desktop: allows entry without prior
  /// membership and clears the selected set (exclusive).
  ///
  /// When [globalOffset] is non-null, selects the word at that point after
  /// the next frame (surface attach). When [globalOffset] is null, selects
  /// the entire subject body on the markdown model immediately.
  ///
  /// [body] picks the text of the message; without it, it is the one under
  /// [globalOffset], else the first the message has.
  ///
  /// Programmatic / test entry only — mobile gesture entry is owned by the
  /// per-body markdown scope after the viewport yields (ADR 015).
  ///
  /// Returns `false` when disposed, entry is blocked by policy / missing
  /// body, or (without [globalOffset]) select-all produced no range.
  /// Pre-arm failures leave prior text-selection state unchanged.
  bool enterTextSelection(
    int messageId, {
    Offset? globalOffset,
    ChatTextBody? body,
  }) {
    if (_disposed) return false;
    if (!selectionPolicy.allowsTextEntryWithoutMessageSelection &&
        !isSelected(messageId)) {
      return false;
    }
    _hasEstablishedTextRange = false;
    _lastSameDocTextSelection = null;
    final target =
        body ??
        (globalOffset == null ? null : _text.bodyAt(messageId, globalOffset)) ??
        _text.firstBodyOf(messageId);
    if (target == null || !_text.arm(messageId, body: target)) return false;

    if (globalOffset == null) {
      final selected = _text.selectAllSubject();
      if (!selected) {
        _text.disarm();
        return false;
      }
      _hasEstablishedTextRange = true;
      _lastSameDocTextSelection = _text.range;
      selectionPolicy.applyEnterMembership(
        replaceSelectedIds: replaceSelectedIds,
        clearMessageSelection: _clearMessageIds,
        messageId: messageId,
      );
      return true;
    }

    return _scheduleWordAtGlobal(messageId, globalOffset);
  }

  /// Arms [body] of [messageId] as the active text selection subject without immediately
  /// selecting a range, enabling direct desktop mouse click/drag and multi-click
  /// text selection gestures.
  ///
  /// Pre-arm failures leave prior text selection state unchanged.
  /// Under desktop/web policy, refuses while **message selection** is active
  /// (modes are exclusive once message multi-select is settled).
  bool armTextSelection(
    int messageId, {
    ChatTextBody body = ChatTextBody.message,
  }) {
    if (_disposed) return false;
    if (selectionPolicy.allowsTextEntryWithoutMessageSelection &&
        isSelectionMode) {
      return false;
    }
    if (!selectionPolicy.allowsTextEntryWithoutMessageSelection &&
        !isSelected(messageId)) {
      return false;
    }
    if (_text.isActive && isTextSelectionIn(messageId, body)) {
      return true;
    }
    _hasEstablishedTextRange = false;
    _lastSameDocTextSelection = null;
    if (!_text.arm(messageId, body: body)) return false;
    selectionPolicy.applyEnterMembership(
      replaceSelectedIds: replaceSelectedIds,
      clearMessageSelection: _clearMessageIds,
      messageId: messageId,
    );
    _notify();
    return true;
  }

  /// Selects the entire text of the body the text selection is in
  /// ([textSelectionBody]).
  ///
  /// Returns `false` when text selection is not active, disposed, or select-all
  /// produces no range. Marks toolbar as wanted so mounted selection chrome
  /// reveals the context menu.
  bool selectAllText() {
    if (_disposed || !_text.isActive) return false;
    final selected = _text.selectAllSubject();
    if (selected) {
      _hasEstablishedTextRange = true;
      _lastSameDocTextSelection = _text.range;
      _text.markdownSelection.toolbarWanted = true;
      _notify();
    }
    return selected;
  }

  bool _scheduleWordAtGlobal(int messageId, Offset globalOffset) {
    _pendingWordSelect = true;
    // Rebuild bodies so MarkdownSelectionScope.enabled flips on before the
    // word range lands (handles / toolbar sync need an enabled scope).
    _notify();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !_text.isActive || _text.subjectId != messageId) {
        _pendingWordSelect = false;
        return;
      }
      // selectWordAtGlobal uses _commitSelection, which does not set
      // toolbarWanted (gesture path expects showToolbar on press-end). Host
      // entry with enableTouchGestures: false never gets that press-end —
      // mark toolbar wanted before commit so the scope listener reveals it.
      if (selectionPolicy.usesTimerBasedLongPress) {
        _text.markdownSelection.toolbarWanted = true;
      }
      final sel = _text.selectWordAtGlobal(globalOffset);
      _pendingWordSelect = false;
      if (sel == null) {
        clearTextSelection();
      } else {
        _hasEstablishedTextRange = true;
        _lastSameDocTextSelection = sel;
        selectionPolicy.applyEnterMembership(
          replaceSelectedIds: replaceSelectedIds,
          clearMessageSelection: _clearMessageIds,
          messageId: messageId,
        );
        _notify();
      }
    });
    return true;
  }

  /// Clears markdown **text selection** and disarms the subject.
  ///
  /// Leaves [selectedIds] unchanged. Silent when already inactive with no
  /// range, or after [dispose].
  void clearTextSelection() {
    if (_disposed || _isDisarming) return;
    _hasEstablishedTextRange = false;
    _pendingWordSelect = false;
    _lastSameDocTextSelection = null;
    _textDragHeld = false;
    _isDisarming = true;
    try {
      if (!_text.disarm()) return;
    } finally {
      _isDisarming = false;
    }
    _notify();
  }

  /// Whether a markdown body for [messageId] should mount a selectable document
  /// surface with [markdownSelection].
  ///
  /// Under mobile policy: while **text selection** is inactive, every
  /// registered body exposes a surface when idle or message-selected (inline
  /// hit-testing and long-press entry). While text is live, the
  /// [textSelectionSubject] and every other **message-selected** body mount so
  /// a sibling long-press can own continuous retarget (ADR 015). Sibling
  /// `putDocument` may briefly re-expand the shared registry; [adopt] /
  /// [selectAllText] prune back to the subject (one-message ranges).
  ///
  /// Under desktop direct-entry: every registered body, whatever is active
  /// (idle, **message selection**, **text selection**): inline link/code/chrome
  /// activation, the text cursor and a press that retargets the **text
  /// selection subject** must keep working on every other message without a
  /// dismiss first.
  bool exposesSelectionSurface(
    int messageId, {
    ChatTextBody body = ChatTextBody.message,
  }) {
    if (_disposed) return false;
    if (!_text.hasBody(messageId, body: body)) return false;
    if (selectionPolicy.nestsTextSubjectInMessageSelection) {
      if (_text.isActive) {
        return _text.subjectId == messageId || isSelected(messageId);
      }
      return isSelected(messageId) || _selectedIds.isEmpty;
    }
    if (selectionPolicy.allowsTextEntryWithoutMessageSelection) {
      // Direct entry arms the pressed body on pointer down, so text is active
      // almost permanently. A surface only on the subject would leave every
      // other message without a text cursor, inline hit or scope until the
      // subject was dismissed. Idle, message-selection inline hits, live
      // drag-preview and an active subject all keep every mount.
      return true;
    }
    if (_text.isActive) return _text.subjectId == messageId;
    return false;
  }

  /// Records the body widget's [RenderBox] for [containsGlobal] fallback.
  ///
  /// Bodies call this so [containsGlobal] / retarget still work when the
  /// selection surface is unmounted for non-subjects. Pass `null` on unmount.
  /// Hit-tests resolve live global geometry at query time (scroll-safe).
  void reportBodyPaintBounds(
    int messageId,
    RenderBox? box, {
    ChatTextBody body = ChatTextBody.message,
  }) {
    if (_disposed) return;
    _text.reportBodyPaintBounds(messageId, box, body: body);
  }

  /// Records the painted **message surface** (bubble chrome) [RenderBox] for
  /// [containsMessageSurface] / message-menu **point state**.
  ///
  /// Hosts wrap the bubble in [ChatMessageSurfaceBounds] (or call this
  /// directly). Pass `null` on unmount. Hit-tests resolve
  /// [RenderBox.localToGlobal] at query time so scroll without rebuild stays
  /// correct — do not cache a global [Rect] across frames.
  ///
  /// [shape] outlines the painted surface inside [box] (for example the
  /// bubble's rounded rectangle). The viewport forwards it on the **message
  /// menu request** so the sheet scrim leaves exactly that outline undimmed.
  /// Hit-testing stays on the box rect. Null means the surface has no
  /// reported outline.
  void reportMessageSurfaceBounds(
    int messageId,
    RenderBox? box, {
    ShapeBorder? shape,
  }) {
    if (_disposed) return;
    _text.reportMessageSurfaceBounds(messageId, box, shape: shape);
  }

  /// Whether [globalOffset] hits the reported message surface for
  /// [messageId], falling back to the text body when no surface was reported.
  bool containsMessageSurface(int messageId, Offset globalOffset) =>
      _text.containsMessageSurface(messageId, globalOffset);

  /// Live global rect and reported outline of the message surface of
  /// [messageId], or null when no mounted surface is registered.
  ///
  /// Geometry is resolved at call time, so it is current after a scroll
  /// without rebuild. Never falls back to the text body. Null after
  /// [dispose].
  ({Rect rect, ShapeBorder? shape})? messageSurfaceGlobal(int messageId) =>
      _disposed ? null : _text.messageSurfaceGlobal(messageId);

  /// Registered markdown model for [messageId], or null when none.
  Markdown? bodyOf(int messageId, {ChatTextBody body = ChatTextBody.message}) =>
      _text.bodyOf(messageId, body: body);

  /// Whether [messageId] has [body] registered, or any text body without it.
  bool hasBody(int messageId, {ChatTextBody? body}) =>
      _text.hasBody(messageId, body: body);

  /// Whether [messageId] is currently the armed text-selection subject.
  bool isDocumentArmed(int messageId) => _text.isDocumentArmed(messageId);

  bool _isCopying = false;

  /// Copies the active plain-text range, then applies [selectionPolicy]
  /// Copy-success effects and notifies via [ChatCopied].
  ///
  /// Returns `false` when disposed, text selection is inactive, there is no
  /// non-empty range, or the write failed (reported to
  /// [FlutterError.reportError]); the state is then unchanged and nothing is
  /// notified. Returns `false` too when [canCopy] refuses the subject; that
  /// is reported once as [ChatCopyRefused].
  Future<bool> copyTextSelection() async {
    if (_disposed || !_text.isActive || _isCopying) return false;
    final currentSubject = _text.subjectId;
    if (currentSubject case final subject? when !isCopyAllowed(subject)) {
      _refuseCopy(subject, ChatCopyPath.textSelection);
      return false;
    }
    final text = _text.getText();
    if (text.isEmpty) return false;
    final copy = ChatTextCopy(
      plainText: text,
      origin: ChatCopyOrigin.textSelection,
      messageId: currentSubject,
      body: _text.subjectBody,
      // Only a host writer reads the structure.
      content: copyWriter == null
          ? null
          : _text.markdownSelection.selectedContent(),
    );
    _isCopying = true;
    final bool written;
    try {
      written = await _write(copy);
    } finally {
      _isCopying = false;
    }
    if (!written ||
        _disposed ||
        !_text.isActive ||
        _text.subjectId != currentSubject) {
      return false;
    }
    selectionPolicy.applyCopySuccess(
      clearTextSelection: clearTextSelection,
      clearMessageSelection: clear,
    );
    _notifyInteraction(
      ChatSelectionInteraction.copied(
        text: text,
        origin: ChatCopyOrigin.textSelection,
      ),
    );
    return true;
  }

  // Whether [copy] was written; a failure is reported.
  Future<bool> _write(ChatTextCopy copy) async {
    try {
      await switch (copyWriter) {
        final write? => write(copy),
        null => Clipboard.setData(ClipboardData(text: copy.plainText)),
      };
      return true;
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'chat_scroll_view',
          context: ErrorDescription('while copying ${copy.origin.name}'),
        ),
      );
      return false;
    }
  }

  /// Registers [listener] for [ChatSelectionInteraction] outcomes.
  ///
  /// Dedup-on-add; snapshot dispatch. Silent after [dispose].
  void addInteractionListener(ValueChanged<ChatSelectionInteraction> listener) {
    if (_disposed) return;
    if (_interactionListeners.contains(listener)) return;
    _interactionListeners.add(listener);
  }

  /// Removes a listener registered with [addInteractionListener].
  void removeInteractionListener(
    ValueChanged<ChatSelectionInteraction> listener,
  ) {
    _interactionListeners.remove(listener);
  }

  void _notifyInteraction(ChatSelectionInteraction interaction) {
    onInteraction?.call(interaction);
    for (final cb in List<ValueChanged<ChatSelectionInteraction>>.of(
      _interactionListeners,
      growable: false,
    )) {
      cb(interaction);
    }
  }

  // --- Inline hits (links & code) ---

  /// Resolves whether [globalOffset] hits an inline element (hyperlink,
  /// mention, hashtag, embed, or code block / monospace snippet) in the
  /// registered body of [messageId].
  ///
  /// Returns a [ChatInlineHit] descriptor when an inline element is hit,
  /// or `null` when the point lands on unformatted plain text, padding,
  /// or outside mounted body text.
  ChatInlineHit? resolveInlineHit(int messageId, Offset globalOffset) =>
      _text.resolveInlineHit(messageId, globalOffset);

  /// Resolves an inline hit at a logical [blockIndex] and rendered-text [offset]
  /// for [messageId].
  ///
  /// Pure model query without render tree dependencies. Returns [ChatInlineHit$Link]
  /// for hyperlink spans, [ChatInlineHit$Code] for monospace spans or interactive
  /// fenced code blocks (when [isHeader] or [isBottomBar] is true), or `null` for
  /// unformatted/plain text or fenced code bodies (which delegate to text selection).
  ChatInlineHit? inlineHitAt({
    required int messageId,
    required int blockIndex,
    required int offset,
    bool isHeader = false,
    bool isBottomBar = false,
  }) => _text.inlineHitAt(
    messageId: messageId,
    blockIndex: blockIndex,
    offset: offset,
    isHeader: isHeader,
    isBottomBar: isBottomBar,
  );

  /// Dispatches an inline hit (link activation or code click-to-copy).
  ///
  /// [gesture] is [ChatInlineGesture.tap] for primary activation and
  /// [ChatInlineGesture.longPress] when routed from [handleInlineHitLongPress]
  /// (code hold-to-copy). Hosts can key haptics / feedback on the gesture.
  ///
  /// Returns `true` if the inline hit was handled as a first-class action,
  /// or `false` if it was suppressed by policy (e.g. mobile message selection
  /// mode suppressing ordinary link opens) or after [dispose].
  ///
  /// Handled inline hits do not dismiss active text selection, do not toggle
  /// message selection membership, and do not fire idle message taps.
  bool handleInlineHit(
    ChatInlineHit hit, {
    ChatInlineGesture gesture = ChatInlineGesture.tap,
  }) {
    if (_disposed) return false;
    // One gate for every [ChatInlineHit] variant — do not special-case link
    // vs code/COPY chrome (that flip-flops idle vs selected behavior).
    if (_suppressesInlineActivation(hit)) {
      return false;
    }
    // Code is a copy whoever writes it: refused, it is neither copied here
    // nor handed to the host as [ChatCodeActivated].
    if (hit case ChatInlineHit$Code(
      :final messageId,
      :final kind,
    ) when !isCopyAllowed(messageId)) {
      _refuseCopy(messageId, ChatCopyPath.ofCode(kind), gesture: gesture);
      return true;
    }
    // A tapped code snippet copies itself when the facade owns the clipboard;
    // every other hit is one interaction for the host.
    if (hit case ChatInlineHit$Code(
      :final messageId,
      :final code,
      :final language,
    ) when copyCodeOnClick) {
      unawaited(_copyCode(messageId, code, language, gesture));
      return true;
    }
    // Press ink for a link arms on pointer down via [beginSpanFeedback]; the
    // action does not flash again.
    final interaction = _activationOf(hit, gesture);
    if (interaction == null) return false;
    _notifyInteraction(interaction);
    return true;
  }

  // The interaction a hit reports to the host, the one mapping both gestures
  // share; null for a hit the host is not told about. An embed the host does
  // not act on is part of the text, so its tap goes on to the message. A
  // sticker is not gated like an embed: it is meant to be tapped, and the body
  // replays the animation on this notification. A body part reports only its
  // activate role: a menu part's tap opens the message menu, which the
  // viewport builds, so the facade leaves it unhandled.
  ChatSelectionInteraction? _activationOf(
    ChatInlineHit hit,
    ChatInlineGesture gesture,
  ) => switch (hit) {
    ChatInlineHit$Link(:final messageId, :final title, :final url) =>
      ChatSelectionInteraction.linkActivated(
        messageId: messageId,
        title: title,
        url: url,
        gesture: gesture,
      ),
    ChatInlineHit$Mention$Resolved(:final messageId, :final id, :final name) =>
      ChatSelectionInteraction.resolvedMentionActivated(
        messageId: messageId,
        id: id,
        name: name,
        gesture: gesture,
      ),
    ChatInlineHit$Mention$Username(:final messageId, :final name) =>
      ChatSelectionInteraction.usernameMentionActivated(
        messageId: messageId,
        name: name,
        gesture: gesture,
      ),
    ChatInlineHit$Hashtag(:final messageId, :final tag) =>
      ChatSelectionInteraction.hashtagActivated(
        messageId: messageId,
        tag: tag,
        gesture: gesture,
      ),
    ChatInlineHit$Embed(:final messageId, :final target, :final alt) =>
      handlesEmbedHits
          ? ChatSelectionInteraction.embedActivated(
              messageId: messageId,
              target: target,
              alt: alt,
              gesture: gesture,
            )
          : null,
    ChatInlineHit$Sticker(
      :final messageId,
      :final content,
      :final stickerRect,
    ) =>
      ChatSelectionInteraction.stickerActivated(
        messageId: messageId,
        content: content,
        gesture: gesture,
        stickerRect: stickerRect,
        tapTime: monotonicClock(),
      ),
    ChatInlineHit$Code(:final messageId, :final code) =>
      ChatSelectionInteraction.codeActivated(
        messageId: messageId,
        code: code,
        gesture: gesture,
      ),
    ChatInlineHit$BodyPart(
      :final messageId,
      :final partId,
      :final rect,
      role: ChatBodyPartRole.activate,
    )
        when gesture == ChatInlineGesture.tap =>
      ChatSelectionInteraction.bodyPartActivated(
        messageId: messageId,
        partId: partId,
        rect: rect,
      ),
    ChatInlineHit$BodyPart() => null,
  };

  /// Whether a tap on [hit] does something of its own: every kind, except an
  /// embed the host does not act on and a part that is text (both are part of
  /// the text: no highlight, no click cursor, and a selection may start
  /// there).
  @internal
  bool actsOnTap(ChatInlineHit? hit) => switch (hit) {
    null => false,
    ChatInlineHit$Embed() => handlesEmbedHits,
    ChatInlineHit$BodyPart(:final isText) => !isText,
    _ => true,
  };

  // --- Copy refusal ---

  /// The host's answer to whether a message may be copied; null (the
  /// default) allows every message. See *Copy refusal* on the class.
  ///
  /// Assigning a different function calls [reapplyCanCopy].
  ChatCanCopy? get canCopy => _canCopy;
  set canCopy(ChatCanCopy? value) {
    if (identical(_canCopy, value)) return;
    _canCopy = value;
    reapplyCanCopy();
  }

  ChatCanCopy? _canCopy;

  /// Whether [messageId] may be copied: [canCopy]'s answer, true without one.
  bool isCopyAllowed(int messageId) => _canCopy?.call(messageId) ?? true;

  /// Tells the facade that [canCopy]'s answers may have changed (the host's
  /// rules changed in place): the bodies redraw their copy chrome and the
  /// facade's listeners are notified, so copy entries built from
  /// [isCopyAllowed] rebuild. The selection is left as it is; a host that
  /// clears it calls [clear] itself. A no-op once disposed.
  void reapplyCanCopy() {
    if (_disposed) return;
    _notify();
  }

  /// Whether a copy of [messageIds] (a message selection, say) is refused:
  /// true when [canCopy] answers false for any of them, after reporting one
  /// [ChatCopyRefused] for the first such message, with [path]'s origin, and
  /// the `copyRefused` event naming [path].
  ///
  /// The facade writes no message-selection copy itself; a host asks this
  /// before it writes one, so that copy is refused and reported like the
  /// facade's own. False when disposed.
  bool refusesCopy(
    Iterable<int> messageIds, {
    ChatCopyPath path = ChatCopyPath.messageSelection,
  }) {
    if (_disposed) return false;
    for (final id in messageIds) {
      if (isCopyAllowed(id)) continue;
      _refuseCopy(id, path);
      return true;
    }
    return false;
  }

  void _refuseCopy(
    int messageId,
    ChatCopyPath path, {
    ChatInlineGesture? gesture,
  }) {
    ChatDiagnostics.current.emit(
      ChatEventLevel.info,
      ChatEventCategory.capabilities,
      ChatSelectionOp.copyRefused,
      correlation: ChatCorrelation(
        chatId: chatId,
        scrollId: messageId.toString(),
      ),
      fields: () => {'path': path},
    );
    _notifyInteraction(
      ChatSelectionInteraction.copyRefused(
        messageId: messageId,
        origin: path.origin,
        gesture: gesture,
      ),
    );
  }

  // A code tap's copy, notified once written.
  Future<void> _copyCode(
    int messageId,
    String code,
    String? language,
    ChatInlineGesture gesture,
  ) async {
    final written = await _write(
      ChatTextCopy(
        plainText: code,
        origin: ChatCopyOrigin.codeTap,
        messageId: messageId,
        codeLanguage: language,
      ),
    );
    if (!written || _disposed) return;
    _notifyInteraction(
      ChatSelectionInteraction.copied(
        text: code,
        origin: ChatCopyOrigin.codeTap,
        messageId: messageId,
        gesture: gesture,
      ),
    );
  }

  /// Whether link / inline-code / fenced COPY chrome taps must not activate.
  ///
  /// Suppresses when a **non-collapsed** character-range is live (not merely
  /// desktop arm-for-entry) — everywhere, or only in the range's own message
  /// under [ChatSelectionPolicy.scopesTextRangeSuppressionToSubject] — or
  /// under mobile **message selection** mode.
  ///
  /// In **message selection** mode under any policy, a hit on a body that
  /// paints no text (a sticker, a GIF, an emoji-only body, a body part; see
  /// [putNonTextBody]) does not activate either: the body is the message, so
  /// a click on it toggles the message, as on a text message. Links and code
  /// in text keep [ChatSelectionPolicy.suppressesLinkTapInMessageSelection].
  bool _suppressesInlineActivation(ChatInlineHit hit) {
    final messageId = hit.messageId;
    if (_hasLiveTextRange &&
        (!selectionPolicy.scopesTextRangeSuppressionToSubject ||
            _text.subjectId == messageId)) {
      return true;
    }
    if (!isSelectionMode) return false;
    return selectionPolicy.suppressesLinkTapInMessageSelection ||
        hit is ChatInlineHit$BodyPart ||
        _text.nonTextBodyOf(messageId) != null;
  }

  /// True when the facade owns a copyable character-range (not arm-only).
  bool get _hasLiveTextRange => switch (_text.range) {
    final sel? when !sel.isCollapsed => true,
    _ => false,
  };

  /// Dispatches an inline element long-press.
  ///
  /// Links emit [ChatLinkActivated] with [ChatInlineGesture.longPress] (preview
  /// sheet, etc.) and leave press ink until pointer up. Code / COPY chrome
  /// reuses [handleInlineHit] with [ChatInlineGesture.longPress] so
  /// hold-to-copy matches tap-to-copy (including [copyCodeOnClick] and
  /// activation suppression) while preserving gesture for host haptics, then
  /// [abortSpanFeedback] so the highlight does not linger after the action.
  ///
  /// Returns `true` if the long-press was handled and should suppress message
  /// selection entry.
  bool handleInlineHitLongPress(ChatInlineHit hit) {
    if (_disposed) return false;
    switch (hit) {
      case ChatInlineHit$Sticker():
        // A long press on a sticker is message selection, not an activation:
        // it is told (the body restarts under its tap policy) and not claimed.
        if (!_suppressesInlineActivation(hit)) {
          _notifyInteraction(_activationOf(hit, ChatInlineGesture.longPress)!);
        }
        return false;
      case ChatInlineHit$BodyPart():
        // A long press on a body part is the message's (selection, span, the
        // host's menu or context preview), whatever the part's role.
        return false;
      case ChatInlineHit$Code():
        // Same action as tap, tagged long-press. Drop press ink immediately —
        // the gesture already completed (unlike link long-press, which keeps
        // ink until pointer up).
        final handled = handleInlineHit(
          hit,
          gesture: ChatInlineGesture.longPress,
        );
        if (handled) abortSpanFeedback();
        return handled;
      case ChatInlineHit$Link() ||
          ChatInlineHit$Mention() ||
          ChatInlineHit$Hashtag() ||
          ChatInlineHit$Embed():
        final interaction = _activationOf(hit, ChatInlineGesture.longPress);
        if (interaction == null) return false;
        // Read before the notification: a handler may add listeners, and the
        // press is handled only if someone was listening for it.
        final hasHandlers =
            onInteraction != null || _interactionListeners.isNotEmpty;
        _notifyInteraction(interaction);
        return hasHandlers;
    }
  }

  ChatSpanFeedback? _spanFeedback;

  /// Currently active span feedback animation, or null when idle.
  ChatSpanFeedback? get spanFeedback => _spanFeedback;

  final _spanFeedbackListeners = <ChatSpanFeedbackCallback>[];
  final _spanFeedbackTriggerListeners = <ChatSpanFeedbackTriggerCallback>[];
  final _spanFeedbackReleaseListeners = <ChatSpanFeedbackReleaseCallback>[];
  final _spanFeedbackAbortListeners = <ChatSpanFeedbackAbortCallback>[];

  /// Registers [listener] for active span feedback changes.
  ///
  /// Dedup-on-add; snapshot dispatch. Receives the active [ChatSpanFeedback]
  /// or null when feedback clears. Silent after [dispose].
  void addSpanFeedbackListener(ChatSpanFeedbackCallback listener) {
    if (_disposed || _spanFeedbackListeners.contains(listener)) return;
    _spanFeedbackListeners.add(listener);
  }

  /// Removes a listener registered with [addSpanFeedbackListener].
  void removeSpanFeedbackListener(ChatSpanFeedbackCallback listener) {
    _spanFeedbackListeners.remove(listener);
  }

  void _notifySpanFeedback(ChatSpanFeedback? feedback) {
    for (final cb in List<ChatSpanFeedbackCallback>.of(
      _spanFeedbackListeners,
      growable: false,
    )) {
      cb(feedback);
    }
  }

  /// Registers [listener] for span feedback **begin** (press down) requests.
  ///
  /// Dedup-on-add; snapshot dispatch. Receives `(messageId, contourPath, touchOrigin)`.
  /// Silent after [dispose].
  void addSpanFeedbackTriggerListener(
    ChatSpanFeedbackTriggerCallback listener,
  ) {
    if (_disposed || _spanFeedbackTriggerListeners.contains(listener)) return;
    _spanFeedbackTriggerListeners.add(listener);
  }

  /// Removes a listener registered with [addSpanFeedbackTriggerListener].
  void removeSpanFeedbackTriggerListener(
    ChatSpanFeedbackTriggerCallback listener,
  ) {
    _spanFeedbackTriggerListeners.remove(listener);
  }

  void _notifySpanFeedbackTrigger(
    int messageId,
    Path contourPath,
    Offset touchOrigin,
  ) {
    for (final cb in List<ChatSpanFeedbackTriggerCallback>.of(
      _spanFeedbackTriggerListeners,
      growable: false,
    )) {
      cb(messageId, contourPath, touchOrigin);
    }
  }

  /// Registers [listener] for span feedback **release** (fade) requests.
  void addSpanFeedbackReleaseListener(
    ChatSpanFeedbackReleaseCallback listener,
  ) {
    if (_disposed || _spanFeedbackReleaseListeners.contains(listener)) return;
    _spanFeedbackReleaseListeners.add(listener);
  }

  /// Removes a listener registered with [addSpanFeedbackReleaseListener].
  void removeSpanFeedbackReleaseListener(
    ChatSpanFeedbackReleaseCallback listener,
  ) {
    _spanFeedbackReleaseListeners.remove(listener);
  }

  void _notifySpanFeedbackRelease() {
    for (final cb in List<ChatSpanFeedbackReleaseCallback>.of(
      _spanFeedbackReleaseListeners,
      growable: false,
    )) {
      cb();
    }
  }

  /// Registers [listener] for span feedback **abort** (immediate clear).
  void addSpanFeedbackAbortListener(ChatSpanFeedbackAbortCallback listener) {
    if (_disposed || _spanFeedbackAbortListeners.contains(listener)) return;
    _spanFeedbackAbortListeners.add(listener);
  }

  /// Removes a listener registered with [addSpanFeedbackAbortListener].
  void removeSpanFeedbackAbortListener(ChatSpanFeedbackAbortCallback listener) {
    _spanFeedbackAbortListeners.remove(listener);
  }

  void _notifySpanFeedbackAbort() {
    for (final cb in List<ChatSpanFeedbackAbortCallback>.of(
      _spanFeedbackAbortListeners,
      growable: false,
    )) {
      cb();
    }
  }

  /// Whether inline **tap highlight** may arm for the current selection state.
  ///
  /// Under mobile policy, returns `false` while **message selection** mode or
  /// **text selection** is active. Desktop always allows arming.
  bool get allowsInlineTapHighlight {
    if (!selectionPolicy.suppressesTapHighlightDuringSelection) {
      return true;
    }
    return !isSelectionMode && !isTextSelectionActive;
  }

  /// Begins press-lifecycle span feedback (pointer down on a pressable hit).
  ///
  /// Bodies listen via [addSpanFeedbackTriggerListener] and own the
  /// [AnimationController]s. Silent after [dispose], or when
  /// [allowsInlineTapHighlight] is false.
  void beginSpanFeedback({
    required int messageId,
    required Path contourPath,
    required Offset touchOrigin,
  }) {
    if (_disposed || !allowsInlineTapHighlight) return;
    _notifySpanFeedbackTrigger(messageId, contourPath, touchOrigin);
  }

  /// Alias for [beginSpanFeedback] (press-down arming).
  void triggerSpanFeedback({
    required int messageId,
    required Path contourPath,
    required Offset touchOrigin,
  }) => beginSpanFeedback(
    messageId: messageId,
    contourPath: contourPath,
    touchOrigin: touchOrigin,
  );

  /// Releases active span feedback into the fade-out phase (pointer up).
  ///
  /// Bodies complete expand if needed (min hold), then run release fade.
  /// Silent after [dispose].
  void releaseSpanFeedback() {
    if (_disposed) return;
    _notifySpanFeedbackRelease();
  }

  /// Aborts active span feedback immediately (selection / span yield).
  ///
  /// No release fade. Silent after [dispose].
  void abortSpanFeedback() {
    if (_disposed) return;
    _notifySpanFeedbackAbort();
  }

  /// Sets or clears the active [ChatSpanFeedback].
  void setSpanFeedback(ChatSpanFeedback? feedback) {
    if (_disposed || identical(_spanFeedback, feedback)) return;
    _spanFeedback = feedback;
    _notifySpanFeedback(feedback);
  }

  bool _hasEstablishedTextRange = false;
  bool _pendingWordSelect = false;
  bool _isDisarming = false;

  /// Last non-collapsed same-document range while text is live.
  ///
  /// Handle drags that hit a sibling mount briefly commit a cross-document
  /// range; we restore this instead of pinning to subject start/end (which
  /// flashes full-body or reversed selection for the rest of the gesture).
  MarkdownSelection? _lastSameDocTextSelection;

  /// The range the markdown controller held at its previous notification.
  MarkdownSelection? _seenTextRange;

  /// Whether a pointer that has made a range is still down.
  bool _textDragHeld = false;

  /// A pointer that went down on a text body moved: with a range live, it is
  /// a text drag until [endTextDrag].
  @internal
  void holdTextDrag() {
    if (_disposed) return;
    if (_text.range case final range? when !range.isCollapsed) {
      _textDragHeld = _text.isActive;
    }
  }

  /// The pointer of [holdTextDrag] left; a range that is empty now is over.
  @internal
  void endTextDrag() {
    if (_disposed || !_textDragHeld) return;
    _textDragHeld = false;
    if (_text.range?.isCollapsed ?? true) clearTextSelection();
  }

  void _onTextRangeChanged() {
    final previous = _seenTextRange;
    final range = _seenTextRange = _text.range;
    // The markdown controller also notifies when its document registry
    // changes: every body that attaches or detaches, so once per row a scroll
    // mounts. With no range before or after and no text selection, nothing
    // this facade exposes changed, and a notification would rebuild every
    // listener (the chrome of each mounted row) on the next frame.
    if (previous == null && range == null && !_text.isActive) return;
    if (_disposed || _isDisarming) return;
    if (_pendingWordSelect) return;

    switch (_text.range) {
      case final sel? when !sel.isCollapsed:
        final docId = sel.base.documentId;
        final extentId = sel.extent.documentId;
        // Character ranges stay one message, and one text of it. A handle /
        // drag that walks onto a sibling mount must not clear text and must
        // not pin to document edges (full-body / reverse flash). Restore the last on-subject range.
        if (docId != extentId) {
          final last = _lastSameDocTextSelection;
          if (_text.isActive &&
              _hasEstablishedTextRange &&
              last != null &&
              _isSubject(last.base.documentId) &&
              _isSubject(last.extent.documentId)) {
            if (_text.range != last) {
              // Public setter arms toolbarWanted on mobile. This restore is a
              // mid-gesture same-document clamp when a drag hit a sibling
              // mount — not a settled present. Autoscroll geometry refresh
              // would otherwise re-show the adaptive toolbar before drag end.
              _text.markdownSelection.selection = last;
              _text.markdownSelection.toolbarWanted = false;
            }
            return;
          }
          clearTextSelection();
          return;
        }
        if (ChatTextBodyDocument.read(docId) case (final id, final body)) {
          if (!_text.isActive || !isTextSelectionIn(id, body)) {
            if (!_adoptTextSubject(id, body)) {
              return;
            }
          }
          _hasEstablishedTextRange = true;
          _lastSameDocTextSelection = sel;
        }
      // Under a pointer that is still down, a range that shrank to where it
      // began is the drag passing its start: cleared here, the rest of the
      // drag would begin a range in whatever text it is over next.
      case final caret? when _textDragHeld && _isSubject(caret.base.documentId):
        break;
      case _ when _text.isActive && _hasEstablishedTextRange:
        clearTextSelection();
        return;
      case _:
        break;
    }
    _notify();
  }

  bool _isSubject(Object documentId) =>
      switch (ChatTextBodyDocument.read(documentId)) {
        (final id, final body) => isTextSelectionIn(id, body),
        null => false,
      };

  /// Adopts a scope-created range as the active **text selection subject**.
  ///
  /// Preserves the markdown range. Applies [selectionPolicy] enter membership
  /// (mobile nest / desktop exclusive clear). Returns `false` when policy or
  /// registration refuses the subject.
  bool _adoptTextSubject(int messageId, ChatTextBody body) {
    if (_disposed) return false;
    if (!selectionPolicy.allowsTextEntryWithoutMessageSelection &&
        !isSelected(messageId)) {
      return false;
    }
    final retargeting =
        _text.isActive &&
        _text.subjectId != null &&
        !isTextSelectionIn(messageId, body);
    if (!_text.adopt(messageId, body: body)) return false;
    if (retargeting) {
      // Prior subject left toolbarWanted set; the new scope must not restore
      // that toolbar mid long-press (gesture showToolbar runs on settle).
      _text.markdownSelection.toolbarWanted = false;
    }
    selectionPolicy.applyEnterMembership(
      replaceSelectedIds: replaceSelectedIds,
      clearMessageSelection: _clearMessageIds,
      messageId: messageId,
    );
    return true;
  }

  /// Optional maximum size of [selectedIds]. `null` (the default) means
  /// unlimited.
  ///
  /// A select span does not grow past this size. Unselect spans ignore it
  /// and may shrink the set while it is at the cap.
  int? selectionCap;

  /// Whether [count] has reached [selectionCap]. Always `false` when the
  /// cap is `null`.
  bool get isAtSelectionCap {
    final cap = selectionCap;
    return cap != null && _selectedIds.length >= cap;
  }

  /// Bumps whenever an add is refused because the set is already at
  /// [selectionCap]. The selected set does not change, so [addListener]
  /// on this controller does not fire — listen here to shake chrome or
  /// play an error haptic.
  ValueListenable<int> get capHits => _capHits;

  bool _capHitScheduled = false;

  /// Records a refused add at [selectionCap]. The viewport calls this
  /// when a select span cannot grow; hosts normally listen to [capHits]
  /// instead of calling this themselves.
  void notifyCapHit() {
    void bump() {
      if (_disposed) return;
      _capHits.value++;
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_capHitScheduled) return;
      _capHitScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _capHitScheduled = false;
        bump();
      });
      return;
    }
    bump();
  }

  /// Whether a long-press on [messageId] at [globalOffset] would route into
  /// text selection under [selectionPolicy].
  ///
  /// Mobile: requires [messageId] to be already message-selected and the
  /// point to hit that message’s body. Yields for the live **text selection
  /// subject** and for other selected bodies (retarget) so the per-body
  /// markdown scope owns continuous long-press → drag-extend (ADR 015).
  /// Padding / chrome on a selected row still returns `false` so the viewport
  /// keeps the long-press for an unselect span.
  ///
  /// The viewport uses this on pointer-down to **yield** its long-press
  /// recognizer. It is not a one-shot enter-text API.
  @internal
  bool shouldRouteLongPressToText(int messageId, Offset globalOffset) {
    if (_disposed) return false;
    if (!selectionPolicy.routesLongPressToTextSelection) return false;
    if (!isSelected(messageId)) return false;
    return _text.containsGlobal(messageId, globalOffset);
  }

  /// Whether a long-press on [messageId] at [globalOffset] routes to text.
  ///
  /// Returns the same predicate as [shouldRouteLongPressToText]. Does **not**
  /// one-shot [enterTextSelection] — continuous entry is owned by the per-body
  /// markdown scope after the viewport yields (ADR 015). Prefer
  /// [enterTextSelection] / [armTextSelection] for programmatic hosts and
  /// tests.
  ///
  /// Viewport selection pointer only (legacy name retained for Seam S).
  @internal
  bool routeLongPressToTextSelection(int messageId, Offset globalOffset) =>
      shouldRouteLongPressToText(messageId, globalOffset);

  /// Host predicate: per-id membership and chrome grants.
  /// `null` (the default) is [ChatSelectionAllowed.full] for every
  /// present message. A non-selectable id is never a span hit and is omitted
  /// from the selection span. Chrome wrap follows
  /// [ChatSelectionAllowed.showsChrome].
  ///
  /// Assigning a new function (or `null`) re-filters [selectedIds] and
  /// notifies [addSelectionAllowedListener]. Prefer a new closure (or
  /// [reapplySelectionAllowed]) when closed-over host state changes.
  ChatSelectionAllowed Function(int messageId)? get selectionAllowed =>
      _selectionAllowed;
  set selectionAllowed(ChatSelectionAllowed Function(int messageId)? value) {
    if (identical(_selectionAllowed, value)) return;
    _selectionAllowed = value;
    reapplySelectionAllowed();
  }

  ChatSelectionAllowed Function(int messageId)? _selectionAllowed;

  /// Resolved [ChatSelectionAllowed] for [messageId].
  /// [ChatSelectionAllowed.full] when [selectionAllowed] is null.
  ChatSelectionAllowed isSelectionAllowed(int messageId) =>
      _selectionAllowed?.call(messageId) ?? ChatSelectionAllowed.full;

  /// Whether [messageId] may join the selected set.
  bool isSelectable(int messageId) =>
      isSelectionAllowed(messageId).isSelectable;

  /// Re-runs [selectionAllowed] against [selectedIds] and notifies
  /// [addSelectionAllowedListener] without requiring a new function
  /// identity.
  ///
  /// Use when the predicate closes over mutable host state that changed
  /// in place and the host did not reassign [selectionAllowed].
  void reapplySelectionAllowed() {
    _notifySelectionAllowed();
    final next = _selectedIds.where(isSelectable).toSet();
    if (next.length == _selectedIds.length && _selectedIds.containsAll(next)) {
      return;
    }
    _selectedIds
      ..clear()
      ..addAll(next);
    _onMembershipChanged();
    _notify();
  }

  /// Registers [listener] for [selectionAllowed] changes (assign or
  /// [reapplySelectionAllowed]). Dedup-on-add; snapshot dispatch.
  ///
  /// The selected-set [Listenable] does **not** fire when [selectedIds] is
  /// unchanged — listen here for chrome-wrap invalidation.
  void addSelectionAllowedListener(VoidCallback listener) {
    if (_selectionAllowedListeners.contains(listener)) return;
    _selectionAllowedListeners.add(listener);
  }

  /// Removes a listener registered with [addSelectionAllowedListener].
  void removeSelectionAllowedListener(VoidCallback listener) =>
      _selectionAllowedListeners.remove(listener);

  void _notifySelectionAllowed() {
    for (final cb in _selectionAllowedListeners.toList(growable: false)) {
      cb();
    }
  }

  // --- Listeners ---

  /// An insertion-ordered set: every mounted message row subscribes, so add
  /// and remove run on each row that enters or leaves the build range, and a
  /// list's equality scan over the other rows' callbacks cost as much as a
  /// row's text layout. The set also makes a double registration with the
  /// same closure a no-op — otherwise the symmetric `removeListener` would
  /// strip only one of them and the listener would keep firing for the rest
  /// of the controller's lifetime.
  final _listeners = <VoidCallback>{};

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  bool _notifyScheduled = false;

  void _notify() {
    // Before the trampoline below, not in it: the engine reads the flag on the
    // pointer up, and a deferred listener round would let one tap through the
    // other side of a mode change.
    _syncSpoilerTaps();
    // Span auto-scroll applies from performLayout. Listeners (composer,
    // chrome) call setState — illegal during persistentCallbacks. Same
    // trampoline as ChatScrollController.isAtTail.
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      if (_notifyScheduled) return;
      _notifyScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notifyScheduled = false;
        if (_disposed) return;
        _notifyNow();
      });
      return;
    }
    _notifyNow();
  }

  /// A tap on a hidden spoiler reveals it only outside a selection mode. In
  /// one a tap toggles the row and the spoiler stays hidden, as on Android
  /// (`ChatMessageCell` takes no spoiler touch while the chat is selecting).
  /// Every membership change, committed or drag preview, ends in [_notify], so
  /// this one place keeps the engine's flag equal to [isSelectionMode].
  void _syncSpoilerTaps() {
    if (_disposed) return;
    _text.spoilers.tapReveals = !isSelectionMode;
  }

  void _notifyNow() {
    // Iterate a snapshot: a listener may add/remove listeners while reacting
    // (e.g. a message widget unmounting during the resulting rebuild).
    for (final cb in _listeners.toList(growable: false)) {
      cb();
    }
  }

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;
  bool _disposed = false;

  /// Drop all listeners. Call from the owning widget's `dispose`. Idempotent
  /// — safe to call twice.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _dragSelectedIds = null;
    _hasEstablishedTextRange = false;
    _pendingWordSelect = false;
    _lastSameDocTextSelection = null;
    _text.markdownSelection.removeListener(_onTextRangeChanged);
    _spoilerDust?.dispose();
    _spoilerDust = null;
    _listeners.clear();
    _selectionAllowedListeners.clear();
    _interactionListeners.clear();
    _spanFeedbackListeners.clear();
    _spanFeedbackTriggerListeners.clear();
    _spanFeedbackReleaseListeners.clear();
    _spanFeedbackAbortListeners.clear();
    _spanFeedback = null;
    _capHits.dispose();
    _viewportMoves.dispose();
    _text.dispose();
    // Drop the set: a stale reference held by a consumer (e.g. a toolbar
    // queueing an undo) must not silently match unrelated ids in a fresh
    // conversation that happens to reuse the same numeric range.
    _selectedIds.clear();
  }
}

/// A monotonic reading of time as a [Duration] since some fixed start: it
/// never goes back, and only differences between two readings mean anything.
typedef ChatMonotonicClock = Duration Function();

/// What `ChatSelectionController.playRemoteInteraction` hands a host that
/// applies a peer's interaction to a shown sticker.
@immutable
final class ChatRemoteStickerPlay {
  /// Creates the result.
  const ChatRemoteStickerPlay({
    required this.stickerRect,
    required this.restarted,
  });

  /// Where the sticker is drawn now, in global coordinates.
  final Rect stickerRect;

  /// Whether the sticker's animation restarted for this interaction.
  final bool restarted;

  @override
  bool operator ==(Object other) =>
      other is ChatRemoteStickerPlay &&
      other.stickerRect == stickerRect &&
      other.restarted == restarted;

  @override
  int get hashCode => Object.hash(stickerRect, restarted);

  @override
  String toString() =>
      'ChatRemoteStickerPlay(stickerRect: $stickerRect, restarted: $restarted)';
}

/// [ChangeNotifier] with a public trigger.
final class _ViewportMoves extends ChangeNotifier {
  void fire() => notifyListeners();
}
