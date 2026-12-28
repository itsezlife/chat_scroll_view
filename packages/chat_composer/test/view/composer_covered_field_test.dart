import 'package:chat_composer/chat_composer.dart';
import 'package:chat_composer/src/view/slot_boxes.dart' show CoveredBox;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:composer_editable/composer_editable.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';

import '../support/composer_harness.dart';

const _cover = ComposerPanelId('cover');

/// The text field under a panel that holds the row for a while: it stays, out
/// of sight, with its focus and the keyboard.
void main() {
  late ComposerController controller;

  setUp(() => controller = ComposerController());
  tearDown(() => controller.dispose());

  var pressed = 0;
  setUp(() => pressed = 0);

  Future<void> show(
    WidgetTester tester, {
    required bool covered,
    bool keepsField = true,
    double height = 44,
    ComposerFieldWrap? wrapField,
    ComposerPanelId panel = _cover,
  }) async {
    await tester.pumpWidget(
      composerHarness(
        ComposerView(
          controller: controller,
          autofocus: false,
          wrapField: wrapField,
          spec: ComposerSpec(
            panel: covered ? panel : ComposerPanelId.text,
            keepsField: keepsField,
            // The buttons beside the text go with it.
            actions: [
              for (final (id, placement) in const [
                ('emoji', ActionPlacement.leading),
                ('attach', ActionPlacement.trailing),
                ('send', ActionPlacement.trailing),
              ])
                ActionDescriptor(
                  id: id,
                  icon: ChromeIconId.send,
                  semanticLabel: id,
                  placement: placement,
                  visible: !covered || id == 'send',
                  onTap: () {},
                ),
            ],
          ),
          panelResolver: (context, panel) => GestureDetector(
            onTap: () => pressed++,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: const Text('0:07'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  final field = find.byType(ExtendedTextField, skipOffstage: false);

  testWidgets('a covered field keeps the focus, the keyboard and its '
      'connection, and is the same field after', (tester) async {
    await show(tester, covered: false);
    controller.requestFocus();
    await settle(tester);
    controller.insertText('Hello');
    controller.text.selection = const TextSelection.collapsed(offset: 2);
    await settle(tester);
    final state = tester.state(field);
    tester.testTextInput.log.clear();

    await show(tester, covered: true);
    await settle(tester);
    expect(find.text('0:07'), findsOneWidget);
    expect(controller.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await show(tester, covered: false);
    await settle(tester);
    expect(tester.state(field), same(state));
    expect(controller.hasFocus, isTrue);
    expect(controller.text.text, 'Hello');
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
    expect(
      tester.testTextInput.log.map((call) => call.method),
      isNot(
        anyOf(
          contains('TextInput.hide'),
          contains('TextInput.clearClient'),
          contains('TextInput.setClient'),
        ),
      ),
    );
  });

  testWidgets('it is not drawn, not pressed, not spoken and not reached by '
      'Tab', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, covered: false);
    controller.insertText('Hidden words');
    await show(tester, covered: true);
    await settle(tester);

    expect(find.semantics.byValue('Hidden words'), findsNothing);
    final island = find.byType(GlassSurface);
    expect(tester.renderObject(find.byType(CoveredBox)), paintsNothing);
    await tester.tapAt(tester.getCenter(island));
    expect(pressed, 1);
    expect(controller.hasFocus, isFalse);
    controller.focusNode.enclosingScope!.nextFocus();
    await tester.pump();
    expect(controller.hasFocus, isFalse);
    semantics.dispose();
  });

  testWidgets('the row is as tall as the panel, however tall the text', (
    tester,
  ) async {
    await show(tester, covered: false);
    await settle(tester);
    final alone = controller.extent.value;
    await show(tester, covered: true);
    await settle(tester);
    expect(controller.extent.value, alone);
    controller.insertText('one\ntwo\nthree\nfour');
    await settle(tester);
    expect(controller.extent.value, alone);
    await show(tester, covered: true, height: 90);
    await settle(tester);
    expect(controller.extent.value, alone + 46);
    await show(tester, covered: false);
    await settle(tester);
    expect(controller.extent.value, greaterThan(alone));
  });

  testWidgets('a spec that does not keep it takes the field away', (
    tester,
  ) async {
    await show(tester, covered: true, keepsField: false);
    expect(field, findsNothing);
  });

  testWidgets('the host wraps the field alone, and it stays the same field', (
    tester,
  ) async {
    Widget wrap(BuildContext context, Widget field) =>
        KeyedSubtree(key: const ValueKey('wrap'), child: field);
    await show(tester, covered: false, wrapField: wrap);
    expect(
      find.descendant(of: find.byKey(const ValueKey('wrap')), matching: field),
      findsOneWidget,
    );
    final state = tester.state(field);
    await show(tester, covered: true, wrapField: wrap);
    await show(tester, covered: false, wrapField: wrap);
    expect(tester.state(field), same(state));
  });

  group('held input', () {
    Future<void> type(WidgetTester tester, String text) async {
      tester.testTextInput.enterText(text);
      await tester.pump();
    }

    testWidgets('drops what is typed and tells the keyboard, then takes text '
        'again', (tester) async {
      await show(tester, covered: false);
      controller.requestFocus();
      await settle(tester);
      await type(tester, 'Hello');

      controller.holdsInput = true;
      await type(tester, 'Hello there');
      expect(controller.text.text, 'Hello');
      expect(tester.testTextInput.editingState!['text'], 'Hello');

      controller.holdsInput = false;
      await type(tester, 'Hello you');
      expect(controller.text.text, 'Hello you');
    });

    test('drops what a panel puts in, and nothing the host restores', () async {
      controller
        ..restore(const RichText.plain('Hello'))
        ..holdsInput = true
        ..insertText('!')
        ..insertContent(
          const InlineContentRef(
            key: ContentKey.unicode('😀'),
            alternativeText: '😀',
          ),
        )
        ..backspace();
      expect(await controller.paste(), isFalse);
      expect(controller.text.text, 'Hello');
      controller.restore(const RichText.plain('Draft'));
      expect(controller.text.text, 'Draft');
      controller
        ..holdsInput = false
        ..insertText('!');
      expect(controller.text.text, contains('!'));
    });
  });

  for (final covered in [true, false]) {
    testWidgets(
      'focus without the keyboard: the caret alone, covered $covered; a tap '
      'raises the keyboard',
      (tester) async {
        await show(tester, covered: covered);
        controller.requestFocus(raisesKeyboard: false);
        await settle(tester);
        expect(controller.hasFocus, isTrue);
        String attached() {
          final attach = tester.testTextInput.log.lastWhere(
            (call) => call.method == 'TextInput.setClient',
          );
          final config =
              (attach.arguments as List<Object?>)[1]! as Map<String, dynamic>;
          return '${(config['inputType']! as Map<String, dynamic>)['name']}';
        }

        expect(attached(), 'TextInputType.none');
        await show(tester, covered: false);
        await tester.tap(field);
        await settle(tester);
        expect(attached(), startsWith('TextInputType.multiline'));
        expect(controller.hasFocus, isTrue);
      },
      variant: TargetPlatformVariant.mobile(),
    );
  }

  testWidgets('the keyboard that is asked for comes though nothing else is '
      'drawn', (tester) async {
    await show(tester, covered: false);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    controller.requestKeyboard();
    expect(tester.binding.hasScheduledFrame, isTrue);
    await settle(tester);
    expect(controller.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('focus without the keyboard leaves one that is up', (
    tester,
  ) async {
    await show(tester, covered: false);
    controller.requestFocus();
    await settle(tester);
    tester.testTextInput.log.clear();
    controller.requestFocus(raisesKeyboard: false);
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(
      tester.testTextInput.log.map((call) => call.method),
      isNot(contains('TextInput.setClient')),
    );
  });
}
