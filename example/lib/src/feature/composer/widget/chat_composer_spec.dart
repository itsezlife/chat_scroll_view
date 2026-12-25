import 'package:chat_capabilities/chat_capabilities.dart' show CapabilityAction;
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/foundation.dart';

/// The ids of the composer's actions, so a test and a golden name the same
/// ones.
abstract final class ChatComposerActions {
  /// The panel's toggle: the page's icon in every state, or the keyboard's
  /// while a panel that replaces the keyboard is up.
  static const String panel = 'panel';

  /// Attach.
  static const String attach = 'attach';

  /// Another file for the message being edited, where attach stands.
  static const String replaceMedia = 'replaceMedia';

  /// The one action of the end slot: voice for an empty composer, send for
  /// text, confirm for an edit.
  static const String primary = 'primary';
}

/// The picture of an edited message's [item] for the composer's bar, which
/// [onEdit] edits as [label] says; null for an item without one.
typedef ChatEditPictureBuilder =
    ComposerEditMedia? Function(
      MediaItem item, {
      required String label,
      VoidCallback? onEdit,
    });

/// The composer's description of the moment.
abstract final class ChatComposerSpec {
  /// Builds the composer's description of the moment from the chat's state.
  ///
  /// Rebuilt by the host whenever the text, the edit, the busy flag or the
  /// panel changes; the composer view holds no mode of its own.
  ///
  /// The panel's toggle sits where the platform's panel is reached from: first
  /// at the start edge where the panel replaces the keyboard, and at the end
  /// edge, under the popup that anchors to it, where the panel is a popup or a
  /// dock ([panelPlacement]). Attach takes the other edge.
  ///
  /// While a message is edited [mediaEdit] says what of its media may change:
  /// [onEditMedia] opens it in the editor, [onReplaceMedia] brings another file.
  /// Where the panel replaces the keyboard both stand on the edit's strip, in
  /// place of its lines; where attach is at the start edge the replacement takes
  /// attach's place and a press on the strip opens the editor.
  ///
  /// With an [editBar] the strip is a bar instead: [editPicture] draws the media
  /// on it, whose press edits, a press elsewhere goes to the message by
  /// [onOpenMessage], and [onEditMenu] opens the menu of what may be done to it.
  ///
  /// [deniedForms] are the composer's (the platform's by default): where they
  /// dim the emoji toggle with a locked field, the toggle carries the text
  /// right.
  static ComposerSpec of({
    required ChromeStrings strings,
    required ChatEditStrings editStrings,
    required ChatEditTarget? editing,
    required bool hasText,
    required bool busy,
    required int? messageLengthLimit,
    required bool panelReplacesKeyboard,
    required bool panelDocked,
    required ActionPlacement panelPlacement,
    required ActionWrap? wrapPanelToggle,
    required ChromeIconId pageIcon,
    required VoidCallback onTogglePanel,
    required VoidCallback onSubmit,
    required VoidCallback onAttach,
    required VoidCallback onVoice,
    required VoidCallback onCancelEdit,
    ChatMediaEditOffer? mediaEdit,
    VoidCallback? onEditMedia,
    VoidCallback? onReplaceMedia,
    ComposerEditBarStyle? editBar,
    ChatEditPictureBuilder? editPicture,
    ComposerEditMenu? onEditMenu,
    ValueChanged<int>? onOpenMessage,
    ComposerHeader? suggestions,
    ComposerHeader? linkPreview,
    ComposerLinkPrompt? linkPrompt,
    ComposerBackPriority? backPriority,
    ComposerDeniedForms? deniedForms,
  }) {
    final forms =
        deniedForms ??
        ComposerDeniedForms.forPlatform(defaultTargetPlatform, isWeb: kIsWeb);
    final composer = strings.composer;
    final isEditing = editing != null;
    // Where the panel is at the end (a desktop), attach takes the start edge,
    // before the field: attach, field, panel, send. Where the panel is first (a
    // phone) attach stays with the voice and send actions at the end.
    final attachPlacement = switch (panelPlacement) {
      ActionPlacement.trailing => ActionPlacement.leading,
      ActionPlacement.leading => ActionPlacement.trailing,
    };
    final media = _MediaEntries(
      mediaEdit ?? const ChatMediaEditOffer(),
      strings: editStrings,
      onEdit: onEditMedia,
      onReplace: onReplaceMedia,
      inField: attachPlacement == ActionPlacement.leading,
    );
    return ComposerSpec(
      // A suggestion panel is open only while a token is, so it takes the strip
      // from an edit or a preview for that while; otherwise the edit outranks
      // the preview.
      header:
          suggestions ??
          ComposerHeader.prioritised([
            if (isEditing && editBar != null)
              ComposerHeader.edit(
                style: editBar,
                preview: editing.preview,
                onDismiss: onCancelEdit,
                onOpen: onOpenMessage == null
                    ? null
                    : () => onOpenMessage(editing.id),
                onMenu: (mediaEdit?.hides ?? false) ? onEditMenu : null,
                media: switch (mediaEdit?.item) {
                  final item? => editPicture?.call(
                    item,
                    label: media.editLabel,
                    onEdit: media.onEdit,
                  ),
                  null => null,
                },
                timeLeft: mediaEdit?.timeLeft,
              )
            else if (isEditing)
              ComposerHeader.edit(
                preview: media.hint ?? editing.preview,
                onDismiss: onCancelEdit,
                onOpen: media.onOpen,
                actions: media.actions,
                timeLeft: mediaEdit?.timeLeft,
              ),
            linkPreview,
          ]),
      busy: busy,
      messageLengthLimit: messageLengthLimit,
      // The chat offers every item; lists are the second field's (the chat's
      // text controller keeps them off, and the menu leaves them out then).
      formatting: ComposerFormattingOption.all,
      linkPrompt: linkPrompt,
      backPriority: backPriority,
      actions: [
        ActionDescriptor(
          id: ChatComposerActions.panel,
          icon: panelReplacesKeyboard ? ChromeIconId.keyboard : pageIcon,
          semanticLabel: panelReplacesKeyboard
              ? composer.showKeyboardAction
              : composer.showPanelAction,
          placement: panelPlacement,
          active: panelDocked,
          wrap: wrapPanelToggle,
          // Where plain text denied dims the emoji toggle with the field (the
          // Android form), the toggle is the text right; not while it shows
          // the keyboard, which the locked field does not take.
          capability: forms.textDeniedDimsEmoji && !panelReplacesKeyboard
              ? CapabilityAction.sendText
              : null,
          onTap: onTogglePanel,
        ),
        ActionDescriptor(
          id: ChatComposerActions.attach,
          icon: ChromeIconId.attach,
          semanticLabel: composer.attachAction,
          placement: attachPlacement,
          visible: !isEditing,
          // Its picker sends: held during slow mode where the platform holds it.
          heldBySlowMode: true,
          onTap: onAttach,
        ),
        if (isEditing)
          if (media.fieldAction case (:final icon, :final label, :final onTap))
            ActionDescriptor(
              id: ChatComposerActions.replaceMedia,
              icon: icon,
              semanticLabel: label,
              placement: attachPlacement,
              active: true,
              onTap: onTap,
            ),
        switch (editing) {
          // An edit confirms, never records: a caption may be emptied, text
          // alone may not, and the emptied text's confirm is inert.
          final editing? => ActionDescriptor(
            id: ChatComposerActions.primary,
            icon: ChromeIconId.confirm,
            semanticLabel: composer.confirmEditAction,
            primary: editing.caption || hasText,
            onTap: editing.caption || hasText ? onSubmit : null,
          ),
          null => ActionDescriptor(
            id: ChatComposerActions.primary,
            icon: hasText ? ChromeIconId.send : ChromeIconId.voice,
            semanticLabel: hasText
                ? composer.sendAction
                : composer.recordVoiceAction,
            primary: hasText,
            // The voice button is the chat's voice right: dimmed and reporting
            // where the chat denies it.
            capability: hasText ? null : CapabilityAction.sendVoice,
            onTap: hasText ? onSubmit : onVoice,
          ),
        },
      ],
    );
  }
}

