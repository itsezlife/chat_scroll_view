/// The demo composer's `@` and `#` suggestion panels, and what a pick puts in
/// the text.
///
/// **Seam:** the chat's input set under the app's scopes (`InputRig`), typing
/// into the field and tapping a suggestion.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show AppConfig;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/mention_suggestions_controller.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_suggestion_bar.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/input_harness.dart';
import '../../../support/test_composer.dart';

// Alice Smith and Dana Lee of the bundled people.
const _alice = '1000600';
const _dana = '1000602';

Future<InputRig> _pumpRig(
  WidgetTester tester, {
  ChatId chat = const ChatId('rig-chat'),
}) async {
  final dependencies = (await tester.runAsync(TestComposer.open))!;
  addTearDown(dependencies.dispose);
  return InputRig.pump(tester, dependencies: dependencies, chatId: chat);
}

void main() {
  group('typing @', () {
    testWidgets('opens the username panel, and a pick inserts a mention', (
      tester,
    ) async {
      final rig = await _pumpRig(tester);

      await rig.typeInField(tester, 'hi @al');
      await tester.pumpAndSettle();

      expect(rig.set.composer.query.value?.kind.id, 'username');
      expect(find.text('@alice'), findsOneWidget);
      expect(find.text('@alan'), findsOneWidget);
      expect(find.text('@dana'), findsNothing);

      await tester.tap(find.text('@alice'));
      await tester.pumpAndSettle();

      expect(
        rig.set.composer.richText,
        RichText('hi @alice ', const [
          Entity(3, 6, EntityKind.mention(_alice)),
        ]),
      );
      expect(find.text('@alice'), findsNothing);
    });

    testWidgets('a picked mention is sent as the user the host resolved', (
      tester,
    ) async {
      final rig = await _pumpRig(tester);
      await rig.typeInField(tester, '@al');
      await tester.pumpAndSettle();
      await tester.tap(find.text('@alice'));
      await tester.pumpAndSettle();

      await rig.set.submit();

      expect(rig.sent, ['[@alice](mention:$_alice)']);
    });

    testWidgets('a user with no username is mentioned by name', (tester) async {
      final rig = await _pumpRig(tester);

      await rig.typeInField(tester, '@da');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dana Lee'));
      await tester.pumpAndSettle();

      expect(
        rig.set.composer.richText,
        RichText('Dana Lee ', const [Entity(0, 8, EntityKind.mention(_dana))]),
      );
    });

    testWidgets('shows no panel when nobody matches', (tester) async {
      final rig = await _pumpRig(tester);

      await rig.typeInField(tester, '@zzz');
      await tester.pumpAndSettle();

      expect(rig.set.composer.query.value?.kind.id, 'username');
      expect(find.byType(ListView), findsNothing);
    });
  });

  group('the server', () {
    late ChatServerRequests requests;

    Future<InputRig> pump(WidgetTester tester) async {
      final dependencies = (await tester.runAsync(
        () => TestComposer.open(serve: (asked) => requests = asked),
      ))!;
      addTearDown(dependencies.dispose);
      return InputRig.pump(tester, dependencies: dependencies);
    }

    testWidgets('slow: the panel says so after a moment, then has the '
        'answer', (tester) async {
      final rig = await pump(tester);
      requests.latency = const Duration(seconds: 1);

      await rig.typeInField(tester, '@al');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(ChatSuggestions.slowKey), findsNothing);
      await tester.pump(MentionSuggestionsController.slowAfter);
      expect(find.byKey(ChatSuggestions.slowKey), findsOneWidget);
      expect(find.text('Looking…'), findsOneWidget);
      expectChromeText(tester, within: find.byKey(ChatSuggestions.slowKey));

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byKey(ChatSuggestions.slowKey), findsNothing);
      expect(find.text('@alice'), findsOneWidget);
    });

    testWidgets('cut off: a line asks again when tapped, once for a burst of '
        'taps', (tester) async {
      final rig = await pump(tester);
      var cut = true;
      requests.isCut = () => cut;
      await rig.typeInField(tester, '@al');
      await tester.pumpAndSettle();
      final line = find.byKey(ChatSuggestions.failedKey);
      expect(line, findsOneWidget);
      expect(find.text("Couldn't load. Tap to retry"), findsOneWidget);
      expectChromeText(tester, within: line);

      cut = false;
      final before = requests.asked;
      requests.latency = const Duration(milliseconds: 100);
      final at = tester.getCenter(line);
      for (var tap = 0; tap < 3; tap++) {
        await tester.tapAt(at);
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(requests.asked - before, 1);
      expect(find.text('@alice'), findsOneWidget);
      expect(rig.set.composer.hasFocus, isTrue);
    });

    testWidgets('refusing: the line stands, and the text is sent as it '
        'is', (tester) async {
      final rig = await pump(tester);
      requests.refusals[ChatServerRequest.members] = 'no';
      await rig.typeInField(tester, '@al');
      await tester.pumpAndSettle();
      expect(find.byKey(ChatSuggestions.failedKey), findsOneWidget);

      await rig.set.submit();
      expect(rig.sent, ['[@al](username:al)']);
    });
  });

  group('typing #', () {
    testWidgets('opens the hashtag panel, and a pick inserts a hashtag', (
      tester,
    ) async {
      final rig = await _pumpRig(
        tester,
        // The tags are of this chat's messages.
        chat: AppConfig.bundledChat,
      );

      await rig.typeInField(tester, '#ta');
      await tester.pumpAndSettle();

      expect(rig.set.composer.query.value?.kind.id, 'hashtag');
      expect(find.text('#tasks'), findsOneWidget);
      expect(find.text('#travel'), findsNothing);

      await tester.tap(find.text('#tasks'));
      await tester.pumpAndSettle();

      expect(
        rig.set.composer.richText,
        RichText('#tasks ', const [Entity(0, 6, EntityKind.hashtag('tasks'))]),
      );
    });
  });

  group('a pasted mention', () {
    testWidgets('is kept when the host knows the user, else sent as a name', (
      tester,
    ) async {
      final dependencies = (await tester.runAsync(TestComposer.open))!;
      addTearDown(dependencies.dispose);
      final rig = await InputRig.pump(tester, dependencies: dependencies);
      final clipboard = dependencies.clipboard;
      await clipboard.write(
        RichText('@alice @ghost', const [
          Entity(0, 6, EntityKind.mention(_alice)),
          Entity(7, 6, EntityKind.mention('99')),
        ]),
      );
      rig.set.composer.requestFocus();
      await tester.pump();

      await rig.set.composer.paste();
      await tester.pump();

      expect(
        rig.set.composer.sendableText,
        RichText('@alice @ghost', const [
          Entity(0, 6, EntityKind.mention(_alice)),
          Entity(7, 6, EntityKind.username('ghost')),
        ]),
      );
    });

    testWidgets('is sent as a name while the server has not said, and as the '
        'user once it has', (tester) async {
      late ChatServerRequests requests;
      final dependencies = (await tester.runAsync(
        () => TestComposer.open(serve: (asked) => requests = asked),
      ))!;
      addTearDown(dependencies.dispose);
      final rig = await InputRig.pump(tester, dependencies: dependencies);
      await dependencies.clipboard.write(
        RichText('@alice', const [Entity(0, 6, EntityKind.mention(_alice))]),
      );
      requests.latency = const Duration(seconds: 1);
      rig.set.composer.requestFocus();
      await tester.pump();
      await rig.set.composer.paste();
      await tester.pump();

      expect(
        rig.set.composer.sendableText.entities.single.kind,
        const EntityKind.username('alice'),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        rig.set.composer.sendableText.entities.single.kind,
        const EntityKind.mention(_alice),
      );
    });
  });
}
