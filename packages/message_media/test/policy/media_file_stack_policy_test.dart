/// The file stack through `MessageMediaPolicy.layout`: each platform's row
/// geometry, bubble width, stacking, time, caption slots and footer.
///
/// **Seam:** `MessageMediaPolicy.layout` with the file stack's text measure
/// replaced by a fixed one (10 per name glyph, 6 per info glyph), so the
/// numbers do not depend on a font.
library;

import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../support/media_scopes.dart';

/// A measure of fixed glyph widths: a name glyph is 10 wide and its line
/// 20 high, an info glyph 6 wide and its line 16 high. A name is told from
/// an info line by its type: 14 or more, or a weight above normal (the
/// desktop's 13 semibold name).
final class _FixedMeasure implements MediaTextMeasure {
  const _FixedMeasure();

  @override
  MediaTextSize measure(
    InlineSpan text, {
    required TextScaler scaler,
    double maxWidth = double.infinity,
    int maxLines = 1,
    bool ellipsis = false,
  }) {
    final plain = text.toPlainText();
    final style = text.style;
    final isName =
        (style?.fontSize ?? 0) >= 14 ||
        (style?.fontWeight ?? FontWeight.normal) != FontWeight.normal;
    if (!isName) return MediaTextSize(width: plain.length * 6.0, height: 16);
    final natural = plain.length * 10.0;
    final lines = maxWidth.isInfinite || natural <= maxWidth
        ? 1
        : (natural / maxWidth).ceil().clamp(1, maxLines);
    return MediaTextSize(
      width: lines == 1 ? natural : maxWidth,
      height: lines * 20.0,
      lines: lines,
    );
  }
}

final _text = MediaScopes.text.copyWith(measure: const _FixedMeasure());

const _android = MessageMediaPolicy.android();
const _ios = MessageMediaPolicy.ios();
const _desktop = MessageMediaPolicy.desktop();

// Android's rows with a host's choice of boxing pictures alone: the plain
// row's metrics, which the preset (every row boxed) does not reach.
final _androidPlain = _android.copyWith(
  fileStack: _android.fileStack.copyWith(box: MediaFileRowBox.pictures),
);

/// A file "a.pdf" of 2048 bytes (info "2.0 KB PDF" on Android, "2.0 KB"
/// elsewhere), or [name] / [mimeType] as given.
MediaItem _file(
  String id, {
  String name = 'a.pdf',
  String? mimeType,
  int? byteSize = 2048,
}) => MediaItem(
  id: MediaItemId(id),
  kind: MediaItemKind.file,
  descriptor: ContentDescriptor(
    key: ContentKey.document(id),
    fileName: name,
    mimeType: mimeType,
    byteSize: byteSize,
  ),
);

MediaItem _image(String id) => _file(id, name: 'b.png', mimeType: 'image/png');

// A picture file carrying a thumbnail: boxed on every platform.
MediaItem _thumbed(String id) => MediaItem(
  id: MediaItemId(id),
  kind: MediaItemKind.file,
  descriptor: ContentDescriptor(
    key: ContentKey.document(id),
    fileName: 'b.png',
    mimeType: 'image/png',
    byteSize: 2048,
    thumbnail: ThumbnailRef('$id-thumb'),
  ),
);

MediaLayoutInput _input(
  List<MediaItem> items, {
  double availableWidth = 364,
  bool showsAvatar = false,
  MediaCaptionPosition captionPosition = MediaCaptionPosition.none,
  double? captionWidth,
  Map<MediaItemId, double> fileCaptionHeights = const {},
  MediaLayoutChrome chrome = MediaLayoutChrome.none,
}) => MediaLayoutInput(
  text: _text,
  items: items,
  availableWidth: availableWidth,
  showsAvatar: showsAvatar,
  captionPosition: captionPosition,
  captionWidth: captionWidth,
  fileCaptionHeights: fileCaptionHeights,
  chrome: chrome,
  correlation: const ChatCorrelation(chatId: 'chat', scrollId: 'm1'),
);

MediaBlock$FileStack _stack(
  MessageMediaPolicy policy,
  MediaLayoutInput input,
) => policy.layout(input).blocks.single as MediaBlock$FileStack;

