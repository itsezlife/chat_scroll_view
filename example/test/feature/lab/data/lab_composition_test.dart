/// The lab as the initialization composes it: what each switch of the
/// configuration puts into the app's seams.
library;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/debug_tools_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/frame_counter_pack.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Dependencies> start(LabConfig lab, {bool accountSync = false}) async {
    final dependencies = await createTestDependencies(
      config: AppConfig(lab: lab),
      accountSync: accountSync,
    );
    addTearDown(dependencies.dispose);
    return dependencies;
  }

  ChatDebugTools toolsOf(Dependencies dependencies, {bool outbox = true}) =>
      dependencies.lab!.debugTools!.ofChat(
        ChatDebugSubject(
          chatId: const ChatId('chat'),
          rights: () => throw StateError('read before a tool needs it'),
          hasOutbox: () => outbox,
        ),
      );

  List<String> idsOf(ChatDebugTools chat) => [
    for (final tool in chat.tools) tool.id,
  ];

  test('every switch off makes no lab', () async {
    final dependencies = await start(const LabConfig(debugTools: false));
    expect(dependencies.lab, isNull);
  });

  test('the debug tools alone leave playback as it ships', () async {
    final dependencies = await start(const LabConfig(debugTools: true));

    expect(dependencies.tuning, same(PlaybackTuning.standard));
    expect(dependencies.mediaTrace, same(MediaTrace.none));
    expect(dependencies.lab!.overlay, isNull);
    expect(
      dependencies.gifPageSource.collections.value.map((c) => c.id),
      isNot(contains(FrameCounterPack.id)),
    );
  });

  test('over the in-process server a chat has every debug tool', () async {
    final dependencies = await start(
      const LabConfig(debugTools: true),
      accountSync: true,
    );

    expect(idsOf(toolsOf(dependencies)), [
      ChatDebugToolId.fakeServer,
      ChatDebugToolId.outbox,
      ChatDebugToolId.reaction,
      ChatDebugToolId.chatRights,
      ChatDebugToolId.notifications,
      ChatDebugToolId.saves,
    ]);
  });

  test(
    'a chat not bound to the outbox yet has no tool that acts on it',
    () async {
      final dependencies = await start(const LabConfig(debugTools: true));

      expect(idsOf(toolsOf(dependencies, outbox: false)), [
        ChatDebugToolId.chatRights,
        ChatDebugToolId.saves,
      ]);
    },
  );

  test('the scroll lab drives the tuning, and offers no debug tool of its '
      'own', () async {
    final dependencies = await start(
      const LabConfig(debugTools: false, scrollLab: true),
    );
    addTearDown(() => ScrollLab.previewBlur.value = true);

    expect(dependencies.previews.blursBackground, isTrue);
    ScrollLab.previewBlur.value = false;
    expect(dependencies.previews.blursBackground, isFalse);

    expect(dependencies.mediaTrace, isNot(same(MediaTrace.none)));
    expect(
      dependencies.lab!.overlay!(const SizedBox()),
      isA<ScrollLabOverlay>(),
    );
    expect(toolsOf(dependencies).tools, isEmpty);
  });

  test('the frame counter clips are known, and first on the GIF page only '
      'where their switch is on', () async {
    final dependencies = await start(
      const LabConfig(debugTools: false, frameCounterGifs: true),
    );

    expect(
      dependencies.gifPageSource.collections.value.first.id,
      FrameCounterPack.id,
    );
    final clip = FrameCounterPack.items.first;
    expect(dependencies.describe(clip.key), clip.descriptor);
    expect(dependencies.lab!.showcaseBodies, hasLength(10));
  });

  test('the showcase shows the bodies it is given', () async {
    final source = GeneratedChatDataSource(
      messageCount: 2,
      style: GeneratedMessageStyle.showcase,
      showcase: const ['one', 'two'],
    );
    addTearDown(source.dispose);
    final messages = await source.messagesBetween(0, 1);
    expect(messages.map((m) => (m as UserChatMessage).content), ['one', 'two']);
  });
}
