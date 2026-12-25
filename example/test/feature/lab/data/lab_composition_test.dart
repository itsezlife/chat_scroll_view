/// The lab as the initialization composes it: what each switch of the
/// configuration puts into the app's seams.
library;

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_messages.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_lab.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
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
import '../../../support/test_l10n.dart';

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

  ChatDebugTools toolsOf(Dependencies dependencies) {
    const chatId = ChatId('chat');
    final rights = ChatCapabilitiesBinding(
      chatId: chatId,
      initial: const ChatCapabilities(),
      bulletins: BulletinSurfaces(),
      strings: () => ChatDenialStrings.of(TestL10n.en),
    );
    addTearDown(rights.dispose);
    return dependencies.lab.debugTools!.ofChat(
      ChatDebugSubject(chatId: chatId, rights: rights),
    );
  }

  List<String> idsOf(ChatDebugTools chat) => [
    for (final tool in chat.tools) tool.id,
  ];

  test('every switch off makes no lab', () async {
    final dependencies = await start(const LabConfig(debugTools: false));
    expect(dependencies.lab, same(AppLab.none));
  });

  test('the debug tools alone leave playback as it ships', () async {
    final dependencies = await start(const LabConfig(debugTools: true));

    expect(dependencies.lab.tuning, same(PlaybackTuning.standard));
    expect(dependencies.lab.trace, same(MediaTrace.none));
    expect(dependencies.lab.overlay, isNull);
    expect(
      dependencies.panel.media.gifs.collections.value.map((c) => c.id),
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

  test('the scroll lab drives the tuning, and offers no debug tool of its '
      'own', () async {
    final dependencies = await start(
      const LabConfig(debugTools: false, scrollLab: true),
    );
    addTearDown(() => ScrollLab.previewBlur.value = true);

    expect(dependencies.panel.packs.previews.blursBackground, isTrue);
    ScrollLab.previewBlur.value = false;
    expect(dependencies.panel.packs.previews.blursBackground, isFalse);

    expect(dependencies.lab.trace, isNot(same(MediaTrace.none)));
    expect(
      dependencies.lab.overlay!(const SizedBox()),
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
      dependencies.panel.media.gifs.collections.value.first.id,
      FrameCounterPack.id,
    );
    final clip = FrameCounterPack.items.first;
    expect(dependencies.panel.describe(clip.key), clip.descriptor);
    expect(dependencies.lab.showcaseBodies, hasLength(10));
  });

  test('the showcase shows the bodies it is given', () async {
    final source = GeneratedChatDataSource(
      messageCount: 2,
      style: GeneratedMessageStyle.showcase,
      showcase: const ['one', 'two'],
    );
    addTearDown(source.dispose);
    final messages = await source.messagesBetween(0, 1);
    expect(messages.map((m) => (m as ChatMessage$User).content), [
      'one',
      'two',
    ]);
  });
}
