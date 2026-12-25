/// Where the composer puts its actions for each way of reaching the panel.
///
/// **Seam:** [ChatComposerSpec.of], observed through the placement of each
/// action in the spec it returns.
library;

import 'package:chat_capabilities/chat_capabilities.dart'
    show CapabilityAction, MediaKind;
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart'
    show ContentDescriptor, ContentKey, MediaItem, MediaItemId, MediaItemKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_l10n.dart';

ComposerSpec _spec({
  required ActionPlacement panelPlacement,
  ComposerDeniedForms deniedForms = ComposerDeniedForms.android,
  bool panelReplacesKeyboard = false,
  ChatEditTarget? editing,
  bool hasText = false,
  VoidCallback? onSubmit,
  VoidCallback? onVoice,
  ChatMediaEditOffer? mediaEdit,
  VoidCallback? onEditMedia,
  VoidCallback? onReplaceMedia,
  ComposerEditBarStyle? editBar,
  ChatEditPictureBuilder? editPicture,
  ComposerEditMenu? onEditMenu,
  ValueChanged<int>? onOpenMessage,
}) => ChatComposerSpec.of(
  editStrings: ChatEditStrings.of(TestL10n.ru),
  deniedForms: deniedForms,
  strings: ChromeStringsPresets.english,
  editing: editing,
  hasText: hasText,
  busy: false,
  messageLengthLimit: 4096,
  panelReplacesKeyboard: panelReplacesKeyboard,
  panelDocked: false,
  panelPlacement: panelPlacement,
  wrapPanelToggle: null,
  pageIcon: ChromeIconId.emoji,
  onTogglePanel: () {},
  onSubmit: onSubmit ?? () {},
  onAttach: () {},
  onVoice: onVoice ?? () {},
  onCancelEdit: () {},
  mediaEdit: mediaEdit,
  onEditMedia: onEditMedia,
  onReplaceMedia: onReplaceMedia,
  editBar: editBar,
  editPicture: editPicture,
  onEditMenu: onEditMenu,
  onOpenMessage: onOpenMessage,
);

ActionPlacement _placementOf(ComposerSpec spec, String id) =>
    spec.actions.firstWhere((action) => action.id == id).placement;

