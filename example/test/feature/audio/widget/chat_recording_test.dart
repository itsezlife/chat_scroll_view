/// Recording in a chat's composer: a held button records, letting it go sends
/// the voice, and it plays from its row.
///
/// **Seam:** `ChatScreen` over the composed dependencies with a fake recorder
/// and fake engines.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The composer's text field.
  final field = find.byKey(const ValueKey<String>('text'));

  Future<TestGesture> hold(SoundScreenRig rig, {bool tap = false}) async {
    final press = await rig.tester.startGesture(
      rig.tester.getCenter(
        find.byKey(const ValueKey<String>(ChatComposerActions.primary)).last,
      ),
    );
    if (tap) {
      await press.up();
      await rig.settle();
      return press;
    }
    await rig.settle(8);
    return press;
  }

  testWidgets('a held button records a voice, letting it go sends it, and it '
      'plays from its row', (tester) async {
    final rig = await SoundScreenRig.pump(tester);

    final press = await hold(rig);
    expect(find.byType(ChatRecordRow), findsOneWidget);
    expect(field.hitTestable(), findsNothing);
    expectChromeText(tester, within: find.byType(ChatRecordRow));
    rig.session.record(const Duration(seconds: 3));
    await rig.settle(10);
    await press.up();
    await rig.settle(30);

    expect(find.byType(ChatRecordRow), findsNothing);
    expect(field.hitTestable(), findsOneWidget);
    final [sent] = rig.own;
    final [item] = sent.items;
    expect(item.kind, MediaItemKind.voice);
    expect(item.descriptor.duration, const Duration(seconds: 3));
    expect(item.audio, isA<AudioDetails$Voice>());
    // What the server got of it draws the row on a device without the file.
    await rig.publish();
    final [stored] = rig.server.history(SoundScreenRig.chat);
    final kept = ChatServerRows.storedItem(stored.media.values.single)!;
    expect((kept.kind, kept.duration), (item.kind, item.descriptor.duration));
    expect(kept.audio, item.audio);
    expect(kept.mimeType, 'audio/ogg');

    await rig.press(sent.messageId!);
    expect(rig.engines.live, hasLength(1));
    expect(find.byType(PlayerBarRow), findsOneWidget);
    rig.dependencies.playback.bar.close();
    await rig.leave();
  });

  testWidgets('with a keyboard the text has the focus after a recording, had '
      'it before or not', (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      platform: SoundPlatform.desktop,
    );
    bool types() {
      final focused = FocusManager.instance.primaryFocus?.context;
      return find
          .ancestor(
            of: find.byElementPredicate((it) => identical(it, focused)),
            matching: field,
          )
          .evaluate()
          .isNotEmpty;
    }

    await tester.tap(field);
    await rig.settle();
    expect(types(), isTrue);
    final press = await hold(rig);
    expect(field.hitTestable(), findsNothing);
    rig.session.record(const Duration(seconds: 3));
    await press.up();
    await rig.settle(30);
    expect(rig.own, hasLength(1));
    expect(types(), isTrue);

    FocusManager.instance.primaryFocus?.unfocus();
    await rig.settle();
    final second = await hold(rig);
    rig.session.record(const Duration(seconds: 3));
    await second.up();
    await rig.settle(30);
    expect(rig.own, hasLength(2));
    expect(types(), isTrue);
  });

  testWidgets('a round video takes the camera, hides the floating one, and '
      'its picture stands over the chat', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    await hold(rig, tap: true);
    expect(rig.session.phase.value.kind, RecordKind.round);
    expect(rig.dependencies.playback.recordingRound.value, isFalse);

    final recorded = await hold(rig);
    expect(rig.dependencies.playback.recordingRound.value, isTrue);
    expect(find.byType(ChatRecordRound), findsOneWidget);
    rig.session.record(const Duration(seconds: 2));
    await rig.settle(10);
    await recorded.up();
    await rig.settle(30);

    final [item] = rig.own.single.items;
    expect(item.kind, MediaItemKind.round);
    expect(item.descriptor.size, const ContentSize(384, 384));
    expect(rig.dependencies.playback.recordingRound.value, isFalse);
    await rig.leave();
  });

  testWidgets('a device without a recorder has no control for it', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester, records: false);
    final press = await hold(rig);
    await press.up();
    await rig.settle();
    expect(find.byType(ChatRecordButton), findsNothing);
    expect(find.byType(ChatRecordRow), findsNothing);
  });

  testWidgets('a refused microphone says why', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    rig.session.refuseNext = const RecordRefusal.permission();
    final press = await hold(rig);
    await press.up();
    await rig.settle();
    expect(
      find.text('No access to the microphone. Allow it in the settings.'),
      findsOneWidget,
    );
    expect(find.byType(ChatRecordRow), findsNothing);
  });

  testWidgets('what plays is not closed over a recording the user keeps', (
    tester,
  ) async {
    final rig = await SoundScreenRig.pump(tester);
    await rig.press(58);
    expect(find.byType(PlayerBarRow), findsOneWidget);
    rig.session.onLeave = RecordLeave.asksToDiscard;
    final press = await hold(rig);
    rig.dependencies.playback.bar.close();
    await rig.settle();
    expect(find.byKey(const ValueKey('chrome-alert-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chrome-alert-cancel')));
    await rig.settle();
    expect(find.byType(PlayerBarRow), findsOneWidget);
    expect(rig.dependencies.recording.session.phase.value.ownerKey, isNotNull);
    await press.cancel();
    rig.session.onLeave = RecordLeave.mayLeave;
    await rig.settle();
    rig.dependencies.playback.bar.close();
    await rig.leave();
  });

  testWidgets('back asks before a recording is lost: the user stays with it, '
      'or lets it go', (tester) async {
    final rig = await SoundScreenRig.pump(tester);
    rig.session.onLeave = RecordLeave.asksToDiscard;
    final press = await hold(rig);

    await tester.binding.handlePopRoute();
    await rig.settle();
    expect(find.byKey(const ValueKey('chrome-alert-cancel')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('chrome-alert-cancel')));
    await rig.settle();
    expect(find.byType(ChatRecordRow), findsOneWidget);
    expect(rig.dependencies.recording.session.phase.value.ownerKey, isNotNull);

    await press.cancel();
    rig.session.onLeave = RecordLeave.mayLeave;
    await rig.leave();
  });
}
