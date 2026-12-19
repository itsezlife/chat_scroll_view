/// Headings, thematic breaks and tables in markdown: the blocks an article
/// carries beyond lists, quotes and code.
///
/// **Seam:** `RichTextMarkdown.encode` and `decode`.
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/markdown.dart';
import 'package:test/test.dart';

RichText decode(String markdown) => RichTextMarkdown.decode(markdown);

String encode(RichText text) => RichTextMarkdown.encode(text);

void expectRoundTrip(RichText text) {
  final markdown = encode(text);
  expect(
    decode(markdown),
    text,
    reason: 'through ${markdown.replaceAll('\n', r'\n')}',
  );
}

void main() {
  group('headings', () {
    test('read one to six marks and a space', () {
      for (var level = 1; level <= 6; level++) {
        final text = decode('${'#' * level} Title');
        expect(text.plain, 'Title');
        expect(text.entities, [Entity(0, 5, EntityKind.heading(level: level))]);
      }
    });

    test('without a space after the marks are text, as written', () {
      expect(decode('#tag'), RichText('#tag'));
      expect(decode('####### seven').entities, isEmpty);
    });

    test('hold styles and links, and drop a closing sequence', () {
      final text = decode('## A **bold** [x](https://a.b) ##');
      expect(text.plain, 'A bold x');
      expect(
        text.entities,
        containsAll([
          const Entity(0, 8, EntityKind.heading(level: 2)),
          const Entity(2, 4, EntityKind.bold),
          const Entity(7, 1, EntityKind.link('https://a.b')),
        ]),
      );
    });

    test('are written with their marks, a heading of text that ends in # '
        'keeps it', () {
      final text = RichText('Title\n\nC #', const [
        Entity(0, 5, EntityKind.heading(level: 1)),
        Entity(7, 3, EntityKind.heading(level: 3)),
      ]);
      expect(
        encode(text),
        '# Title'
        '\n\n'
        r'### C \#',
      );
      expectRoundTrip(text);
    });

    test('round trip with other blocks around', () {
      expectRoundTrip(
        RichText('Title\nbody\nsub\nitem\nquote', const [
          Entity(0, 5, EntityKind.heading(level: 1)),
          Entity(11, 3, EntityKind.heading(level: 2)),
          Entity(15, 4, EntityKind.list(listKind: EntityListKind.bullet)),
          Entity(20, 5, EntityKind.quote),
          Entity(6, 4, EntityKind.bold),
        ]),
      );
    });

    test('a line that starts with # as text is escaped, not a heading', () {
      final text = RichText('# not a heading');
      expect(encode(text), r'\# not a heading');
      expectRoundTrip(text);
    });

    test('are one line: a span over two lines is two headings', () {
      final text = RichText('a\nb', const [
        Entity(0, 3, EntityKind.heading(level: 2)),
      ]);
      expect(text.entities, [
        const Entity(0, 1, EntityKind.heading(level: 2)),
        const Entity(2, 1, EntityKind.heading(level: 2)),
      ]);
    });

    test('yield a line to a quote, and to an item written before them', () {
      final quoted = RichText('x', const [
        Entity(0, 1, EntityKind.quote),
        Entity(0, 1, EntityKind.heading(level: 1)),
      ]);
      expect(quoted.entities, [const Entity(0, 1, EntityKind.quote)]);
      final listed = RichText('x', const [
        Entity(0, 1, EntityKind.list(listKind: EntityListKind.bullet)),
        Entity(0, 1, EntityKind.heading(level: 1)),
      ]);
      expect(listed.entities.single.kind, isA<EntityKind$List>());
    });

    test('an empty one is an empty line', () {
      expect(decode('#'), RichText.empty);
      expect(decode('# \ntext').plain, '\ntext');
    });

    test('json round trip, and a bad level is refused', () {
      const entity = Entity(0, 3, EntityKind.heading(level: 3));
      expect(Entity.fromJson(entity.toJson()), entity);
      expect(
        () => Entity.fromJson({
          'offset': 0,
          'length': 1,
          'kind': 'heading',
          'level': 9,
        }),
        throwsFormatException,
      );
    });
  });

  group('thematic breaks', () {
    test('read as a raw block and are written back unchanged', () {
      for (final rule in ['---', '***', '___', '- - -', '----------']) {
        final text = decode('before\n\n$rule\n\nafter');
        expect(text.plain, 'before\n\n$rule\n\nafter');
        expect(text.entities, [
          Entity(8, rule.length, const EntityKind.rawBlock()),
        ]);
        expect(encode(text), 'before\n\n$rule\n\nafter');
      }
    });

    test('as text, hold nothing and are escaped', () {
      final text = RichText('***');
      expect(encode(text), r'\*\*\*');
      expectRoundTrip(text);
      expectRoundTrip(RichText('---'));
      expectRoundTrip(RichText('___'));
    });
  });

  group('tables', () {
    const table =
        '| Name | Age |\n'
        '| :--- | ---: |\n'
        '| Ann *x* | 3 |\n'
        r'| B \| C | `4` |';

    test('are one raw block that keeps every byte', () {
      final text = decode('Intro\n\n$table\n\nOutro');
      expect(text.plain, 'Intro\n\n$table\n\nOutro');
      expect(text.entities.single.kind, const EntityKind.rawBlock());
      expect(text.textOf(text.entities.single), table);
      expect(encode(text), 'Intro\n\n$table\n\nOutro');
    });

    test('survive an edit of the text around them', () {
      final text = decode('Intro\n\n$table\n\nOutro');
      final edited = text.replaceRange(0, 5, RichText('A new intro'));
      expect(encode(edited), 'A new intro\n\n$table\n\nOutro');
      final tail = edited.replaceRange(
        edited.length - 5,
        edited.length,
        RichText('The end', const [Entity(0, 7, EntityKind.bold)]),
      );
      expect(encode(tail), 'A new intro\n\n$table\n\n**The end**');
    });

    test('a table with no leading pipes and with spaces is kept', () {
      const loose = 'a | b\n--|--\n1 | 2  ';
      expect(encode(decode(loose)), loose);
    });

    test('a pipe line with no delimiter row is text', () {
      final text = decode('a | b\nc | d');
      expect(text.entities, isEmpty);
    });

    test('hold no other entity: a style over one is refused', () {
      final text = decode(table);
      expect(
        () => RichText(text.plain, [
          ...text.entities,
          const Entity(2, 4, EntityKind.bold),
        ]),
        throwsArgumentError,
      );
    });

    test('a table after a list and before a quote keeps both neighbours', () {
      const source = '- one\n\n$table\n\n> q';
      expect(encode(decode(source)), source);
    });
  });
}
