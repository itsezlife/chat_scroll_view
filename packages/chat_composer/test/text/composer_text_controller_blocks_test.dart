import 'package:chat_composer/chat_composer.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';

/// Headings and the horizontal rule on the text controller: the commands the
/// article editor's toolbar and the selection menu call.
///
/// **Seam:** `ComposerTextController.toggleHeading` and
/// `insertHorizontalRule`, read as the `RichText` they leave.
void main() {
  late ComposerTextController controller;

  setUp(() => controller = ComposerTextController(lists: true));
  tearDown(() => controller.dispose());

  void load(RichText text, int from, [int? to]) => controller.restore(
    text,
    selection: TextSelection(baseOffset: from, extentOffset: to ?? from),
  );

  const h1 = EntityKind.heading(level: 1);
  const h2 = EntityKind.heading(level: 2);

  group('toggleHeading', () {
    test('turns the caret line into a heading', () {
      load(const RichText.plain('one\ntwo'), 5);

      controller.toggleHeading(2);

      expect(
        controller.richText,
        RichText('one\ntwo', const [Entity(4, 3, h2)]),
      );
      expect(controller.isActive(h2), isTrue);
      expect(controller.isActive(h1), isFalse);
    });

    test('turns off when the line is that level, changes level otherwise', () {
      load(RichText('one', const [Entity(0, 3, h1)]), 1);

      controller.toggleHeading(2);
      expect(controller.richText.entities, [const Entity(0, 3, h2)]);

      controller.toggleHeading(2);
      expect(controller.richText.entities, isEmpty);
    });

    test('makes a heading of every non-empty line the selection touches', () {
      load(const RichText.plain('a\n\nb'), 0, 4);

      controller.toggleHeading(1);

      expect(controller.richText.entities, [
        const Entity(0, 1, h1),
        const Entity(3, 1, h1),
      ]);
    });

    test('takes the line from a list item and a quote', () {
      load(
        RichText('item\nq', const [
          Entity(0, 4, EntityKind.list(listKind: EntityListKind.bullet)),
          Entity(5, 1, EntityKind.quote),
        ]),
        0,
        6,
      );

      controller.toggleHeading(3);

      expect(controller.richText.entities, [
        const Entity(0, 4, EntityKind.heading(level: 3)),
        const Entity(5, 1, EntityKind.heading(level: 3)),
      ]);
    });

    test('keeps the styles inside the line', () {
      load(RichText('a bold', const [Entity(2, 4, EntityKind.bold)]), 0);

      controller.toggleHeading(1);

      expect(
        controller.richText.entities,
        containsAll([
          const Entity(0, 6, h1),
          const Entity(2, 4, EntityKind.bold),
        ]),
      );
    });

    test('is refused on an empty line and over a raw block', () {
      load(const RichText.plain('a\n'), 2);
      expect(controller.canApply(h1), isFalse);

      load(RichText('---', const [Entity(0, 3, EntityKind.rawBlock())]), 1);
      expect(controller.canApply(h1), isFalse);
      controller.toggleHeading(1);
      expect(
        controller.richText.entities.single.kind,
        const EntityKind.rawBlock(),
      );
    });

    test('Enter at the end of a heading starts a plain line', () {
      load(RichText('Title', const [Entity(0, 5, h1)]), 5);

      controller.insert(const RichText.plain('\nbody'));

      expect(
        controller.richText,
        RichText('Title\nbody', const [Entity(0, 5, h1)]),
      );
    });

    test(
      'clearing formatting turns a heading plain but spares a raw block',
      () {
        load(
          RichText('Title\n---', const [
            Entity(0, 5, h1),
            Entity(6, 3, EntityKind.rawBlock()),
          ]),
          0,
          9,
        );

        controller.clearFormatting();

        expect(controller.richText.entities, [
          const Entity(6, 3, EntityKind.rawBlock()),
        ]);
      },
    );
  });

  group('insertHorizontalRule', () {
    test('after the caret line, with blank lines around, caret after it', () {
      load(const RichText.plain('one\ntwo'), 1);

      controller.insertHorizontalRule();

      expect(
        controller.richText,
        RichText('one\n\n---\n\ntwo', const [
          Entity(5, 3, EntityKind.rawBlock()),
        ]),
      );
      expect(
        controller.value.selection,
        const TextSelection.collapsed(offset: 9),
      );
    });

    test('at the last line leaves an empty line to go on in', () {
      load(const RichText.plain('one'), 3);

      controller.insertHorizontalRule();

      expect(controller.richText.plain, 'one\n\n---\n');
      expect(
        controller.value.selection,
        const TextSelection.collapsed(offset: 9),
      );
    });

    test('on an empty line after text still leaves a blank line before', () {
      load(const RichText.plain('one\n'), 4);

      controller.insertHorizontalRule();

      expect(controller.richText.plain, 'one\n\n---\n');
    });

    test('is refused inside a code block and a raw block', () {
      load(RichText('code', const [Entity(0, 4, EntityKind.codeBlock())]), 2);
      expect(controller.canInsertHorizontalRule, isFalse);
      controller.insertHorizontalRule();
      expect(controller.richText.plain, 'code');
    });

    test('a heading above it stays a heading', () {
      load(RichText('Title', const [Entity(0, 5, h1)]), 5);

      controller.insertHorizontalRule();

      expect(controller.richText.entities, [
        const Entity(0, 5, h1),
        const Entity(7, 3, EntityKind.rawBlock()),
      ]);
    });
  });

  group('isCaretIn', () {
    test('a caret inside or at the end of bold is in it, at its start not', () {
      load(RichText('a bold b', const [Entity(2, 4, EntityKind.bold)]), 4);
      expect(controller.isCaretIn(EntityKind.bold), isTrue);
      expect(controller.isActive(EntityKind.bold), isFalse);

      load(RichText('a bold b', const [Entity(2, 4, EntityKind.bold)]), 6);
      expect(controller.isCaretIn(EntityKind.bold), isTrue);

      load(RichText('a bold b', const [Entity(2, 4, EntityKind.bold)]), 2);
      expect(controller.isCaretIn(EntityKind.bold), isFalse);
    });

    test('a link of any target, and never over a range', () {
      final text = RichText('see x', const [
        Entity(4, 1, EntityKind.link('u')),
      ]);
      load(text, 5);
      expect(controller.isCaretIn(const EntityKind.link('other')), isTrue);

      load(text, 3, 5);
      expect(controller.isCaretIn(const EntityKind.link('u')), isFalse);
    });
  });
}