/// The media entries of an edit, as the strip and the input row show them.
final class _MediaEntries {
  _MediaEntries(
    this.offer, {
    required this.inField,
    required ChatEditStrings strings,
    VoidCallback? onEdit,
    VoidCallback? onReplace,
  }) : _strings = strings,
       onEdit = offer.edits ? onEdit : null,
       _replace = offer.replaces ? onReplace : null;

  final ChatEditStrings _strings;

  final ChatMediaEditOffer offer;

  /// Whether the replacement stands in the input row, not on the strip.
  final bool inField;

  /// Opens the media in the editor, where it may be edited.
  final VoidCallback? onEdit;
  final VoidCallback? _replace;

  /// What [onEdit] does, in words.
  String get editLabel => switch (offer.holds) {
    final kind? => _strings.edit(kind),
    null => '',
  };

  bool get _addsToText => !inField && offer.holds == null && _replace != null;

  /// What a press on the strip's lines does, or null for nothing.
  VoidCallback? get onOpen => _addsToText
      ? _replace
      : inField
      ? onEdit
      : null;

  /// The words of [onOpen], in place of the message's own.
  String? get hint => switch (offer.holds) {
    _ when onOpen == null => null,
    final kind? => _strings.editHint(kind),
    null => _strings.addMediaHint,
  };

  /// The strip's buttons.
  List<ComposerHeaderAction> get actions => [
    if (offer.holds case final kind? when !inField) ...[
      if (onEdit case final onTap?)
        ComposerHeaderAction(
          icon: ChromeIconId.edit,
          label: _strings.edit(kind),
          onTap: onTap,
        ),
      if (_replace case final onTap?)
        ComposerHeaderAction(
          icon: ChromeIconId.image,
          label: _strings.replace(kind),
          onTap: onTap,
        ),
    ],
  ];

  /// The input row's button.
  ({ChromeIconId icon, String label, VoidCallback onTap})? get fieldAction =>
      switch ((_replace, offer.holds)) {
        (final onTap?, final kind?) when inField => (
          icon: ChromeIconId.image,
          label: _strings.replace(kind),
          onTap: onTap,
        ),
        (final onTap?, null) when inField => (
          icon: ChromeIconId.addPhoto,
          label: _strings.addMedia,
          onTap: onTap,
        ),
        _ => null,
      };
}
