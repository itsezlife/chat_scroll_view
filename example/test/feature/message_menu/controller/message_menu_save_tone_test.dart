/// "Save for notifications" in the menu of a message: where it is offered,
/// what it saves and what it says.
///
/// **Seam:** `MessageMenuSession` over the chat's real commands and the fake
/// tone catalogue.
library;

import 'dart:typed_data';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_action_id.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/message_tones.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/chat_actions_rig.dart';
import '../../../support/menu_surfaces.dart';

const _android = MessageMenuPolicy.android();

MediaItem _item(
  int message, {
  MediaItemKind kind = MediaItemKind.audio,
  Duration length = const Duration(seconds: 2),
  int? bytes = 4,
  MediaLifetime lifetime = MediaLifetime.none,
}) => MediaItem(
  id: MediaItemId('$message.0'),
  kind: kind,
  lifetime: lifetime,
  descriptor: ContentDescriptor(
    key: ContentKey.document('sound-$message'),
    mediaForm: MediaForm.unknown,
    byteSize: bytes,
    duration: length,
    fileName: kind == MediaItemKind.audio ? 'bell.mp3' : null,
    mimeType: kind == MediaItemKind.audio ? 'audio/mpeg' : null,
  ),
);

final class _Source extends ChatDataSource {
  _Source(Map<int, List<MediaItem>> media) {
    upsertMessages([
      for (final MapEntry(key: id, value: items) in media.entries)
        ChatMessage$User(
          id: id,
          sender: 'Ada',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          content: '',
          hasMedia: true,
          media: items,
        ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeToneCatalog tones;
  late Map<ContentKey, Uint8List> files;
  late List<ChatActionOutcome> outcomes;
  late MessageMenuSession menu;

  void open(
    Map<int, List<MediaItem>> media, {
    ToneRules rules = ToneRules.android,
  }) {
    final source = _Source(media);
    addTearDown(source.dispose);
    tones = FakeToneCatalog(rules: rules);
    files = {
      for (final item in media.values.expand((items) => items))
        item.descriptor.key: Uint8List(4),
    };
    outcomes = [];
    menu = MessageMenuSession(
      dataSource: source,
      actions: ChatActionsRig(
        source,
        tones: MessageTones(
          tones: tones,
          read: (key) async => files[key],
          voiceName: () => 'Voice message',
          idOf: (file) => NoticeToneId('of ${file.name}'),
        ),
      ).actions,
      onOutcome: outcomes.add,
      surfaces: MenuSurfaces(),
    );
  }

  ChatMessageMenuRequest press(int id) => ChatMessageMenuRequest(
    messageId: id,
    slotGlobal: const Rect.fromLTWH(0, 100, 400, 80),
    tapGlobal: const Offset(300, 130),
  );

  bool offers(int id) => menu
      .offerOf(press(id), _android)!
      .entries
      .contains(MessageMenuEntry.saveTone);

  test('is offered on a short voice or audio file, and on nothing that can be '
      'no tone', () {
    open({
      1: [_item(1)],
      2: [_item(2, kind: MediaItemKind.voice)],
      3: [_item(3, length: const Duration(minutes: 3))],
      4: [_item(4, bytes: null)],
      5: [_item(5, lifetime: MediaLifetime.once)],
      6: [_item(6), _item(7)],
    });

    expect(
      {for (var id = 1; id <= 6; id++) id: offers(id)},
      {1: true, 2: true, 3: false, 4: false, 5: false, 6: false},
    );
  });

  test('saves the file by its name and says so', () async {
    open({
      1: [_item(1)],
    });
    final offer = menu.offerOf(press(1), _android)!;
    await menu.run(
      offer,
      const ChatMessageMenuItemResult(MessageMenuActionId.saveTone),
    );

    expect(tones.offered.single.name, 'bell.mp3');
    expect(tones.offered.single.file.data?.contentAsBytes(), hasLength(4));
    expect(
      outcomes.single,
      isA<ChatActionOutcome$Done>().having(
        (done) => done.notice,
        'notice',
        isA<ChatActionNotice$ToneSaving>().having(
          (notice) => notice.saving,
          'saving',
          isA<ToneSaving$Saved>(),
        ),
      ),
    );
  });

  test('a file that cannot be read is not saved, and that is said', () async {
    open({
      1: [_item(1, kind: MediaItemKind.voice)],
    });
    files.clear();
    await menu.run(
      menu.offerOf(press(1), _android)!,
      const ChatMessageMenuItemResult(MessageMenuActionId.saveTone),
    );

    expect(tones.offered, isEmpty);
    expect(
      outcomes.single,
      isA<ChatActionOutcome$Done>().having(
        (done) => done.notice,
        'notice',
        isA<ChatActionNotice$ToneSaving>().having(
          (notice) => notice.saving,
          'saving',
          const ToneSaving.failed(SoundPickerNotice.addFailed()),
        ),
      ),
    );
  });
}
