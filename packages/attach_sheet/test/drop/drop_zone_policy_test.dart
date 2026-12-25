/// The cards a drag gets: what it carries against who shows the cards.
///
/// **Seam:** [DropContent.of] and [DropZonePolicy.zonesFor], as a host with a
/// UI of its own calls them.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';

DropOffer _files(List<String> names, {int size = 10}) => DropOffer(
  types: const ['public.file-url'],
  items: [
    for (final name in names)
      DropOfferItem(name: name, size: size, isFolder: false),
  ],
);

DropOffer _typed(List<String?> types) => DropOffer(
  types: const ['Files'],
  items: [for (final type in types) DropOfferItem(mimeType: type)],
);

const _folder = DropOfferItem(name: 'box', isFolder: true);

final _photo = _files(['a.jpg']);
final _photos = _files(['a.jpg', 'b.PNG', 'c.heic']);
final _media = _files(['a.jpg', 'b.mov']);
final _mixed = _files(['a.jpg', 'b.pdf']);
final _pdf = _files(['b.pdf']);
const _oneFolder = DropOffer(items: [_folder]);
const _untold = DropOffer();
const _pending = DropOffer(items: [DropOfferItem()]);
const _bitmap = DropOffer(
  hasFiles: false,
  items: [DropOfferItem(mimeType: 'image/png', isLocalFile: false)],
);
const _link = DropOffer(
  types: ['public.url'],
  hasFiles: false,
  items: [DropOfferItem(isLocalFile: false)],
);

DropOffer _promised(String? name) => DropOffer(
  items: [DropOfferItem(name: name, isLocalFile: false, isPromised: true)],
);