MediaFileRow _row(MediaBlock$FileStack block, String id) =>
    block.rowOf(MediaItemId(id))!;

Rect _cell(MediaBlock$FileStack block, String id) =>
    block.cells.singleWhere((cell) => cell.itemId == MediaItemId(id)).rect;

void main() {
  group('thumbnail', () {
    test('an image, an mp4 video or a carried thumbnail gives a thumbnail', () {
      expect(MediaFileStackPolicy.hasThumbnail(_image('i')), isTrue);
      expect(
        MediaFileStackPolicy.hasThumbnail(
          _file('v', name: 'v.mp4', mimeType: 'video/mp4'),
        ),
        isTrue,
      );
      expect(
        MediaFileStackPolicy.hasThumbnail(
          MediaItem(
            id: const MediaItemId('t'),
            kind: MediaItemKind.file,
            descriptor: const ContentDescriptor(
              key: ContentKey.document('t'),
              thumbnail: ThumbnailRef('t-thumb'),
            ),
          ),
        ),
        isTrue,
      );
      expect(
        MediaFileStackPolicy.hasThumbnail(
          _file('w', name: 'w.webm', mimeType: 'video/webm'),
        ),
        isFalse,
      );
      expect(MediaFileStackPolicy.hasThumbnail(_file('p')), isFalse);
    });
  });

  group('which rows are boxed', () {
    final carried = MediaItem(
      id: const MediaItemId('t'),
      kind: MediaItemKind.file,
      descriptor: const ContentDescriptor(
        key: ContentKey.document('t'),
        fileName: 't.bin',
        thumbnail: ThumbnailRef('t-thumb'),
      ),
    );

    test('Android: every row is a box as large as a thumbnail, its disc '
        'centred in it, whatever the file is', () {
      final block = _stack(
        _android,
        _input([_file('a'), _image('b'), _file('c', name: 'c.zip')]),
      );
      for (final row in block.rows) {
        expect(row.hasThumbnail, isTrue, reason: '${row.itemId}');
        expect(row.leading, const Rect.fromLTWH(0, 0, 86, 86));
        expect(row.control, const Rect.fromLTWH(21, 21, 44, 44));
        expect(row.name.left, 96);
      }
      // The boxes touch, one under the other.
      expect(block.rect.height, 3 * 86);
      expect(
        const MediaFileStackPolicy.android().box,
        MediaFileRowBox.everyRow,
      );
    });

    test('iOS: a picture file or one carrying a thumbnail is boxed; any '
        'other file is its disc', () {
      final block = _stack(_ios, _input([_file('a'), _image('b'), carried]));
      expect(_row(block, 'a').hasThumbnail, isFalse);
      expect(_row(block, 'b').hasThumbnail, isTrue);
      expect(_row(block, 't').hasThumbnail, isTrue);
    });

    test('desktop: only a file carrying a thumbnail is boxed; a picture '
        'file without one is its disc, at the plain row\'s insets', () {
      final block = _stack(_desktop, _input([_image('b'), carried]));
      final picture = _row(block, 'b');
      expect(picture.hasThumbnail, isFalse);
      expect(picture.leading, const Rect.fromLTWH(12, 8, 44, 44));
      expect(_row(block, 't').hasThumbnail, isTrue);
    });

    test('a row box decides from the item, and whether it is filled while '
        'its picture is not drawn', () {
      expect(MediaFileRowBox.everyRow.boxes(_file('a')), isTrue);
      expect(MediaFileRowBox.pictures.boxes(_file('a')), isFalse);
      expect(MediaFileRowBox.pictures.boxes(_image('b')), isTrue);
      expect(MediaFileRowBox.thumbnails.boxes(_image('b')), isFalse);
      expect(MediaFileRowBox.thumbnails.boxes(carried), isTrue);
      expect(MediaFileRowBox.everyRow.fillsEmptyBox, isTrue);
      expect(MediaFileRowBox.pictures.fillsEmptyBox, isTrue);
      expect(MediaFileRowBox.thumbnails.fillsEmptyBox, isFalse);
    });
  });

  group('Android', () {
    test('a row\'s box sits 12 from the bubble\'s edge (a thumbnail 2), '
        'its text 53 after the box (10 after a thumbnail), alone and '
        'in a stack', () {
      final inset = const MediaCornerPolicy.android().bubbleInset;
      for (final items in [
        [_file('a')],
        [_image('b')],
        [_file('a'), _image('b'), _file('c')],
      ]) {
        final block = _stack(_androidPlain, _input(items));
        for (final row in block.rows) {
          final box = row.leading.shift(Offset(inset, 0));
          final text = row.name.left + inset;
          if (row.hasThumbnail) {
            expect(box.left, 2, reason: '${row.itemId}');
            expect(text, box.right + 10, reason: '${row.itemId}');
          } else {
            expect(box.left, 12, reason: '${row.itemId}');
            expect(text, box.left + 53, reason: '${row.itemId}');
          }
          expect(row.info.left, row.name.left);
        }
      }
    });

    test('the thumbnails of a stack touch, one under the other', () {
      final block = _stack(
        _android,
        _input([_image('a'), _image('b'), _image('c')]),
      );
      Rect boxOf(String id) =>
          _row(block, id).leading.shift(_cell(block, id).topLeft);
      expect(boxOf('b').top, boxOf('a').bottom);
      expect(boxOf('c').top, boxOf('b').bottom);
      expect(block.rect.height, 3 * 86);
    });

    test('a single file without a thumbnail', () {
      final block = _stack(_androidPlain, _input([_file('f')]));
      final row = _row(block, 'f');
      // The max text width (the list's 364), the row 56 + 4 for the time
      // beside the info line.
      expect(_cell(block, 'f'), const Rect.fromLTWH(0, 0, 364, 60));
      expect(row.hasThumbnail, isFalse);
      expect(row.leading, const Rect.fromLTWH(10, 6, 44, 44));
      expect(row.control, row.leading);
      // Text at the control + 53; name + 4, info + 27.
      expect(row.name, const Rect.fromLTWH(63, 10, 364 - 63 - 41, 20));
      expect(row.info, const Rect.fromLTWH(63, 33, 364 - 63 - 41, 16));
      expect(row.infoText, '2.0 KB PDF');
      expect(row.nameLines, 1);
      expect(row.link, isNull);
      expect(row.carriesTime, isTrue);
      expect(row.mirrorsInRtl, isFalse);
    });

    test('an extra title line grows the row and moves the info line 16', () {
      final block = _stack(_androidPlain, _input([_file('f', name: 'x' * 40)]));
      final row = _row(block, 'f');
      expect(row.nameLines, 2);
      expect(row.name.height, 40);
      expect(row.info.top, 33 + 16);
      expect(_cell(block, 'f').height, 56 + 16 + 4);
    });

    test('the name takes at most two lines', () {
      final row = _row(
        _stack(_android, _input([_file('f', name: 'x' * 200)])),
        'f',
      );
      expect(row.nameLines, 2);
    });

    test('the time on its own line grows the last row 12', () {
      // 364 − 122 − info 60 leaves 182, less than a 200-wide time.
      final block = _stack(
        _androidPlain,
        _input([_file('f')], chrome: const MediaLayoutChrome(timeWidth: 200)),
      );
      expect(_cell(block, 'f').height, 56 + 12);
    });

    test('a caption below takes the time: the row keeps 56', () {
      final block = _stack(
        _androidPlain,
        _input([_file('f')], captionPosition: MediaCaptionPosition.below),
      );
      expect(_cell(block, 'f').height, 56);
      expect(_row(block, 'f').carriesTime, isFalse);
    });

    test('a row with a thumbnail', () {
      final block = _stack(_android, _input([_image('i')]));
      final row = _row(block, 'i');
      expect(row.hasThumbnail, isTrue);
      expect(row.leading, const Rect.fromLTWH(0, 0, 86, 86));
      expect(row.control, const Rect.fromLTWH(21, 21, 44, 44));
      // Text at the thumb + 10, title + 8, info under the title + 13.
      expect(row.name.topLeft, const Offset(96, 8));
      expect(row.info.top, 8 + 16 + 13);
      expect(_cell(block, 'i').height, 86);
    });

    test('a single file widens to its caption + 31, never past the '
        'bubble\'s max content width less the media inset a side', () {
      final block = _stack(
        _android,
        _input(
          [_file('f')],
          availableWidth: 400,
          captionWidth: 260,
          captionPosition: MediaCaptionPosition.below,
        ).withContentWidth(300),
      );
      expect(block.rect.width, 300 - 2 * 2);

      final wide = _stack(
        _android,
        _input(
          [_file('f')],
          availableWidth: 400,
          captionWidth: 360,
          captionPosition: MediaCaptionPosition.below,
        ).withContentWidth(380),
      );
      expect(wide.rect.width, 380 - 2 * 2);
    });

    test('a stack never takes more than the bubble\'s max content width '
        'less the media inset a side, so its rows and their options stay '
        'inside the bubble', () {
      final block = _stack(
        _android,
        _input([
          _file('a'),
          _image('b'),
        ], availableWidth: 420).withContentWidth(274),
      );
      expect(block.rect.width, 274 - 2 * 2);
      final first = _cell(block, 'a');
      final options = const MessageMediaPolicy.android().chrome.options
          .affordanceOf(block.cells.first, block)!;
      expect(options.iconRect.right, lessThanOrEqualTo(first.right));
    });

    test('a stack is min(list − 50 − avatar, 300) wide; rows meet, a row '
        'without a thumbnail giving up 6 at a side it shares, thumbnails '
        'touching, so every control and thumbnail keeps its size inside its '
        'row', () {
      final block = _stack(
        _androidPlain,
        _input([_file('a'), _image('b'), _file('c')]),
      );
      expect(block.rect.width, 300);
      // A lone row's 6 above the control, 3 below it.
      expect(_cell(block, 'a'), const Rect.fromLTWH(0, 0, 300, 53));
      expect(_row(block, 'a').leading, const Rect.fromLTWH(10, 6, 44, 44));
      // The 86 thumbnail is its row.
      expect(_cell(block, 'b'), const Rect.fromLTWH(0, 53, 300, 86));
      expect(_row(block, 'b').leading, const Rect.fromLTWH(0, 0, 86, 86));
      expect(_row(block, 'b').name.top, 8);
      // 7 above the control, a lone row's 6 below it, + 4 for the time.
      expect(_cell(block, 'c'), const Rect.fromLTWH(0, 139, 300, 61));
      expect(_row(block, 'c').leading, const Rect.fromLTWH(10, 7, 44, 44));
      expect(block.rect.height, 200);
      expect(_row(block, 'a').carriesTime, isFalse);
      expect(_row(block, 'c').carriesTime, isTrue);

      final narrow = _stack(
        _androidPlain,
        _input([_file('a'), _file('b')], showsAvatar: true),
      );
      expect(narrow.rect.width, 364 - 50 - 52);
    });
  });

  group('iOS', () {
    // The block sits 2 in from the bubble on every side, so a value from
    // the bubble's edge is 2 more than the block's.
    test('a single file without a thumbnail: the control 12 from the '
        'bubble\'s edge and 15 below its top, the text 64 from the edge, '
        '12 kept on the right', () {
      final block = _stack(_ios, _input([_file('f')]));
      final row = _row(block, 'f');
      // The text keeps the progress line's width (19 info glyphs of 6).
      expect(block.rect.width, 62 + 19 * 6 + 10);
      // 15 + 44 + 15 less the block's 2 + 2, and 4 for the time's line.
      expect(_cell(block, 'f').height, 70 + 4);
      expect(row.leading, const Rect.fromLTWH(10, 13, 44, 44));
      expect(row.infoText, '2.0 KB');
      // Name and info centred on the control, the info under the name − 1.
      expect(row.name.top, 35 - (20 - 1 + 16) / 2);
      expect(row.info.top, row.name.bottom - 1);
      expect(row.name.left, 62);
    });

    test('a thumbnail row: the 74 thumbnail 8 from the bubble\'s edge and '
        'its top, the text 95 from the edge, centred 2 under the '
        'thumbnail\'s centre; one name line without a thumbnail, two with '
        'one', () {
      final long = 'x' * 60;
      expect(
        _row(_stack(_ios, _input([_file('f', name: long)])), 'f').nameLines,
        1,
      );
      final block = _stack(
        _ios,
        _input([_file('i', name: long, mimeType: 'image/png')]),
      );
      final row = _row(block, 'i');
      expect(row.nameLines, 2);
      expect(row.leading, const Rect.fromLTWH(6, 6, 74, 74));
      expect(_cell(block, 'i').height, 85);
      expect(row.control.center, row.leading.center);
      expect(row.name.left, 93);
      final text = row.name.expandToInclude(row.info);
      expect(text.center.dy, row.leading.center.dy + 2);
    });

    test('consecutive files overlap 4: each row is its file\'s 15 + content '
        '+ 15 less 4, so rows meet in the block', () {
      final plain = _stack(_ios, _input([_file('a'), _file('b')]));
      expect(_cell(plain, 'b').top, 70);
      final pictures = _stack(
        _ios,
        _input([_image('a'), _image('b'), _image('c')]),
      );
      expect(_cell(pictures, 'b').top, 85);
      expect(_cell(pictures, 'c').top, 170);
      expect(_row(pictures, 'c').leading.top, 6);
      // 89 + 85 + 85 for the bubble, less its 2 + 2.
      expect(pictures.rect.height, 89 + 85 + 85 - 4);
    });

    // A picture sent as a file before its name and size arrive.
    MediaItem bare(String id) => MediaItem(
      id: MediaItemId(id),
      kind: MediaItemKind.file,
      descriptor: ContentDescriptor(
        key: ContentKey.document(id),
        mimeType: 'image/jpeg',
      ),
    );

    test('a file without a name reads the file kind, and its row keeps the '
        'name\'s width beside the thumbnail', () {
      final block = _stack(_ios, _input([bare('a'), bare('b'), bare('c')]));
      for (final id in ['a', 'b', 'c']) {
        expect(_row(block, id).nameText, 'File', reason: id);
        expect(_row(block, id).name.width, greaterThanOrEqualTo(40));
      }
      // The thumbnail's area (93), "File" (4 × 10), the trailing 10.
      expect(block.rect.width, 93 + 40 + 10);
    });

    test('a known size keeps the width of its progress line at its widest '
        '("999.5 MB / 999.5 MB"), so the row does not grow while it loads', () {
      final block = _stack(_ios, _input([_file('f')]));
      // 19 info glyphs of 6 outgrow the name "a.pdf" (50).
      expect(block.rect.width, 62 + 19 * 6 + 10);
      // Without a size there is nothing to reserve.
      final sizeless = _stack(_ios, _input([_file('f', byteSize: null)]));
      expect(sizeless.rect.width, 62 + 50 + 10);
    });

    test('the time beside the last thumbnail keeps its width: the row is at '
        'least the thumbnail\'s area, the time and the trailing 10', () {
      final block = _stack(
        _ios,
        _input([
          bare('a'),
          bare('b'),
        ], chrome: const MediaLayoutChrome(timeWidth: 60)),
      );
      expect(block.rect.width, 93 + 60 + 10);
      // A caption below takes the time: the name's width alone.
      final captioned = _stack(
        _ios,
        _input(
          [bare('a')],
          captionPosition: MediaCaptionPosition.below,
          chrome: const MediaLayoutChrome(timeWidth: 60),
        ),
      );
      expect(captioned.rect.width, 93 + 40 + 10);
    });

    test('Android and desktop keep their widths and an unnamed file keeps '
        'its empty name', () {
      expect(
        _stack(_androidPlain, _input([bare('a'), bare('b')])).rect.width,
        300,
      );
      expect(_stack(_desktop, _input([bare('a')])).rect.width, 268);
      expect(_row(_stack(_android, _input([bare('a')])), 'a').nameText, '');
      expect(_row(_stack(_desktop, _input([bare('a')])), 'a').nameText, '');
    });
  });

  group('desktop', () {
    test('a single file: at least 268 wide, padding (12, 8, 10, 8)', () {
      final block = _stack(_desktop, _input([_file('f')]));
      final row = _row(block, 'f');
      expect(block.rect.width, 268);
      expect(_cell(block, 'f').height, 60);
      expect(row.leading, const Rect.fromLTWH(12, 8, 44, 44));
      expect(row.name, const Rect.fromLTWH(67, 12, 268 - 77, 20));
      expect(row.info.top, 34);
      expect(row.link, isNull);
      expect(row.mirrorsInRtl, isTrue);
    });

    test('at most 430 wide, the name on one line', () {
      final block = _stack(
        _desktop,
        _input([_file('f', name: 'x' * 80)], availableWidth: 900),
      );
      expect(block.rect.width, 430);
      expect(_row(block, 'f').nameLines, 1);
    });

    test('a thumbnail row: 72 thumb, padding (6, 6, 10, 6), the link line '
        'at 55', () {
      final block = _stack(_desktop, _input([_thumbed('i')]));
      final row = _row(block, 'i');
      expect(_cell(block, 'i').height, 84);
      expect(row.leading, const Rect.fromLTWH(6, 6, 72, 72));
      expect(row.name.topLeft, const Offset(92, 11));
      expect(row.info.top, 31);
      expect(row.link, const Rect.fromLTWH(92, 55, 268 - 102, 16));
    });

    test('a stack takes the grouped paddings, its rows meeting, 3 more '
        'above and below it, and adds the extra line for views, signature or '
        'edited', () {
      final block = _stack(
        _desktop,
        _input([
          _file('a'),
          _thumbed('b'),
        ], chrome: const MediaLayoutChrome(hasFooterInfo: true)),
      );
      // 3 + the grouped (12, 5, 10, 5).
      expect(_cell(block, 'a'), const Rect.fromLTWH(0, 0, 268, 57));
      expect(_row(block, 'a').leading, const Rect.fromLTWH(12, 8, 44, 44));
      expect(_row(block, 'a').name.top, 12);
      expect(_row(block, 'a').info.top, 34);
      // The grouped (6, 3, 10, 3) + 3.
      expect(_cell(block, 'b'), const Rect.fromLTWH(0, 57, 268, 81));
      expect(_row(block, 'b').leading, const Rect.fromLTWH(6, 3, 72, 72));
      expect(_row(block, 'b').link?.top, 52);
      expect(block.footer, const Rect.fromLTWH(0, 138, 268, 13));
      expect(block.rect.height, 151);

      final quiet = _stack(_desktop, _input([_file('a'), _thumbed('b')]));
      expect(quiet.footer, isNull);
    });
  });

  group('row slots', () {
    // A disc row, a square thumbnail and a tall one: each row's control or
    // thumbnail is painted inside its own row and the stack, and over no
    // part of another row.
    final items = [
      _file('disc', name: 'notes.txt'),
      _file('square', name: 'diagram.svg', mimeType: 'image/svg+xml'),
      _file('tall', name: 'meadow.jpg', mimeType: 'image/jpeg'),
    ];
    for (final (name, policy) in [
      ('Android', _android),
      ('iOS', _ios),
      ('desktop', _desktop),
    ]) {
      test('$name: every thumbnail sits inside its row and the stack', () {
        final block = _stack(policy, _input(items));
        List<Rect> paintedOf(MediaCell cell) {
          final row = block.rowOf(cell.itemId)!;
          return [
            for (final rect in [row.leading, row.name, row.info])
              rect.shift(cell.rect.topLeft),
          ];
        }

        for (final cell in block.cells) {
          final leading = paintedOf(cell).first;
          expect(
            cell.rect.intersect(leading),
            leading,
            reason: '${cell.itemId} at $leading, its row ${cell.rect}',
          );
          expect(
            block.rect.intersect(leading),
            leading,
            reason: '${cell.itemId} at $leading, the stack ${block.rect}',
          );
          for (final other in block.cells) {
            if (other.itemId == cell.itemId) continue;
            for (final part in paintedOf(other)) {
              expect(
                leading.overlaps(part),
                isFalse,
                reason: '${cell.itemId} at $leading over ${other.itemId} $part',
              );
            }
          }
        }
      });
    }
  });

  group('captions', () {
    test('each file keeps its own caption slot under its row', () {
      final block = _stack(
        _androidPlain,
        _input(
          [_file('a'), _file('b')],
          fileCaptionHeights: {const MediaItemId('a'): 30},
        ),
      );
      // The first of two rows: 53 (a lone row's 6 above the control, the
      // grouped 3 below it).
      expect(_row(block, 'a').captionSlot, const Rect.fromLTWH(0, 53, 300, 30));
      expect(_row(block, 'b').captionSlot, isNull);
      // The next row starts under the caption.
      expect(_cell(block, 'b').top, 83);
    });

    test('the last file with its own caption does not carry the time', () {
      final block = _stack(
        _androidPlain,
        _input([_file('a')], fileCaptionHeights: {const MediaItemId('a'): 20}),
      );
      expect(_row(block, 'a').carriesTime, isFalse);
      expect(block.rect.height, 56 + 20);
    });
  });

  group('strings', () {
    test('the size and the info line come from the input\'s strings', () {
      final russian = _input([_file('f')]).copyWith(
        text: _text.copyWith(strings: ChromeStringsPresets.russian.media),
      );
      expect(_row(_stack(_android, russian), 'f').infoText, '2.0 КБ PDF');
    });

    test('English sizes', () {
      final strings = MediaScopes.strings;
      expect(strings.size(512), '512 B');
      expect(strings.size(1536), '1.5 KB');
      expect(strings.size(3 * 1024 * 1024), '3.0 MB');
      expect(strings.size(5 * 1024 * 1024 * 1024 ~/ 4), '1.25 GB');
      expect(strings.fileProgress('1.0 MB', '3.0 MB'), '1.0 MB / 3.0 MB');
      expect(strings.fileInfo(null, 'ZIP'), 'ZIP');
      expect(MediaFileStackPolicy.extensionOf('archive.tar.gz'), 'GZ');
      expect(MediaFileStackPolicy.extensionOf('.hidden'), isNull);
      expect(MediaFileStackPolicy.extensionOf('README'), isNull);
    });
  });

  group('policy', () {
    test('copyWith replaces one value and keeps the rest', () {
      const base = MediaFileStackPolicy.android();
      final changed = base.copyWith(pullUp: 9);
      expect(changed.pullUp, 9);
      expect(changed.pullUpWithThumbnail, base.pullUpWithThumbnail);
      expect(changed, isNot(base));
      expect(base.copyWith(), base);
    });

    test('a transition keeps each row\'s geometry and moves the footer', () {
      const chrome = MediaLayoutChrome(hasFooterInfo: true);
      final a = _desktop.layout(
        _input([_file('a'), _file('b')], chrome: chrome),
      );
      final b = _desktop.layout(
        _input([_file('a'), _file('b'), _file('c')], chrome: chrome),
      );
      final mid = MediaLayout.lerp(a, b, 0.5);
      final stack = mid.blocks.single as MediaBlock$FileStack;
      final end = b.blocks.single as MediaBlock$FileStack;
      final start = a.blocks.single as MediaBlock$FileStack;
      expect(stack.rows, end.rows);
      expect(stack.footer, Rect.lerp(start.footer, end.footer, 0.5));
    });

    test('a layout of files is a value', () {
      final input = _input([_file('a'), _image('b')]);
      expect(_android.layout(input), _android.layout(input));
    });
  });

  group('diagnostics', () {
    test('a file stack reports layoutComputed and no file name', () {
      final recorder = RecordingDiagnostics.install();
      _android.layout(
        _input([
          _file('a', name: 'private-report.pdf'),
          MediaItem(
            id: const MediaItemId('c'),
            kind: const MediaItemKind.custom('poll'),
            descriptor: const ContentDescriptor(
              key: ContentKey.document('c'),
              fileName: 'private-poll.bin',
            ),
          ),
        ]),
      );
      expect(
        recorder.whereOp(MediaOp.layoutComputed).single.fields,
        containsPair('blocks', 'fileStack'),
      );
      expect(recorder.whereOp(MediaOp.unknownKind), hasLength(1));
      for (final event in recorder.events) {
        for (final value in event.fields.values) {
          expect('$value', isNot(contains('private')));
        }
      }
    });
  });
}

extension on MediaLayoutInput {
  MediaLayoutInput withContentWidth(double width) => MediaLayoutInput(
    text: _text,
    items: items,
    availableWidth: availableWidth,
    maxContentWidth: width,
    captionPosition: captionPosition,
    captionWidth: captionWidth,
    correlation: correlation,
  );
}