void main() {
  test('the spec carries the host\'s message length limit', () {
    expect(
      _spec(panelPlacement: ActionPlacement.leading).messageLengthLimit,
      4096,
    );
  });

  group('where the panel is a popup or a dock (a desktop)', () {
    final spec = _spec(panelPlacement: ActionPlacement.trailing);

    test('attach is at the start edge, before the field', () {
      expect(
        _placementOf(spec, ChatComposerActions.attach),
        ActionPlacement.leading,
      );
    });

    test('the panel toggle and the primary action are at the end', () {
      expect(
        _placementOf(spec, ChatComposerActions.panel),
        ActionPlacement.trailing,
      );
      expect(
        _placementOf(spec, ChatComposerActions.primary),
        ActionPlacement.trailing,
      );
    });
  });

  group('where the panel replaces the keyboard (a phone)', () {
    final spec = _spec(panelPlacement: ActionPlacement.leading);

    test('the panel toggle is first and attach stays at the end', () {
      expect(
        _placementOf(spec, ChatComposerActions.panel),
        ActionPlacement.leading,
      );
      expect(
        _placementOf(spec, ChatComposerActions.attach),
        ActionPlacement.trailing,
      );
    });
  });

  group('the emoji toggle and plain text denied', () {
    CapabilityAction? capabilityOf(ComposerSpec spec) => spec.actions
        .firstWhere((action) => action.id == ChatComposerActions.panel)
        .capability;

    test('carries sendText where the forms dim it with the field', () {
      expect(
        capabilityOf(_spec(panelPlacement: ActionPlacement.leading)),
        CapabilityAction.sendText,
      );
    });

    test('carries none where they do not, or while it shows the keyboard', () {
      expect(
        capabilityOf(
          _spec(
            panelPlacement: ActionPlacement.leading,
            deniedForms: ComposerDeniedForms.ios,
          ),
        ),
        isNull,
      );
      expect(
        capabilityOf(
          _spec(
            panelPlacement: ActionPlacement.leading,
            panelReplacesKeyboard: true,
          ),
        ),
        isNull,
      );
    });
  });

  group('while editing', () {
    ActionDescriptor primary(ComposerSpec spec) => spec.actions.firstWhere(
      (action) => action.id == ChatComposerActions.primary,
    );

    test('an emptied caption is confirmed: the primary saves it', () {
      var saved = 0;
      var voice = 0;
      final spec = _spec(
        panelPlacement: ActionPlacement.leading,
        editing: const ChatEditTarget(id: 7, preview: 'cat', caption: true),
        onSubmit: () => saved++,
        onVoice: () => voice++,
      );
      final action = primary(spec);
      expect(action.icon, ChromeIconId.confirm);
      expect(action.primary, isTrue);
      action.onTap!();
      expect((saved, voice), (1, 0));
    });

    test('emptied text is inert: no save, never the voice action', () {
      var saved = 0;
      var voice = 0;
      final spec = _spec(
        panelPlacement: ActionPlacement.leading,
        editing: const ChatEditTarget(id: 7, preview: 'hello'),
        onSubmit: () => saved++,
        onVoice: () => voice++,
      );
      final action = primary(spec);
      expect(action.icon, ChromeIconId.confirm);
      expect(action.capability, isNull);
      expect(action.isTappable, isFalse);
      action.onTap?.call();
      expect((saved, voice), (0, 0));
    });
  });

  group('the media of an edit', () {
    final words = ChatEditStrings.of(TestL10n.ru);
    const target = ChatEditTarget(id: 1, preview: 'hello', caption: true);
    const photo = ChatMediaEditOffer(
      holds: MediaKind.photo,
      replaces: true,
      edits: true,
    );

    // What each press does: 'edit' or 'replace', by its label.
    (Map<String, String> strip, String? open, String? field) entries(
      ActionPlacement panel,
      ChatMediaEditOffer? offer,
    ) {
      String? pressed;
      final spec = _spec(
        panelPlacement: panel,
        editing: target,
        mediaEdit: offer,
        onEditMedia: () => pressed = 'edit',
        onReplaceMedia: () => pressed = 'replace',
      );
      String? press(VoidCallback? onTap) {
        pressed = null;
        onTap?.call();
        return pressed;
      }

      final header = spec.header! as ComposerHeader$Edit;
      final field = spec.actions
          .where((action) => action.id == ChatComposerActions.replaceMedia)
          .firstOrNull;
      if (field != null) expect(field.placement, ActionPlacement.leading);
      return (
        {
          for (final action in header.actions)
            action.label: press(action.onTap)!,
        },
        press(header.onOpen),
        press(field?.onTap),
      );
    }

    test('on a phone stand on the strip', () {
      const phone = ActionPlacement.leading;
      final (strip, open, field) = entries(phone, photo);
      expect(strip, {
        words.edit(MediaKind.photo): 'edit',
        words.replace(MediaKind.photo): 'replace',
      });
      expect((open, field), (null, null));

      final (none, joins, _) = entries(
        phone,
        const ChatMediaEditOffer(replaces: true),
      );
      expect(none, isEmpty);
      expect(joins, 'replace', reason: 'the strip of a text brings media');
    });

    test("on a desktop take attach's place and the strip's press", () {
      const desktop = ActionPlacement.trailing;
      final (strip, open, field) = entries(desktop, photo);
      expect(strip, isEmpty);
      expect((open, field), ('edit', 'replace'));
      final (_, joins, added) = entries(
        desktop,
        const ChatMediaEditOffer(replaces: true),
      );
      expect((joins, added), (null, 'replace'));
    });

    group('on a bar', () {
      final item = MediaItem(
        id: const MediaItemId('a'),
        kind: MediaItemKind.photo,
        descriptor: const ContentDescriptor(key: ContentKey.document('a')),
      );
      ComposerHeader$Edit barOf(ChatMediaEditOffer? offer, List<String> log) =>
          _spec(
                panelPlacement: ActionPlacement.trailing,
                editing: target,
                mediaEdit: offer,
                onEditMedia: () => log.add('edit'),
                onReplaceMedia: () => log.add('replace'),
                editBar: ComposerEditBarStyle.$Desktop,
                onOpenMessage: (id) => log.add('open $id'),
                onEditMenu: (_) => log.add('menu'),
                editPicture: (item, {required label, onEdit}) =>
                    ComposerEditMedia(
                      label: label,
                      onEdit: onEdit,
                      builder: (_) => const SizedBox(),
                    ),
              ).header!
              as ComposerHeader$Edit;

      test(
        'the picture edits, the bar goes to the message, the menu hides',
        () {
          final log = <String>[];
          final bar = barOf(
            ChatMediaEditOffer(
              holds: MediaKind.photo,
              edits: true,
              hides: true,
              item: item,
            ),
            log,
          );
          expect(bar.preview, 'hello', reason: "the message's own words");
          expect(bar.media!.label, words.edit(MediaKind.photo));
          bar.media!.onEdit!();
          bar.onOpen!();
          bar.onMenu!(Offset.zero);
          expect(log, ['edit', 'open 1', 'menu']);
        },
      );

      test('has no button or menu where nothing may change', () {
        final log = <String>[];
        final bar = barOf(
          ChatMediaEditOffer(holds: MediaKind.photo, item: item),
          log,
        );
        expect(bar.media!.onEdit, isNull);
        expect(bar.onMenu, isNull);
        final text = barOf(const ChatMediaEditOffer(), log);
        expect(text.media, isNull);
        text.onOpen!();
        expect(log, ['open 1']);
      });
    });

    test('are absent where nothing may change', () {
      for (final panel in [ActionPlacement.leading, ActionPlacement.trailing]) {
        for (final offer in [
          null,
          const ChatMediaEditOffer(holds: MediaKind.photo),
        ]) {
          final (strip, open, field) = entries(panel, offer);
          expect(strip, isEmpty);
          expect((open, field), (null, null));
        }
      }
    });
  });
}