void main() {
  group('what a drag carries', () {
    final table = <String, (DropOffer, DropContent)>{
      'a link': (_link, DropContent.none),
      'nothing told, no files': (
        const DropOffer(hasFiles: false),
        DropContent.none,
      ),
      'a file beside a link': (
        const DropOffer(
          items: [
            DropOfferItem(name: 'a.jpg'),
            DropOfferItem(isLocalFile: false),
          ],
        ),
        DropContent.none,
      ),
      'a picture without a file': (_bitmap, DropContent.bitmap),
      'an animation without a file': (
        const DropOffer(
          items: [DropOfferItem(mimeType: 'image/gif', isLocalFile: false)],
        ),
        DropContent.bitmap,
      ),
      'a picture its source writes later': (
        _promised('cat.jpg'),
        DropContent.bitmap,
      ),
      'an attachment its source writes later': (
        _promised('a.pdf'),
        DropContent.file,
      ),
      'a promised file of no told name': (_promised(null), DropContent.unknown),
      'a picture without a file beside a photo': (
        DropOffer(items: [..._bitmap.items!, ..._photo.items!]),
        DropContent.photos,
      ),
      'one folder': (_oneFolder, DropContent.folder),
      'a folder among others': (
        const DropOffer(
          items: [
            _folder,
            DropOfferItem(name: 'a.jpg'),
          ],
        ),
        DropContent.none,
      ),
      'files, untold how many': (_untold, DropContent.unknown),
      'an item not told of yet': (_pending, DropContent.unknown),
      'one photo': (_photo, DropContent.photos),
      'photos': (_photos, DropContent.photos),
      'a photo and a video': (_media, DropContent.media),
      'one video': (_files(['a.mp4']), DropContent.media),
      'a GIF': (_files(['a.gif']), DropContent.media),
      'a GIF among photos': (_files(['a.jpg', 'b.gif']), DropContent.media),
      'photos and a PDF': (_mixed, DropContent.files),
      'two PDFs': (_files(['a.pdf', 'b.pdf']), DropContent.files),
      'one PDF': (_pdf, DropContent.file),
      'one song': (_files(['a.mp3']), DropContent.file),
      'a file of no known kind': (_files(['notes']), DropContent.file),
      'one of them too large': (
        const DropOffer(
          items: [
            DropOfferItem(name: 'a.jpg', size: 10),
            DropOfferItem(name: 'b.jpg', size: 101),
          ],
        ),
        DropContent.none,
      ),
    };
    for (final MapEntry(key: name, value: (offer, content)) in table.entries) {
      test('$name: ${content.name}', () {
        expect(DropContent.of(offer, maxFileBytes: 100), content);
      });
    }

    test('what cannot be sent has a reason to tell; a link has none', () {
      const folder = DropOffer(
        items: [
          _folder,
          DropOfferItem(name: 'a.jpg'),
        ],
      );
      const large = DropOffer(items: [DropOfferItem(name: 'a.jpg', size: 101)]);
      expect(DropContent.refusalOf(_link, maxFileBytes: 100), null);
      expect(
        DropContent.refusalOf(folder, maxFileBytes: 100),
        DropRefusal.notAFile,
      );
      expect(
        DropContent.refusalOf(large, maxFileBytes: 100),
        DropRefusal.tooLarge,
      );
    });

    test('without a ceiling no size is too large', () {
      expect(
        DropContent.of(_files(['a.jpg'], size: 1 << 40)),
        DropContent.photos,
      );
    });
  });

  group('the cards', () {
    const uncompressed = (
      'Drop images here',
      'to send them without compression',
      DropMeaning.files,
    );
    const quick = (
      'Drop photos here',
      'to send them in a quick way',
      DropMeaning.media,
    );
    const documents = (
      'Drop files here',
      'to send them as documents',
      DropMeaning.files,
    );
    const asMedia = (
      'Drop photos and videos',
      'to send them as media files',
      DropMeaning.media,
    );
    const picture = (
      'Drop images here',
      'to send them in a quick way',
      DropMeaning.media,
    );
    const anyQuick = (
      'Drop files here',
      'to send them in a quick way',
      DropMeaning.media,
    );
    const folder = (
      'Drop folder here',
      'to send all its files',
      DropMeaning.files,
    );
    const webFiles = (
      'Drop files here to send them',
      'without compression',
      DropMeaning.files,
    );
    const webMedia = (
      'Drop files here to send them',
      'in a quick way',
      DropMeaning.media,
    );
    const addOne = ('Add item', null, DropMeaning.add);
    const addMore = ('Add items', null, DropMeaning.add);

    final offers = <String, DropOffer>{
      'nothing to take': _link,
      'a picture without a file': _bitmap,
      'one folder': _oneFolder,
      'one photo': _photo,
      'photos': _photos,
      'photos and videos': _media,
      'mixed files': _mixed,
      'one file': _pdf,
      'untold': _untold,
      'one of an untold type': _typed([null]),
    };
    // One row per policy, one entry per offer above.
    final tables =
        <String, (DropZonePolicy, List<List<(String, String?, DropMeaning)>>)>{
          'desktop': (
            const DropZonePolicy.desktop(),
            [
              [],
              [picture],
              [folder],
              [uncompressed, quick],
              [uncompressed, quick],
              [documents, asMedia],
              [documents],
              [documents],
              [documents, anyQuick],
              [documents, anyQuick],
            ],
          ),
          'web': (
            const DropZonePolicy.web(),
            [
              [],
              [webMedia],
              [webFiles],
              [webFiles, webMedia],
              [webFiles, webMedia],
              [webFiles, webMedia],
              [webFiles, webMedia],
              [webFiles],
              [webFiles, webMedia],
              [webFiles],
            ],
          ),
          'an open box that sends media': (
            const DropZonePolicy.openBox(sendsMedia: true),
            [
              [],
              [picture],
              [folder],
              [picture],
              [picture],
              [picture],
              [documents],
              [documents],
              [documents],
              [documents],
            ],
          ),
          'an open box that sends documents': (
            const DropZonePolicy.openBox(sendsMedia: false),
            [
              [],
              [documents],
              [folder],
              [documents],
              [documents],
              [documents],
              [documents],
              [documents],
              [documents],
              [documents],
            ],
          ),
          "the web's open box": (
            const DropZonePolicy.openBoxWeb(),
            [
              [],
              [addOne],
              [addOne],
              [addOne],
              [addMore],
              [addMore],
              [addMore],
              [addOne],
              [addMore],
              [addOne],
            ],
          ),
          'an edited message': (
            const DropZonePolicy.edit(),
            [
              [],
              [picture],
              [],
              [uncompressed, quick],
              [uncompressed, quick],
              [documents, asMedia],
              [documents],
              [documents],
              [documents, anyQuick],
              [documents, anyQuick],
            ],
          ),
          'refused': (
            const DropZonePolicy.none(),
            [for (final _ in offers.keys) []],
          ),
        };
    for (final MapEntry(key: name, value: (policy, rows)) in tables.entries) {
      for (final (index, MapEntry(key: what, value: offer))
          in offers.entries.indexed) {
        test('$name, $what', () {
          final zones = policy.zonesFor(
            DropContent.of(offer),
            offer: offer,
            strings: ChromeStringsPresets.english.attach.drop,
          );
          expect([
            for (final zone in zones) (zone.title, zone.subtitle, zone.meaning),
          ], rows[index]);
          expect(
            {for (final zone in zones) zone.id},
            hasLength(zones.length),
            reason: 'ids tell the cards apart',
          );
        });
      }
    }
  });

  test('each family has its own; the phones have none', () {
    const desktop = AttachSheetPolicy.desktop();
    const web = AttachSheetPolicy.web();
    expect(desktop.dropZones, const DropZonePolicy.desktop());
    expect(web.dropZones, const DropZonePolicy.web());
    expect(
      const AttachSheetPolicy.android().dropZones,
      const DropZonePolicy.none(),
    );
    expect(
      desktop.boxDropZones(sendsMedia: true),
      const DropZonePolicy.openBox(sendsMedia: true),
    );
    expect(
      web.boxDropZones(sendsMedia: true),
      const DropZonePolicy.openBoxWeb(),
    );
  });
}
