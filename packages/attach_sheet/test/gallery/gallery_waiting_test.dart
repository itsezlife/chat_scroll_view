/// The states without a grid that no access decides: the prompt up, the
/// albums being read, a read that failed, the chat's rights; and what of the
/// page follows them (the pinned title, the camera cell, the pictures).
///
/// **Seam:** `GalleryPage.create` and `FilesPage.create` in the paged sheet
/// ([GalleryRig]) over mpx's fakes, observed through where things stand, what
/// a drag on them does to the sheet, and what the library is asked.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import 'gallery_rig.dart';

const _policies = [
  ('Android', AttachSheetPolicy.android()),
  ('iOS', AttachSheetPolicy.ios()),
];

const _phones = [Size(360, 640), Size(390, 844)];

void main() {
  final loading = GalleryRig.key('attach-gallery-loading');
  final spinner = find.byType(ChromeSpinner);
  final text = GalleryRig.key('attach-gallery-access-text');
  final button = GalleryRig.key('attach-gallery-allow-access');
  final picture = GalleryRig.key('attach-gallery-access-picture');
  final placeholder = GalleryRig.key('attach-gallery-camera-placeholder');

  for (final place in GalleryPlace.values) {
    for (final (name, policy) in _policies) {
      group('$name, ${place.name}:', () {
        for (final size in _phones) {
          testWidgets('the prompt up, at ${size.width}x${size.height}: a '
              'spinner where the sheet shows it, moving with it', (
            tester,
          ) async {
            final rig = GalleryRig(
              tester,
              library: FakeMediaLibrary(
                access: LibraryAccess.notDetermined,
                grantOnRequest: LibraryAccess.notDetermined,
              ),
              place: place,
              policy: policy,
              size: size,
            );
            await rig.open();
            expect(rig.library.requestAccessCalls, 1);
            await rig.expectMovesWith(spinner, [spinner]);
            expect(loading, findsOneWidget);
          });

          testWidgets('the albums being read, at ${size.width}x'
              '${size.height}: the same spinner, then the grid', (
            tester,
          ) async {
            final read = Completer<void>();
            final rig = GalleryRig(
              tester,
              library: FakeMediaLibrary(assets: 9)..albumsHeld = read.future,
              place: place,
              policy: policy,
              size: size,
            );
            await rig.open();
            await rig.expectMovesWith(spinner, [spinner]);
            read.complete();
            await rig.run();
            expect(loading, findsNothing);
            expect(GalleryRig.cell(0), findsOneWidget);
          });

          testWidgets('a failed read, at ${size.width}x${size.height}: its '
              'words and a retry, whole, moving with the sheet', (
            tester,
          ) async {
            final rig = GalleryRig(
              tester,
              library: FakeMediaLibrary(assets: 9)
                ..albumsError = Exception('no'),
              place: place,
              policy: policy,
              size: size,
            );
            await rig.open();
            expect(tester.takeException(), isException);
            expect(spinner, findsNothing);
            expect(
              find.text("Couldn't load your photos and videos"),
              findsOneWidget,
            );
            expectChromeText(
              tester,
              within: GalleryRig.key('attach-gallery-access'),
            );
            await rig.expectMovesWith(text, [text, button]);
          });
        }

        testWidgets('a burst on the retry reads once, and the grid comes', (
          tester,
        ) async {
          final rig = GalleryRig(
            tester,
            library: FakeMediaLibrary(assets: 9)..albumsError = Exception('no'),
            place: place,
            policy: policy,
          );
          await rig.open();
          expect(tester.takeException(), isException);
          rig.expectInk(button);
          final reads = rig.library.albumsCalls;
          await rig.burst(button);
          await rig.run();
          expect(tester.takeException(), isException);
          expect(rig.library.albumsCalls, reads + 1);

          rig.library.albumsError = null;
          await tester.tap(button);
          await rig.run();
          expect(GalleryRig.cell(0), findsOneWidget);
        });

        testWidgets('the host draws the picture of a state, or leaves the '
            'stock glyph', (tester) async {
          final seen = <LibraryPickerStatus>[];
          final rig = GalleryRig(
            tester,
            library: FakeMediaLibrary(access: LibraryAccess.denied),
            place: place,
            policy: policy,
            camera: false,
            picture: (context, status) {
              seen.add(status);
              return switch (status) {
                LibraryPickerDenied() => const SizedBox.expand(
                  key: ValueKey('host-picture'),
                ),
                _ => null,
              };
            },
          );
          await rig.open();
          expect(seen.last, isA<LibraryPickerDenied>());
          final host = GalleryRig.key('host-picture');
          expect(
            tester.getSize(host),
            Size.square(policy.galleryStyle.state.pictureExtent),
          );
          expect(
            tester.getRect(host).bottom,
            lessThan(tester.getRect(text).top),
          );
          rig.expectWhole([host, text, button], 'at rest');

          rig.library.setAccess(LibraryAccess.restricted);
          await rig.run();
          expect(
            find.descendant(of: picture, matching: find.byType(ChromeIcon)),
            findsOneWidget,
          );
        });

        testWidgets('on a short screen the picture gives way to the words and '
            'the buttons', (tester) async {
          final rig = GalleryRig(
            tester,
            library: FakeMediaLibrary(access: LibraryAccess.denied),
            place: place,
            policy: policy,
            size: const Size(360, 560),
          );
          await rig.open();
          rig.expectWhole([text, button], 'at rest');
          if (picture.evaluate().isNotEmpty) {
            expect(tester.getSize(picture).height, lessThan(110));
          }
        });

        testWidgets('the grid takes every colour from a light theme', (
          tester,
        ) async {
          final rig = GalleryRig(
            tester,
            library: FakeMediaLibrary(assets: 9),
            place: place,
            policy: policy,
          );
          await rig.open();
          final tokens = tester
              .widget<LibraryPicker>(find.byType(LibraryPicker))
              .tokens;
          const palette = ChromePalette.light();
          // The words and what lies behind them.
          expect(tokens.text.color, palette.onSurface);
          expect(tokens.title.color, palette.onSurface);
          expect(tokens.secondaryText.color, palette.onSurfaceMuted);
          expect(tokens.buttonText?.color, palette.onAccent);
          expect(tokens.checkNumber.color, palette.onAccent);
          expect(tokens.accent, palette.accent);
          expect(tokens.checkFill, palette.accent);
          for (final (what, fill) in [
            ('background', tokens.background),
            ('cell placeholder', tokens.cellPlaceholder),
            ('camera slot', tokens.cameraSlotBackground),
            ('banner', tokens.bannerFill),
            ('menu', tokens.menuFill),
          ]) {
            final shown = Color.alphaBlend(fill, tokens.background);
            expect(shown.computeLuminance(), greaterThan(0.5), reason: what);
          }
        });
      });
    }
  }

  group('a chat that lets nothing in', () {
    AttachCapabilities denied(List<MediaKind> kinds) => AttachCapabilities(
      capabilities: FakeChatCapabilitiesSource()
        ..update(
          sending: SendingCapabilities(
            media: SendableMedia(
              allowed: MediaKindSet.all.without(MediaKindSet.of(kinds)),
            ),
          ),
        ),
      chatId: 'c1',
      feedback: RecordingCapabilityFeedback(
        texts: const {
          CapabilityAction.sendPhoto: 'No photos here',
          CapabilityAction.sendFile: 'No files here',
        },
      ),
    );
    final words = GalleryRig.key('attach-denied-text');

    for (final size in _phones) {
      for (final (name, policy, place, kinds) in [
        (
          'Android, photos and videos',
          const AttachSheetPolicy.android(),
          GalleryPlace.page,
          [MediaKind.photo, MediaKind.video],
        ),
        (
          'Android, files',
          const AttachSheetPolicy.android(),
          GalleryPlace.files,
          [MediaKind.file],
        ),
        (
          'iOS, files',
          const AttachSheetPolicy.ios(),
          GalleryPlace.files,
          [MediaKind.file],
        ),
      ]) {
        testWidgets('$name, at ${size.width}x${size.height}: the reason stands '
            'where the sheet shows it and moves with it', (tester) async {
          final rig = GalleryRig(
            tester,
            library: FakeMediaLibrary(assets: 9),
            place: place,
            policy: policy,
            size: size,
            capabilities: denied(kinds),
          );
          await rig.open();
          expect(words, findsOneWidget);
          await rig.expectMovesWith(words, [words]);
        });
      }
    }

    testWidgets('its pinned bar names the page, with no album to choose', (
      tester,
    ) async {
      final rig = GalleryRig(
        tester,
        library: FakeMediaLibrary(assets: 9),
        capabilities: denied([MediaKind.photo, MediaKind.video]),
      );
      await rig.open();
      expect(GalleryRig.key('attach-gallery-title'), findsOneWidget);
      expect(find.byType(LibraryAlbumSwitcher), findsNothing);
    });
  });

  for (final (name, policy) in _policies) {
    testWidgets('$name: the album switcher goes with the access and comes '
        'back with it', (tester) async {
      final rig = GalleryRig(
        tester,
        library: FakeMediaLibrary(assets: 9),
        policy: policy,
      );
      await rig.open();
      final switcher = find.byType(LibraryAlbumSwitcher);
      expect(switcher, findsOneWidget);
      rig.expectInk(switcher);

      rig.library.setAccess(LibraryAccess.denied);
      await rig.run();
      expect(switcher, findsNothing);
      expect(tester.takeException(), isNull);

      rig.library.setAccess(LibraryAccess.full);
      await rig.run();
      expect(switcher, findsOneWidget);
    });
  }

  group('the camera cell', () {
    final live = GalleryRig.key('attach-gallery-camera-icon');

    testWidgets('no picture yet: the camera icon in the corner of its cell, '
        'never a blank cell', (tester) async {
      for (final (policy, top, end) in [
        (const AttachSheetPolicy.android(), 7.0, 7.0),
        (const AttachSheetPolicy.ios(), 2.0, 3.0),
      ]) {
        final rig = GalleryRig(
          tester,
          library: FakeMediaLibrary(assets: 9),
          policy: policy,
        );
        await rig.open();
        final cell = tester.getRect(placeholder);
        final icon = tester.getRect(live);
        expect(cell.height, greaterThan(100));
        expect(icon.top - cell.top, closeTo(top, 0.3));
        expect(cell.right - icon.right, closeTo(end, 0.3));
        expect(icon.width, closeTo(24, 1));
        await tester.pumpWidget(const SizedBox());
        await rig.run();
      }
    });

    testWidgets('a long press opens the system camera, a burst of taps '
        'one camera; no ink', (tester) async {
      final rig = GalleryRig(tester, library: FakeMediaLibrary(assets: 9));
      await rig.open();
      expect(
        find.ancestor(of: placeholder, matching: find.byType(ChromeInk)),
        findsNothing,
      );
      final cell = tester.getCenter(placeholder);
      await tester.longPressAt(cell);
      await tester.pump();
      expect(rig.intake.captureRequests, hasLength(1));
      await rig.run();
      await rig.burst(placeholder);
      await rig.run();
      expect(find.byType(CameraCaptureSurface), findsOneWidget);
    });

    testWidgets('denied on Android: a row from side to side in its place, '
        'and a burst on it asks for the camera once', (tester) async {
      final rig = GalleryRig(
        tester,
        library: FakeMediaLibrary(assets: 9),
        sessions: FakeCameraSessions(allowed: false),
      );
      await rig.open();
      final row = GalleryRig.key('attach-gallery-banner-camera');
      final button = GalleryRig.key('attach-gallery-banner-camera-action');
      expect(placeholder, findsNothing);
      expect(tester.getSize(row), const Size(390, 56));
      expect(tester.getRect(button).left, 10);
      expect(tester.getSize(button), const Size(370, 44));
      rig.expectInk(button);
      await rig.burst(button);
      expect(rig.intake.captureRequests, hasLength(1));
    });
  });

  group('Allow access on Android', () {
    testWidgets('after one refusal prompts again; refused again it stays, and '
        'then leads to the settings', (tester) async {
      final rig = GalleryRig(
        tester,
        library: FakeMediaLibrary(
          access: LibraryAccess.denied,
          grantOnRequest: LibraryAccess.denied,
          promptsLeft: 1,
        ),
      );
      await rig.open();
      await rig.burst(button);
      await rig.run();
      expect(rig.library.requestAccessCalls, 1);
      expect(rig.library.openSettingsCalls, 0);
      await tester.tap(button);
      await rig.run();
      expect(rig.library.openSettingsCalls, 1);
    });
  });

  group('the overflow button', () {
    final overflow = GalleryRig.key('attach-overflow');

    testWidgets('iOS: is not there with nothing selected, and comes with a '
        'pick', (tester) async {
      final rig = GalleryRig(
        tester,
        library: FakeMediaLibrary(assets: 9),
        policy: const AttachSheetPolicy.ios(),
      );
      await rig.open();
      expect(overflow, findsNothing);
      await tester.tapAt(
        tester.getTopRight(GalleryRig.cell(0)) + const Offset(-10, 10),
      );
      await rig.run();
      expect(overflow, findsOneWidget);
    });

    testWidgets('Android: is there throughout', (tester) async {
      final rig = GalleryRig(tester, library: FakeMediaLibrary(assets: 9));
      await rig.open();
      expect(overflow, findsWidgets);
    });
  });

  testWidgets('a burst on a picture of the selected-items preview opens one '
      'viewer', (tester) async {
    final rig = GalleryRig(tester, library: FakeMediaLibrary(assets: 9));
    await rig.open();
    for (final i in [0, 1]) {
      await tester.tapAt(
        tester.getTopRight(GalleryRig.cell(i)) + const Offset(-10, 10),
      );
      await rig.run();
    }
    final count = GalleryRig.key('attach-selection-header-tap');
    rig.expectInk(count);
    expect(tester.widget<ChromeInk>(count).onTap, isNotNull);
    await tester.tap(count);
    await rig.run();
    final preview = find.byType(PickerSelectionPreview);
    final item = tester.getRect(preview).topLeft + const Offset(60, 120);
    // Within one frame: the first has not covered the second's place yet.
    await tester.tapAt(item);
    await tester.tapAt(item);
    await rig.run();
    expect(GalleryRig.key('attach-viewer-slot'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await rig.run();
    expect(GalleryRig.key('attach-viewer-slot'), findsNothing);
  });

  test('a range past the cap is reported once until the next single '
      'toggle', () async {
    final reported = <AttachInteraction>[];
    final library = FakeMediaLibrary(assets: 9);
    addTearDown(library.dispose);
    final picker = AttachPickerSelection(
      selection: AttachSelection(
        policy: const AttachPolicy.ios(),
        limits: const AttachLimits(albumSize: 1, oneSend: true),
      ),
      source: library,
      onRefused: reported.add,
    );
    final album = (await picker.library.albums()).first;
    await picker.library.page(album.id, offset: 0, limit: 9);
    final keys = [
      for (var i = 0; i < 6; i++)
        LibraryKeys.libraryKeyOf(FakeMediaLibrary.assetAt(i)),
    ];
    picker
      ..toggle(keys[0])
      ..toggleRange([keys[1], keys[2]], to: true)
      ..toggleRange([keys[3]], to: true);
    expect(reported, hasLength(1));
    picker.toggle(keys[4]);
    expect(reported, hasLength(2));
    expect(picker.toggleRange([keys[5]], to: true), hasLength(1));
    expect(reported, hasLength(2));
  });

  testWidgets('one pick: the count text opens nothing and shows no press', (
    tester,
  ) async {
    final rig = GalleryRig(tester, library: FakeMediaLibrary(assets: 9));
    await rig.open();
    await tester.tapAt(
      tester.getTopRight(GalleryRig.cell(0)) + const Offset(-10, 10),
    );
    await rig.run();
    expect(
      tester
          .widget<ChromeInk>(GalleryRig.key('attach-selection-header-tap'))
          .onTap,
      isNull,
    );
  });
}
