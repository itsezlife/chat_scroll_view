import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/input_harness.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

Future<Dependencies> _services(WidgetTester tester) async {
  final dependencies = (await tester.runAsync(createTestDependencies))!;
  addTearDown(dependencies.dispose);
  return dependencies;
}

Future<void> _type(WidgetTester tester, InputRig rig, String text) async {
  await rig.typeInField(tester, text);
}

Future<void> _pumpAsync(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('the composer sends', () {
    testWidgets('the trimmed text, and empties on success', (tester) async {
      final rig = await InputRig.pump(
        tester,
        dependencies: await _services(tester),
      );

      await _type(tester, rig, '  hello world  ');
      await rig.tapAction(tester, ChatComposerActions.primary);
      await _pumpAsync(tester);

      expect(rig.sent, ['hello world']);
      expect(rig.set.composer.text.text, isEmpty);
    });

    testWidgets('nothing for a whitespace-only message', (tester) async {
      final rig = await InputRig.pump(
        tester,
        dependencies: await _services(tester),
      );

      await _type(tester, rig, '   \n  ');
      await rig.tapAction(tester, ChatComposerActions.primary);
      await _pumpAsync(tester);

      expect(rig.sent, isEmpty);
    });

    testWidgets('and keeps the text when the send fails, so it can be tried '
        'again', (tester) async {
      final dependencies = await _services(tester);
      Object? asyncError;
      var attempts = 0;
      await runZonedGuarded(() async {
        final rig = await InputRig.pump(
          tester,
          dependencies: dependencies,
          failSends: () => attempts++ == 0,
        );

        await _type(tester, rig, 'retry me');
        await rig.tapAction(tester, ChatComposerActions.primary);
        await _pumpAsync(tester);

        expect(rig.sent, isEmpty);
        expect(rig.set.composer.text.text, 'retry me');
        expect(rig.set.busy.value, isFalse);

        await rig.tapAction(tester, ChatComposerActions.primary);
        await _pumpAsync(tester);

        expect(rig.sent, ['retry me']);
        expect(rig.set.composer.text.text, isEmpty);
      }, (error, stack) => asyncError = error);

      expect(asyncError, isA<Exception>());
    });
  });

  testWidgets('a refused message stays in the composer, to be sent when it '
      'may be', (tester) async {
    final rig = await InputRig.pump(
      tester,
      dependencies: await _services(tester),
    );
    rig.sendDenied = const ChatActionOutcome.denied(
      CapabilityAction.sendText,
      DenialReason.everyone(),
    );
    await _type(tester, rig, 'not yet');
    await rig.tapAction(tester, ChatComposerActions.primary);
    await _pumpAsync(tester);
    expect(rig.sent, isEmpty);
    expect(rig.set.composer.text.text, 'not yet');
    expect(rig.set.busy.value, isFalse);

    rig.sendDenied = null;
    await rig.tapAction(tester, ChatComposerActions.primary);
    await _pumpAsync(tester);
    expect(rig.sent, ['not yet']);
    expect(rig.set.composer.text.text, isEmpty);
  });

  group('the primary action', () {
    testWidgets('is the voice button while the composer is empty', (
      tester,
    ) async {
      TestL10n.speakRussian(tester);
      final rig = await InputRig.pump(
        tester,
        dependencies: await _services(tester),
      );

      expect(
        tester.getSemantics(rig.action(ChatComposerActions.primary)).label,
        'Записать голосовое сообщение',
      );

      await _type(tester, rig, 'a');

      expect(
        tester.getSemantics(rig.action(ChatComposerActions.primary)).label,
        'Отправить',
      );
    });
  });
}
