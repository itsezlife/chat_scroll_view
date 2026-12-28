import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_log.dart';
import 'package:attach_sheet/src/debug/attach_send_op.dart';
import 'package:attach_sheet/src/edit/attach_editor.dart';
import 'package:attach_sheet/src/header/attach_selection_header.dart';
import 'package:attach_sheet/src/host/attach_caption_dock.dart';
import 'package:attach_sheet/src/host/attach_sheet_host.dart';
import 'package:attach_sheet/src/limits/attach_capabilities.dart';
import 'package:attach_sheet/src/panel/attach_interaction.dart';
import 'package:attach_sheet/src/panel/attach_send_origins.dart';
import 'package:attach_sheet/src/policy/attach_panel_style.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' hide RichText;

/// The state behind the **attach panel**: the caption, the send options, the
/// menus' entries, and the send itself.
///
/// One per open. The sheet's panel, the picker-mode viewer's bottom slot and
/// the confirm box all draw the same controller, so the caption and options
/// follow the user between them.
///
/// The caption starts as the host's composer text (the **caption move**)
/// and goes back in `AttachOutcome.cancelled`. The options start from the
/// [store] (when given) and are written back on send.
final class AttachSendController {
  /// A controller over [selection] for [policy]. The caption copies and
  /// pastes through [clipboard], and hands media pasted into it to
  /// [onPastedMedia].
  AttachSendController({
    required this.selection,
    required this.policy,
    required this.host,
    required this.onSend,
    RichText initialCaption = RichText.empty,
    SendOptions initialOptions = const SendOptions(),
    this.store,
    this.editor,
    AttachCapabilities? capabilities,
    RichClipboard? clipboard,
    Future<bool> Function(List<PastedMedia> media)? onPastedMedia,
  }) : options = ValueNotifier(initialOptions),
       capabilities = switch (capabilities) {
         final given? => AttachCapabilityGate(given, selection: selection),
         null => null,
       },
       _captionText = host.createCaptionText() {
    caption = ComposerController(
      text: _captionText,
      focusNode: _CaptionFocusNode(),
      clipboard: clipboard,
      onPastedMedia: onPastedMedia,
    );
    AttachLog.log(
      AttachLog.caption,
      'created: inline content ${_captionText == null ? 'as text' : 'drawn'}',
    );
    caption.restore(initialCaption);
    selection.caption = caption.richText;
    editor?.onRefused ??= refused;
    editor?.onUnfinished ??= () =>
        host.interaction(const AttachInteraction.editNotFinished());
    editor?.onMotionLost ??= (loss) =>
        host.interaction(AttachInteraction.motionLost(loss));
    // Once the surface is there to say it on.
    if (editor case AttachEditor(lostEdits: final lost) when lost > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_$disposed) return;
        host.interaction(AttachInteraction.editsLost(items: lost));
      });
    }
    caption.focusNode.addListener(_captionFocus);
    caption.text.addListener(_captionChanged);
    selection.captionChanges.addListener(_sharedCaptionChanged);
    if (store case final store?) {
      unawaited(
        store.restore(initialOptions).then((restored) {
          if (!_$disposed) options.value = restored;
        }),
      );
    }
  }

  /// The open's selection.
  final AttachSelection selection;

  /// The sheet's policy (counter, haptics, menus).
  final AttachSheetPolicy policy;

  /// The sheet's host (schedule picker, external picker, interactions).
  final AttachSheetHost host;

  /// Called with the request when a send is accepted.
  final ValueChanged<SendRequest> onSend;

  /// Where the options are remembered; null for nowhere.
  final SendOptionStore? store;

  /// The open's editor, the host's to dispose; null for none.
  final AttachEditor? editor;

  /// The chat's rights over this open, when the host gave them: they narrow
  /// the selection's limits live, and the pages read them to draw a denied
  /// kind. Null for the host's limits alone.
  final AttachCapabilityGate? capabilities;

  /// Raises a refusal of [item] for [reason]: a kind the chat denies goes
  /// to the host's `onDenied` (once per guard window when [guarded]; a
  /// file attached on desktop is reported each time), any other refusal
  /// to [host] as an attach interaction.
  void refused(AttachItem item, AttachRefusal reason, {bool guarded = true}) {
    if (capabilities?.reportRefusal(item, reason, guarded: guarded) ?? false) {
      return;
    }
    host.interaction(AttachInteraction.refused(reason));
  }

  /// The caption's input, over the host's text controller when it gives
  /// one (`AttachSheetHost.createCaptionText`).
  late final ComposerController caption;
  final ComposerTextController? _captionText;
  int _loggedInline = 0;

  void _captionFocus() => AttachLog.log(
    AttachLog.caption,
    'focus ${caption.focusNode.hasFocus ? 'in' : 'out'} '
    '(soft keyboard ${caption.softKeyboard.value.name})',
  );

  // The field is the selection's shared caption: an edit here writes it,
  // and a change there (the viewer, a reorder handing the first item's
  // caption on) loads it here.
  var _syncingCaption = false;

  void _sharedCaptionChanged() {
    if (_syncingCaption || _$disposed) return;
    final shared = selection.caption;
    if (shared == caption.richText) return;
    _syncingCaption = true;
    try {
      caption.restore(shared);
    } finally {
      _syncingCaption = false;
    }
  }

  // Logs each change of the inline content the caption holds.
  void _captionChanged() {
    if (!_syncingCaption) {
      _syncingCaption = true;
      try {
        selection.caption = caption.richText;
      } finally {
        _syncingCaption = false;
      }
    }
    // Typed from the panel: no handle stays up over the caption.
    if (captionDock?.panelUp ?? false) caption.hideSelectionUi();
    final rich = caption.richText;
    final inline = rich.entities
        .where((e) => e.kind is EntityKind$InlineContent)
        .length;
    if (inline == _loggedInline) return;
    _loggedInline = inline;
    AttachLog.log(
      AttachLog.caption,
      'inline content: $inline in ${rich.plain.length} chars',
    );
  }

  /// The send options.
  final ValueNotifier<SendOptions> options;

  /// The request sent, once Send was accepted; null before.
  SendRequest? sent;

  /// The send origins of [sent]'s items, read as Send was accepted: the
  /// global rect of each one's thumbnail then on screen.
  Map<AttachItemId, Rect> sentOrigins = const {};

  /// The thumbnails this open's surfaces draw, read for [sentOrigins].
  @internal
  final AttachSendOrigins origins = AttachSendOrigins();

  /// Counts refused sends; the field shakes on each.
  final ValueNotifier<int> refusals = ValueNotifier(0);

  /// The selection header's behaviour: its state, and the selected-items
  /// preview's toggle (which the header, or the send button's count, calls
  /// by the policy's [AttachSheetPolicy.selectionHeader]).
  late final AttachSelectionHeaderController header =
      AttachSelectionHeaderController(
        selection: selection,
        style: policy.selectionHeader,
      );

  /// The dock under the sheet's caption bar, the host's; null with no
  /// panel.
  late final AttachCaptionDock? captionDock = _makeDock();
  bool _dockMade = false;
  AttachCaptionDock? _makeDock() {
    _dockMade = true;
    return host.createCaptionDock(caption);
  }

  /// A tap on the caption field: a field that lost its focus takes it back
  /// and asks for its keyboard (the dock then gives the panel's place back).
  void captionTapped() => fieldTapped(caption, captionDock);

  /// A tap on a caption [field] on [dock] (the sheet's, or the viewer's own
  /// over the same text).
  void fieldTapped(ComposerController field, AttachCaptionDock? dock) {
    AttachLog.log(
      AttachLog.caption,
      'tap (panel ${dock?.panelUp ?? false ? 'up' : 'down'}, focus '
      '${field.focusNode.hasFocus}, soft keyboard '
      '${field.softKeyboard.value.name})',
    );
    if (dock != null && dock.panelUp) {
      dock.onFieldTap();
      return;
    }
    // A tap asks for the keyboard: one held back (the panel closed away from
    // the field) is let go.
    field.setSoftKeyboard(SoftKeyboardMode.auto);
    if (!field.focusNode.hasFocus) field.requestFocus();
    field.requestKeyboard();
    dock?.onFieldTap();
  }

  int _previewHosts = 0;

  /// A page that shows the selected-items preview came ([present]) or went.
  void hostSelectionPreview({required bool present}) {
    _previewHosts += present ? 1 : -1;
    header.previewHosted = _previewHosts > 0;
  }

  bool _$disposed = false;

  /// Whether a send waits for the last edit to be finished.
  ValueListenable<bool> get isWaiting => _waiting;
  final ValueNotifier<bool> _waiting = ValueNotifier(false);

  /// The caption's limit in code points.
  int get captionLimit => selection.limits.captionLength;

  /// The caption length from which the counter shows; null for no counter.
  int? get counterFrom => switch (policy.panel.counterRemaining) {
    final remaining? => captionLimit - remaining,
    null => null,
  };

  /// Which options the current selection offers.
  SendOptionVisibility get visibility => SendOptionVisibility(
    items: selection.items,
    caption: caption.richText,
    options: options.value,
    policy: selection.policy,
    limits: selection.limits,
  );

  bool get _hasTimer => selection.items.any((item) => item.timer != null);

  /// The send menu's entries that show now, in the policy's order.
  List<AttachSendMenuItem> get sendMenu => [
    for (final item in policy.panel.sendMenu)
      if (switch (item) {
        AttachSendMenuItem.silent => true,
        AttachSendMenuItem.schedule || AttachSendMenuItem.whenOnline =>
          selection.limits.scheduleAllowed && !_hasTimer,
        AttachSendMenuItem.captionAbove => visibility.captionAbove,
        AttachSendMenuItem.highQuality => visibility.highQuality,
        AttachSendMenuItem.spoiler => visibility.spoiler,
      })
        item,
  ];

  /// The overflow menu's entries that show now, in the policy's groups and
  /// order; a group with none is left out.
  List<List<AttachOverflowItem>> get overflow => [
    for (final group in policy.panel.overflow)
      if (_shownOf(group) case final shown when shown.isNotEmpty) shown,
  ];

  List<AttachOverflowItem> _shownOf(List<AttachOverflowItem> group) {
    final shown = visibility;
    final some = selection.isNotEmpty;
    final AttachSelectionHeaderValue(:canOpenPreview, :previewing) =
        header.value;
    return [
      for (final item in group)
        if (switch (item) {
          AttachOverflowItem.preview => canOpenPreview && !previewing,
          AttachOverflowItem.openExternal => !some,
          AttachOverflowItem.sendAsFiles => some && shown.sendAsFile,
          AttachOverflowItem.withoutGrouping => shown.withoutGrouping,
          AttachOverflowItem.spoiler => some && shown.spoiler,
          AttachOverflowItem.quality => shown.highQuality,
          AttachOverflowItem.highQuality => some && !options.value.asFiles,
          AttachOverflowItem.captionAbove => shown.captionAbove,
        })
          item,
    ];
  }

  /// Whether every selected item is under a spoiler.
  bool get allSpoilered =>
      selection.isNotEmpty && selection.items.every((item) => item.spoiler);

  /// Sends with the options, changed by [change] for this send only. A
  /// caption over the limit is refused: the field shakes, the policy's
  /// haptic plays and the host hears an [AttachInteraction.captionTooLong].
  ///
  /// The send is refused the same way, the picker staying open with its
  /// selection and caption, while an item of a kind the chat denies is
  /// selected (the host's `onDenied`), and in one-send mode when the
  /// selection would go as more than one send
  /// ([AttachInteraction.oneSendRefused]). So is one with an edited item that
  /// would be over the size limit ([AttachRefusal.fileTooLarge]): it joined
  /// before the edit, or came with a draft. Nothing selected and no caption
  /// is no send: nothing happens (a viewer whose shown item was refused has
  /// already reported it), and the sheet never closes on an empty request.
  ///
  /// While an accepted edit is still becoming a file the press is held and
  /// goes on by itself once it has ([isWaiting]); a second press meanwhile is
  /// ignored. An edit that could not be made ends the wait without a send.
  /// Returns whether it was sent now.
  bool send([SendOptions Function(SendOptions options)? change]) {
    // One send per open: a second press (a spammed Send, the send menu
    // after Send) is ignored.
    if (_$disposed) return false;
    if (this.sent != null) return _pressed('alreadySent');
    if (_waiting.value) return _pressed('waiting');
    if (editor case final editor? when editor.isBusy) {
      _waiting.value = true;
      unawaited(
        editor.settled.then((finished) {
          if (_$disposed) return;
          _waiting.value = false;
          if (finished) send(change);
        }),
      );
      return _pressed('waiting');
    }
    final over = caption.length - captionLimit;
    if (over > 0) {
      _refuse();
      host.interaction(AttachInteraction.captionTooLong(over: over));
      return _pressed('captionTooLong');
    }
    if (selection.isEmpty && caption.richText.isEmpty) {
      return _pressed('empty');
    }
    if (capabilities?.refusesSend(selection.items) ?? false) {
      _refuse();
      return _pressed('denied');
    }
    if (_tooLarge case final item?) {
      _refuse();
      refused(item, AttachRefusal.fileTooLarge);
      return _pressed('tooLarge');
    }
    final sent = change == null ? options.value : change(options.value);
    final request = SendRequest(
      items: selection.itemsToSend,
      caption: caption.richText,
      options: sent,
    );
    if (selection.limits.oneSend && !_isOneUnit(request)) {
      _refuse();
      host.interaction(const AttachInteraction.oneSendRefused());
      return _pressed('oneSend');
    }
    if (store case final store?) unawaited(store.save(sent));
    this.sent = request;
    // Read before the sheet starts to close: the thumbnails are still
    // where the user saw them.
    sentOrigins = Map.unmodifiable(origins.originsOf(request.items));
    _pressed('accepted');
    onSend(request);
    return true;
  }

  // The first item over the limit. One is held against it as it joins, but its
  // edit or a file put in its place may be larger.
  AttachItem? get _tooLarge {
    final limit = selection.limits.fileSizeLimit;
    if (limit == null) return null;
    for (final item in selection.items) {
      if ((item.effectiveByteSize ?? 0) > limit) return item;
    }
    return null;
  }

  // Reports a press of Send that ended in [result]; answers whether it was
  // sent.
  bool _pressed(String result) {
    ChatDiagnostics.current.emit(
      ChatEventLevel.info,
      ChatEventCategory.attach,
      AttachSendOp.sendPressed,
      fields: () {
        final items = selection.items;
        return {
          'result': result,
          'items': items.length,
          'captures': items
              .where(
                (item) => switch (item.source) {
                  AttachSource$Captured() => true,
                  _ => false,
                },
              )
              .length,
        };
      },
    );
    return result == 'accepted';
  }

  void _refuse() {
    refusals.value++;
    _haptic(policy.panel.overLimitHaptic);
  }

  // Whether [request] plans to one send unit: one item, or one album. A
  // plan the planner rejects is left to the host, as outside one-send mode.
  bool _isOneUnit(SendRequest request) =>
      switch (planSend(request, selection.policy, selection.limits)) {
        SendPlan$Ready(:final sends) => sends.length <= 1,
        SendPlan$Rejected() => true,
      };

  /// Runs the send menu's [item].
  Future<void> runSendMenu(
    AttachSendMenuItem item,
    BuildContext context,
  ) async {
    switch (item) {
      case AttachSendMenuItem.silent:
        send((o) => o.copyWith(silent: true));
      case AttachSendMenuItem.schedule:
        final schedule = await host.pickSchedule(context);
        if (schedule != null) send((o) => o.copyWith(schedule: schedule));
      case AttachSendMenuItem.whenOnline:
        send((o) => o.copyWith(schedule: const SendSchedule.whenOnline()));
      case AttachSendMenuItem.captionAbove:
        _toggleCaptionAbove();
      case AttachSendMenuItem.highQuality:
        options.value = options.value.copyWith(
          highQuality: !options.value.highQuality,
        );
      case AttachSendMenuItem.spoiler:
        _toggleSpoilers();
    }
  }

  /// Runs the overflow menu's [item].
  void runOverflow(AttachOverflowItem item) {
    switch (item) {
      case AttachOverflowItem.preview:
        header.togglePreview();
      case AttachOverflowItem.openExternal:
        host.openExternalPicker();
      case AttachOverflowItem.sendAsFiles:
        send((o) => o.copyWith(asFiles: true));
      case AttachOverflowItem.withoutGrouping:
        send((o) => o.copyWith(grouped: false));
      case AttachOverflowItem.spoiler:
        _toggleSpoilers();
      case AttachOverflowItem.quality:
        options.value = options.value.copyWith(
          highQuality: !options.value.highQuality,
        );
        if (store case final store?) unawaited(store.save(options.value));
      case AttachOverflowItem.highQuality:
        send((o) => o.copyWith(highQuality: true));
      case AttachOverflowItem.captionAbove:
        _toggleCaptionAbove();
    }
  }

  void _toggleSpoilers() {
    final spoiler = !allSpoilered;
    for (final item in selection.items) {
      selection.update(item.id, (i) => i.copyWith(spoiler: spoiler));
    }
  }

  void _toggleCaptionAbove() => options.value = options.value.copyWith(
    captionAbove: !options.value.captionAbove,
  );

  static void _haptic(AttachHaptic haptic) {
    switch (haptic) {
      case AttachHaptic.none:
        return;
      case AttachHaptic.keyboardTap:
        ChromeCues.play(ChromeMoment.limitNudged);
      case AttachHaptic.error:
        ChromeCues.play(ChromeMoment.limitRefused);
    }
  }

  /// Releases the caption input.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    selection.captionChanges.removeListener(_sharedCaptionChanged);
    capabilities?.dispose();
    header.dispose();
    caption.focusNode.removeListener(_captionFocus);
    caption.text.removeListener(_captionChanged);
    if (_dockMade) captionDock?.dispose();
    caption.dispose();
    caption.focusNode.dispose();
    _captionText?.dispose();
    options.dispose();
    _waiting.dispose();
    refusals.dispose();
  }
}

/// The caption's focus node: it logs who takes focus away from it, with a
/// short stack, so a device log names the caller.
final class _CaptionFocusNode extends FocusNode {
  _CaptionFocusNode() : super(debugLabel: 'Caption');

  @override
  void unfocus({UnfocusDisposition disposition = UnfocusDisposition.scope}) {
    if (hasFocus) {
      AttachLog.log(
        AttachLog.focus,
        'caption unfocus (${disposition.name}) from:\n${_stack()}',
      );
    }
    super.unfocus(disposition: disposition);
  }

  // The first frames past this node, the framework's own left out.
  static String _stack() => StackTrace.current
      .toString()
      .split('\n')
      .skip(2)
      .where((line) => line.trim().isNotEmpty)
      .take(10)
      .join('\n');
}
