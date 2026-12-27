import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const sticker = ContentKey.document('pack:duck');
  const gif = ContentKey.document('gifs:bars');
  const custom = ContentKey.document('emoji:smile');
  const packed = ContentKey.document('pack:heart');
  ContentDescriptor? describe(ContentKey key) => switch (key) {
    _ when key == sticker => ContentDescriptor(
      key: key,
      semanticKind: SemanticKind.sticker,
    ),
    _ when key == packed => ContentDescriptor(
      key: key,
      semanticKind: SemanticKind.sticker,
      emoji: '❤️',
    ),
    _ when key == gif => ContentDescriptor(
      key: key,
      semanticKind: SemanticKind.gif,
    ),
    _ when key == custom => ContentDescriptor(
      key: key,
      semanticKind: SemanticKind.customEmoji,
    ),
    _ => null,
  };
  const photo = ContentKey.document('photo:1');
  const clip = ContentKey.document('video:1');
  const doc = ContentKey.document('file:1');
  MediaItem item(
    ContentKey key,
    MediaItemKind kind, {
    String? name,
    bool spoiler = false,
  }) => MediaItem(
    id: MediaItemId(key.encoded),
    descriptor: ContentDescriptor(key: key, fileName: name),
    kind: kind,
    spoiler: spoiler,
  );
  RichText embed(String alt, ContentKey key) =>
      RichText(alt, [Entity(0, alt.length, EntityKind.inlineContent(key))]);

  group('MessagePreview.of', () {
    // One row per kind of message: what the row is told it is.
    final table =
        <
          ({
            String name,
            RichText body,
            List<MediaItem> media,
            MessagePreview expected,
          })
        >[
          (
            name: 'words, blanks folded',
            body: const RichText.plain('Hello\n\n  there '),
            media: const [],
            expected: const MessagePreview(text: RichText.plain('Hello there')),
          ),
          (
            name: 'a sticker, its alt an emoji',
            body: embed('🦆', sticker),
            media: const [],
            expected: const MessagePreview(
              kind: MessagePreviewKind.sticker,
              emoji: '🦆',
            ),
          ),
          (
            name: "a sticker, its pack's emoji over a name alt",
            body: embed('utya_duck 4', packed),
            media: const [],
            expected: const MessagePreview(
              kind: MessagePreviewKind.sticker,
              emoji: '❤️',
            ),
          ),
          (
            name: 'a sticker, its alt a name',
            body: embed('utya_duck 4', sticker),
            media: const [],
            expected: const MessagePreview(kind: MessagePreviewKind.sticker),
          ),
          (
            name: 'a GIF sent from the panel',
            body: embed('gif', gif),
            media: const [],
            expected: MessagePreview(
              kind: MessagePreviewKind.gif,
              thumbs: [MessagePreviewThumb.of(describe(gif)!, plays: true)],
            ),
          ),
          (
            name: 'a custom emoji is words',
            body: embed('😀', custom),
            media: const [],
            expected: MessagePreview(text: embed('😀', custom)),
          ),
          (
            name: 'a photo',
            body: RichText.empty,
            media: [item(photo, MediaItemKind.photo)],
            expected: MessagePreview(
              kind: MessagePreviewKind.photo,
              thumbs: [
                MessagePreviewThumb.of(const ContentDescriptor(key: photo)),
              ],
            ),
          ),
          (
            name: 'a photo with a caption',
            body: const RichText.plain('At noon'),
            media: [item(photo, MediaItemKind.photo, spoiler: true)],
            expected: MessagePreview(
              kind: MessagePreviewKind.photo,
              text: const RichText.plain('At noon'),
              thumbs: [
                MessagePreviewThumb.of(
                  const ContentDescriptor(key: photo),
                  spoiler: true,
                ),
              ],
            ),
          ),
          (
            name: 'a video',
            body: RichText.empty,
            media: [item(clip, MediaItemKind.video)],
            expected: MessagePreview(
              kind: MessagePreviewKind.video,
              thumbs: [
                MessagePreviewThumb.of(
                  const ContentDescriptor(key: clip),
                  plays: true,
                ),
              ],
            ),
          ),
          (
            name: 'a GIF attached',
            body: RichText.empty,
            media: [item(clip, MediaItemKind.animation)],
            expected: MessagePreview(
              kind: MessagePreviewKind.gif,
              thumbs: [
                MessagePreviewThumb.of(
                  const ContentDescriptor(key: clip),
                  plays: true,
                ),
              ],
            ),
          ),
          (
            name: 'a file, named',
            body: RichText.empty,
            media: [item(doc, MediaItemKind.file, name: 'report.pdf')],
            expected: const MessagePreview(
              kind: MessagePreviewKind.file,
              fileName: 'report.pdf',
            ),
          ),
          (
            name: "an album of files: the first one's name, no thumbs",
            body: RichText.empty,
            media: [
              item(doc, MediaItemKind.file, name: 'report.pdf'),
              item(photo, MediaItemKind.file, name: 'scan.jpg'),
              item(clip, MediaItemKind.file, name: 'notes.txt'),
            ],
            expected: const MessagePreview(
              kind: MessagePreviewKind.file,
              count: 3,
              fileName: 'report.pdf',
            ),
          ),
          (
            name: 'an album of files with a caption',
            body: const RichText.plain('the drafts'),
            media: [
              item(doc, MediaItemKind.file, name: 'a.pdf'),
              item(clip, MediaItemKind.file, name: 'b.pdf'),
            ],
            expected: const MessagePreview(
              kind: MessagePreviewKind.file,
              count: 2,
              text: RichText.plain('the drafts'),
              fileName: 'a.pdf',
            ),
          ),
          (
            name: 'an album of four photos, three thumbs',
            body: RichText.empty,
            media: [
              item(photo, MediaItemKind.photo),
              item(clip, MediaItemKind.photo),
              item(gif, MediaItemKind.photo),
              item(doc, MediaItemKind.photo),
            ],
            expected: MessagePreview(
              kind: MessagePreviewKind.photo,
              count: 4,
              thumbs: [
                MessagePreviewThumb.of(const ContentDescriptor(key: photo)),
                MessagePreviewThumb.of(const ContentDescriptor(key: clip)),
                MessagePreviewThumb.of(const ContentDescriptor(key: gif)),
              ],
            ),
          ),
          (
            name: 'a mixed album with a caption',
            body: const RichText.plain('Three'),
            media: [
              item(photo, MediaItemKind.photo),
              item(clip, MediaItemKind.video),
              item(doc, MediaItemKind.file, name: 'a.pdf'),
            ],
            expected: MessagePreview(
              kind: MessagePreviewKind.media,
              count: 3,
              text: const RichText.plain('Three'),
              thumbs: [
                MessagePreviewThumb.of(const ContentDescriptor(key: photo)),
                MessagePreviewThumb.of(
                  const ContentDescriptor(key: clip),
                  plays: true,
                ),
              ],
            ),
          ),
        ];
    for (final row in table) {
      test(row.name, () {
        expect(
          MessagePreview.of(row.body, media: row.media, describe: describe),
          row.expected,
        );
      });
    }

    test('a service line keeps its words and drops the media', () {
      expect(
        MessagePreview.of(
          const RichText.plain('Ann joined'),
          media: [item(photo, MediaItemKind.photo)],
          service: true,
        ),
        const MessagePreview(
          kind: MessagePreviewKind.service,
          text: RichText.plain('Ann joined'),
        ),
      );
    });

    test('without a describe a lone document is words', () {
      expect(
        MessagePreview.of(embed('🦆', sticker)).kind,
        MessagePreviewKind.text,
      );
    });
  });

  group('MessagePreview.oneLine', () {
    test('keeps inline entities where they land after the blanks fold', () {
      final text = RichText('a\n\nsecret  b', const [
        Entity(0, 1, EntityKind.bold),
        Entity(3, 6, EntityKind.spoiler),
      ]);
      final line = MessagePreview.oneLine(text);
      expect(line.plain, 'a secret b');
      expect(line.entities, [
        const Entity(0, 1, EntityKind.bold),
        const Entity(2, 6, EntityKind.spoiler),
      ]);
    });

    test('drops block entities and keeps their text', () {
      final text = RichText('one\ntwo', const [
        Entity(0, 7, EntityKind.codeBlock()),
      ]);
      final line = MessagePreview.oneLine(text);
      expect(line.plain, 'one two');
      expect(line.entities, isEmpty);
    });

    test('cuts at the limit, never inside a surrogate pair', () {
      final long = '${'x' * (MessagePreview.maxLength - 1)}😀tail';
      final line = MessagePreview.oneLine(RichText.plain(long)).plain;
      expect(line.length, MessagePreview.maxLength - 1);
    });

    test('a link and a mention stay', () {
      final text = RichText('see @ann at x.io', const [
        Entity(4, 4, EntityKind.mention('1')),
        Entity(12, 4, EntityKind.link('https://x.io')),
      ]);
      expect(MessagePreview.oneLine(text).entities, hasLength(2));
    });
  });

  test('an unknown stored kind reads as words', () {
    expect(MessagePreviewKind.fromValue('hologram'), MessagePreviewKind.text);
    expect(
      MessagePreviewKind.fromValue('round_video'),
      MessagePreviewKind.roundVideo,
    );
  });

  test('media that goes once opened leaves only its kind', () {
    MessagePreview of(MediaLifetime lifetime, {required bool opened}) =>
        MessagePreview.of(
          const RichText.plain('a caption'),
          media: [
            MediaItem(
              id: const MediaItemId('1.0'),
              descriptor: const ContentDescriptor(
                key: ContentKey.document('p'),
                fileName: 'p.jpg',
              ),
              kind: MediaItemKind.photo,
              lifetime: lifetime,
            ),
          ],
          opened: opened,
        );
    const spent = MessagePreview(
      kind: MessagePreviewKind.photo,
      viewOnce: true,
      spent: true,
    );
    final whole = of(MediaLifetime.once, opened: false);
    expect(whole.isVeiled, isTrue);
    expect(whole.thumbs, isEmpty);
    expect(whole.text.plain, isEmpty);
    expect(spent.isVeiled, isFalse);
    expect(of(MediaLifetime.once, opened: true), spent);
    expect(whole.toSpent(), spent);
    final stays = of(MediaLifetime.none, opened: true);
    expect(stays.text.plain, 'a caption');
    expect(stays.toSpent(), same(stays));
  });

  test('what goes once opened has no picture, whatever made its preview', () {
    const thumb = MessagePreviewThumb(ContentKey.document('r'), plays: true);
    for (final kind in MessagePreviewKind.values) {
      expect(
        MessagePreview(kind: kind, thumbs: const [thumb], viewOnce: true),
        MessagePreview(kind: kind, viewOnce: true),
      );
      expect(MessagePreview(kind: kind, thumbs: const [thumb]).thumbs, [thumb]);
    }
  });

  group('media that stays for some seconds once opened', () {
    final openedAt = DateTime.utc(2026, 1, 1, 12);
    MessagePreview of(
      MediaItemKind kind, {
      bool opened = false,
      DateTime? at,
    }) => MessagePreview.of(
      RichText.empty,
      media: [
        MediaItem(
          id: const MediaItemId('1.0'),
          descriptor: const ContentDescriptor(key: ContentKey.document('p')),
          kind: kind,
          lifetime: const MediaLifetime.seconds(10),
        ),
      ],
      opened: opened,
      openedAt: at,
    );
    const veiled = MessagePreview(
      kind: MessagePreviewKind.photo,
      viewOnce: true,
      staysFor: Duration(seconds: 10),
    );
    const spent = MessagePreview(
      kind: MessagePreviewKind.photo,
      viewOnce: true,
      spent: true,
    );
    final counting = MessagePreview(
      kind: MessagePreviewKind.photo,
      viewOnce: true,
      staysFor: const Duration(seconds: 10),
      goesAt: openedAt.add(const Duration(seconds: 10)),
    );

    // Rows: whether it was opened, and when, as the message says; the
    // preview; the same read 9.999 s and 10 s after the opening.
    for (final (name, preview, told, before, after) in [
      ('not opened', of(MediaItemKind.photo), veiled, veiled, veiled),
      (
        'opened at a time',
        of(MediaItemKind.photo, opened: true, at: openedAt),
        counting,
        counting,
        spent,
      ),
      (
        'opened, nobody knows when',
        of(MediaItemKind.photo, opened: true),
        spent,
        spent,
        spent,
      ),
      (
        'opened by a word that came apart',
        veiled.toOpened(at: openedAt),
        counting,
        counting,
        spent,
      ),
      (
        'opened twice: the first time counts',
        counting.toOpened(at: openedAt.add(const Duration(minutes: 1))),
        counting,
        counting,
        spent,
      ),
      ('gone already', spent.toOpened(at: openedAt), spent, spent, spent),
    ]) {
      test(name, () {
        expect(preview, told);
        expect(
          preview.at(openedAt.add(const Duration(milliseconds: 9999))),
          before,
        );
        expect(preview.at(openedAt.add(const Duration(seconds: 10))), after);
      });
    }

    test('while it is counted down it is still told as not to be shown', () {
      expect(counting.isVeiled, isTrue);
      expect(counting.thumbs, isEmpty);
    });
  });
}
