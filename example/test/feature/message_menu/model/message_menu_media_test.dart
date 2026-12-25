/// The message menu on media: the per-item rows of a `MediaHitPart` under
/// the chat's protection, the media rows of a press beside the media (the
/// whole album, the first item or none, per platform), and Copy link on a
/// link preview card.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_media.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        MessageMenuEntry,
        MessageMenuInlineHit,
        MessageMenuPoint,
        MessageMenuPolicy;
import 'package:content_model/content_model.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../../../support/chat_actions_rig.dart';
import '../../../support/menu_surfaces.dart';
import '../../../support/test_l10n.dart';

ChatMessageMenuRequest _onPart(Object part) => ChatMessageMenuRequest(
  messageId: 3,
  slotGlobal: const Rect.fromLTWH(0, 0, 300, 200),
  tapGlobal: const Offset(20, 20),
  inlineHit: ChatInlineHit.bodyPart(
    messageId: 3,
    partId: part,
    role: ChatBodyPartRole.menu,
    rect: const Rect.fromLTWH(0, 0, 300, 200),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final photo = MediaItem(
    id: const MediaItemId('3.0'),
    descriptor: BundledPhotos.harbour.descriptor,
  );
  final file = MediaItem(
    id: const MediaItemId('3.1'),
    descriptor: BundledPhotos.meadow.descriptor,
    kind: MediaItemKind.file,
  );

  List<String> idsOf(List<ChatMessageMenuItem> rows) => [
    for (final row in rows)
      if (row case ChatMessageMenuAction(:final id)) id,
  ];
  List<String> labelsOf(List<ChatMessageMenuItem> rows) => [
    for (final row in rows)
      if (row case ChatMessageMenuAction(:final label)) label,
  ];

  test('the item a request is on is its part\'s', () {
    final items = [photo, file];

    expect(
      MessageMenuMediaRows.itemOf(
        _onPart(MediaHitPart(file.id, part: MediaPart.options)),
        items,
      ),
      file,
    );
    expect(
      MessageMenuMediaRows.itemOf(
        _onPart(const LinkPreviewHitPart(3, zone: LinkPreviewZone.body)),
        items,
      ),
      isNull,
    );
  });

  group('a press beside the media', () {
    const beside = ChatMessageMenuRequest(
      messageId: 3,
      slotGlobal: Rect.fromLTWH(0, 0, 300, 200),
      tapGlobal: Offset(20, 190),
    );
    final second = MediaItem(
      id: const MediaItemId('3.2'),
      descriptor: BundledPhotos.meadow.descriptor,
    );

    test('on Android it reaches the whole album, with its save entry '
        'alone', () {
      final targets = MessageMenuMediaRows.targetsOf(beside, [
        photo,
        second,
      ], reach: const AppPlatformPolicy.android().mediaMenuReach);
      expect(targets, [photo, second]);
      final rows = MessageMenuMediaRows.rowsForTargets(
        targets,
        (item) => MediaItemAction.allowedItemActions(
          item,
          protection: const ChatProtection(),
          messageProtected: false,
        ),
        l10n: TestL10n.en,
        saveEntry: ChatSaveEntries.android.photo,
      );
      expect(idsOf(rows), [MessageMenuMediaRows.saveId]);
      expect(labelsOf(rows), ['Save to Gallery']);
    });

    test('on iOS it reaches the first item, with its own rows', () {
      final targets = MessageMenuMediaRows.targetsOf(beside, [
        photo,
        second,
      ], reach: const AppPlatformPolicy.iOS().mediaMenuReach);
      expect(targets, [photo]);
    });

    test('a single item is reached on a phone; on desktop only a press on '
        'the item reaches it', () {
      for (final platform in [
        const AppPlatformPolicy.android(),
        const AppPlatformPolicy.iOS(),
      ]) {
        expect(
          MessageMenuMediaRows.targetsOf(beside, [
            photo,
          ], reach: platform.mediaMenuReach),
          [photo],
        );
      }
      expect(
        MessageMenuMediaRows.targetsOf(beside, [
          photo,
        ], reach: const AppPlatformPolicy.desktop().mediaMenuReach),
        isEmpty,
      );
      expect(
        MessageMenuMediaRows.targetsOf(
          _onPart(MediaHitPart(second.id, part: MediaPart.content)),
          [photo, second],
          reach: const AppPlatformPolicy.desktop().mediaMenuReach,
        ),
        [second],
      );
    });

    test('protection takes the album rows away', () {
      final rows = MessageMenuMediaRows.rowsForTargets(
        [photo, second],
        (item) => MediaItemAction.allowedItemActions(
          item,
          protection: const ChatProtection(),
          messageProtected: true,
        ),
        l10n: TestL10n.en,
      );
      expect(rows, isEmpty);
    });
  });

  test('rows follow the kind and what protection allows, the save entry '
      'first in place of the save actions', () {
    Set<MediaItemAction> allowedOf(MediaItem item, {bool protect = false}) =>
        MediaItemAction.allowedItemActions(
          item,
          protection: const ChatProtection(),
          messageProtected: protect,
        );
    final open = MessageMenuMediaRows.rowsForTargets(
      [photo],
      allowedOf,
      l10n: TestL10n.en,
      saveEntry: ChatSaveEntries.iOS.photo,
    );
    expect(idsOf(open), [
      MessageMenuMediaRows.saveId,
      for (final action in [
        MediaItemAction.showInFolder,
        MediaItemAction.copyImage,
        MediaItemAction.share,
      ])
        MessageMenuMediaRows.idOf(action),
    ]);
    expect(labelsOf(open).first, 'Save Image');

    final noSaver = MessageMenuMediaRows.rowsForTargets(
      [photo],
      allowedOf,
      l10n: TestL10n.en,
    );
    expect(idsOf(noSaver), isNot(contains(MessageMenuMediaRows.saveId)));

    final protectedRows = MessageMenuMediaRows.rowsForTargets(
      [file],
      (item) => allowedOf(item, protect: true),
      l10n: TestL10n.en,
    );
    expect(protectedRows, isEmpty);

    for (final action in MediaItemAction.values) {
      expect(
        MessageMenuMediaRows.actionOf(MessageMenuMediaRows.idOf(action)),
        action,
      );
    }
    expect(MessageMenuMediaRows.actionOf(MessageMenuActionId.copy), isNull);
    expect(MessageMenuMediaRows.actionOf(MessageMenuMediaRows.saveId), isNull);
  });

  group('a file\'s rows follow the platform\'s table', () {
    final all = MediaItemAction.values.toSet();
    Set<MediaItemAction> rowsOn(
      AppPlatformPolicy policy, {
      MediaItem? item,
      bool canShare = true,
      bool canReveal = true,
    }) =>
        MessageMenuMediaRows.offeredOf(
          item ?? file,
          all,
          fileRows: policy.fileRowActions,
          canShare: canShare,
          canReveal: canReveal,
        ).difference(const {
          MediaItemAction.saveToGallery,
          MediaItemAction.saveToDownloads,
          MediaItemAction.saveAs,
        });

    test('Android shares it', () {
      expect(rowsOn(const AppPlatformPolicy.android()), {
        MediaItemAction.share,
      });
      expect(
        rowsOn(const AppPlatformPolicy.android(), canShare: false),
        isEmpty,
      );
    });

    test('iOS and the web offer none beside the save entry', () {
      expect(rowsOn(const AppPlatformPolicy.iOS()), isEmpty);
      expect(rowsOn(const AppPlatformPolicy.web()), isEmpty);
    });

    test('a desktop shows it in its folder once saved, and copies its '
        'name', () {
      expect(rowsOn(const AppPlatformPolicy.desktop()), {
        MediaItemAction.showInFolder,
        MediaItemAction.copyFileName,
      });
      expect(rowsOn(const AppPlatformPolicy.desktop(), canReveal: false), {
        MediaItemAction.copyFileName,
      });
    });

    test('the save actions always stay, and a picture keeps its rows', () {
      for (final policy in const [
        AppPlatformPolicy.android(),
        AppPlatformPolicy.iOS(),
        AppPlatformPolicy.desktop(),
        AppPlatformPolicy.web(),
      ]) {
        expect(
          MessageMenuMediaRows.offeredOf(
            file,
            all,
            fileRows: policy.fileRowActions,
            canShare: false,
            canReveal: false,
          ),
          containsAll(const [
            MediaItemAction.saveToGallery,
            MediaItemAction.saveToDownloads,
            MediaItemAction.saveAs,
          ]),
        );
        expect(
          MessageMenuMediaRows.offeredOf(
            photo,
            all,
            fileRows: policy.fileRowActions,
            canShare: false,
            canReveal: false,
          ),
          all,
        );
      }
    });
  });

  test('an item inside a link preview card is reached by its part', () {
    final card = MediaItem(
      id: const MediaItemId.linkPreviewOf(
        '3',
        slot: LinkPreviewMediaSlot.photo,
      ),
      descriptor: BundledPhotos.meadow.descriptor,
      kind: MediaItemKind.photo,
    );
    expect(
      MessageMenuMediaRows.targetsOf(
        _onPart(MediaHitPart(card.id, part: MediaPart.content)),
        [photo],
        card: card,
        reach: const AppPlatformPolicy.android().mediaMenuReach,
      ),
      [card],
    );
    // A press beside the media reaches the attachments, not the card.
    expect(
      MessageMenuMediaRows.targetsOf(
        const ChatMessageMenuRequest(
          messageId: 3,
          slotGlobal: Rect.fromLTWH(0, 0, 300, 200),
          tapGlobal: Offset(20, 190),
        ),
        [photo],
        card: card,
        reach: const AppPlatformPolicy.android().mediaMenuReach,
      ),
      [photo],
    );
  });

  test('a menu on a link preview card offers Copy link, which protection '
      'leaves in place; the options of an item are no link', () {
    final source = GeneratedChatDataSource(messageCount: 3);
    addTearDown(source.dispose);
    final menu = MessageMenuSession(
      dataSource: source,
      actions: ChatActionsRig(
        source,
        initial: const ChatCapabilities(
          protection: ChatProtection(copy: false),
        ),
      ).actions,
      onOutcome: (_) {},
      surfaces: MenuSurfaces(),
    );
    const android = MessageMenuPolicy.android();

    final onCard = menu.queryOf(
      _onPart(const LinkPreviewHitPart(3, zone: LinkPreviewZone.body)),
    );
    expect(onCard.hit, MessageMenuInlineHit.link);
    expect(onCard.point, MessageMenuPoint.bubble);
    final entries = android.answer(onCard).entries;
    expect(entries, contains(MessageMenuEntry.copyLink));
    expect(entries, isNot(contains(MessageMenuEntry.copy)));

    final onOptions = menu.queryOf(
      _onPart(MediaHitPart(photo.id, part: MediaPart.options)),
    );
    expect(onOptions.hit, MessageMenuInlineHit.none);
    expect(onOptions.point, MessageMenuPoint.options);
    expect(
      android.answer(onOptions).entries,
      isNot(contains(MessageMenuEntry.copyLink)),
    );
  });
}
