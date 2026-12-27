import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show RecordKind;

/// The recording's place in the composer: its button where the composer would
/// send, and its row and its preview where the text is.
final class ComposerRecordSlot {
  /// The place of what [skin] draws, a round video's picture drawn by
  /// [round].
  const ComposerRecordSlot({required this.skin, required this.round});

  /// The button and the row.
  final ChatRecordSkin skin;

  /// The picture of a round video.
  final ChatRecordRoundSkin round;

  static const ComposerPanelId _recording = ComposerPanelId('recording');
  static const ComposerPanelId _preview = ComposerPanelId('recordPreview');

  /// Tells that [over] may answer otherwise.
  Listenable get changes => Listenable.merge([skin.panel, skin.record]);

  /// [spec] with the recording in it. Its action [primaryId] records while
  /// [offered], as in an empty composer; a recording under way has the row
  /// and the button whatever the text does.
  ComposerSpec over(
    ComposerSpec spec, {
    required String primaryId,
    required bool offered,
    required RecordStrings strings,
  }) {
    final panel = skin.panel.value;
    if (panel == ChatRecordPanel.none && !offered) return spec;
    return ComposerSpec(
      // What is above the field waits with it.
      header: panel == ChatRecordPanel.none ? spec.header : null,
      panel: switch (panel) {
        ChatRecordPanel.none => spec.panel,
        ChatRecordPanel.recording => _recording,
        ChatRecordPanel.preview => _preview,
      },
      // What becomes of its focus and the keyboard is the record policy's.
      keepsField: true,
      actions: [
        for (final action in spec.actions)
          if (action.id == primaryId)
            _button(action, panel, strings)
          else if (panel == ChatRecordPanel.none)
            _beside(action)
          else
            action.copyWith(visible: false),
      ],
      enabled: spec.enabled,
      busy: spec.busy,
      messageLengthLimit: spec.messageLengthLimit,
      messageLengthCounterFrom: spec.messageLengthCounterFrom,
      linkPrompt: spec.linkPrompt,
      formatting: spec.formatting,
      backPriority: spec.backPriority,
      spellChecker: spec.spellChecker,
    );
  }

  // Without the voice right of the action it stands in for: the control
  // reports a denial itself, and a tap may still switch to the other kind.
  ActionDescriptor _button(
    ActionDescriptor action,
    ChatRecordPanel panel,
    RecordStrings strings,
  ) {
    final sends = panel == ChatRecordPanel.preview;
    final kind = skin.record.value.kind;
    return ActionDescriptor(
      id: action.id,
      icon: sends ? ChromeIconId.send : skin.style.circle.iconOf(kind),
      semanticLabel: switch (kind) {
        RecordKind.voice => strings.voiceKind,
        RecordKind.round => strings.roundKind,
      },
      placement: action.placement,
      primary: sends,
      showsPress: panel == ChatRecordPanel.none,
      onPointer: skin.record.onPointer,
      wrap: (context, button) => ChatRecordButton(skin: skin, child: button),
    );
  }

  // The first button of the row gives its place to the dot, and comes back as
  // the bin goes.
  ActionDescriptor _beside(ActionDescriptor action) =>
      action.placement == ActionPlacement.leading
      ? action.copyWith(
          wrap: (context, button) => ChatRecordLeading(
            skin: skin,
            child: action.wrap?.call(context, button) ?? button,
          ),
        )
      : action;

  /// The composer's text, which comes back in as the row has gone.
  Widget wrapField(BuildContext context, Widget field) =>
      ChatRecordField(skin: skin, child: field);

  /// Builds the row and the preview; null for a panel that is another's.
  Widget? panelOf(BuildContext context, ComposerPanelId panel) =>
      switch (panel) {
        _recording => ChatRecordRow(skin: skin),
        _preview => ListenableBuilder(
          listenable: round,
          builder: (context, _) => round.take == null
              ? ChatRecordPreview(skin: skin)
              : ChatRecordRoundPreview(skin: round),
        ),
        _ => null,
      };
}

/// Where a sent recording lands: on the control of its voice's row, on the
/// picture of its round video's.
abstract final class RecordLandings {
  static final Expando<MessageMediaPolicy> _$over = Expando('landings');

  /// [policy] with the landing places in its rows; the same one for the same
  /// one.
  static MessageMediaPolicy over(MessageMediaPolicy policy) =>
      _$over[policy] ??= policy.copyWith(rows: _rows(policy.rows));

  static MediaRowPolicy _rows(MediaRowPolicy rows) => rows.copyWith(
    voice: rows.voice.copyWith(
      slots: rows.voice.slots.copyWith(
        control: (context, data, stock) => _landing(
          context,
          data,
          stock,
          kind: SendFlightKind.voice,
          of: (slot) => slot.skin,
          color: data.fileRowColors?.disc,
        ),
      ),
    ),
    round: rows.round.copyWith(
      slots: rows.round.slots.copyWith(
        picture: (context, data, stock) => _landing(
          context,
          data,
          stock,
          kind: SendFlightKind.round,
          of: (slot) => slot.round,
        ),
      ),
    ),
  );

  static Widget _landing(
    BuildContext context,
    MediaCellData data,
    Widget stock, {
    required SendFlightKind kind,
    required RecordFlyer Function(ComposerRecordSlot slot) of,
    Color? color,
  }) => switch (ChatRecordScope.maybeOf(context)) {
    final slot? => ChatRecordLanding(
      flyer: of(slot),
      kind: kind,
      itemId: data.item.id,
      color: color,
      child: stock,
    ),
    null => stock,
  };
}
