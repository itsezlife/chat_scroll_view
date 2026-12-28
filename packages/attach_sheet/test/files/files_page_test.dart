/// The Files page: mpx's file browser in the attach sheet, joined to the
/// open's selection and panel.
///
/// **Seam:** `FilesPage.create` in the paged sheet ([PagesRig]) over mpx's
/// fakes, observed through what the page draws, the attach selection, the
/// outcome and the host's interactions.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:attach_sheet/src/page/attach_tab_bar.dart' show AttachTabBar;
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import '../page/pages_rig.dart';

final class _Host extends AttachSheetHost {
  final interactions = <AttachInteraction>[];

  @override
  void interaction(AttachInteraction interaction) =>
      interactions.add(interaction);
}

/// A system file picker that does not open.
final class _BrokenIntake implements FileIntake {
  const _BrokenIntake();

  @override
  bool get canCaptureWithSystemCamera => false;

  @override
  Future<List<IntakeFile>> pickFiles({
    IntakeFilter filter = IntakeFilter.allFiles,
    bool multiple = true,
  }) async => throw StateError('no picker');

  @override
  Future<IntakeFile?> captureWithSystemCamera(IntakeCaptureKind kind) async =>
      null;
}

IntakeFile _file(String name, {int size = 1000, String? mime}) => IntakeFile(
  source: IntakeSource.path('/files/$name'),
  name: name,
  size: size,
  mimeType: mime,
  modified: DateTime(2026, 1, 9),
);

const _device = FileRoot(
  id: FileRootId('device'),
  kind: FileRootKind.deviceStorage,
  reach: FileReach.walked(),
);

const _gallery = FileRoot(
  id: FileRootId('gallery'),
  kind: FileRootKind.gallery,
  reach: FileReach.mediaLibrary(),
);

const _system = FileRoot(
  id: FileRootId('system'),
  kind: FileRootKind.systemFiles,
  reach: FileReach.systemPicker(),
);

const _docs = FileEntry$Folder(name: 'Docs', path: FolderPath('Docs'));

const _android = AttachSheetPolicy.android();
const _ios = AttachSheetPolicy.ios();

void main() {
  late FakeFileIntake intake;
  late FakeFileSource source;
  late FakeRecentFiles recent;
  late FakeMediaLibrary library;
  late PlaybackClock clock;
  late AssetCacheScope scope;
  late _Host host;

  setUp(() {
    intake = FakeFileIntake();
    source = FakeFileSource()
      ..addRoot(_device)
      ..addRoot(_gallery)
      ..addRoot(_system)
      ..setLevel(_device.id, FolderPath.top, [
        _docs,
        FileEntry.file(_file('notes.txt')),
      ])
      ..setLevel(_device.id, _docs.path, [FileEntry.file(_file('report.pdf'))]);
    recent = FakeRecentFiles(files: [_file('a.pdf'), _file('b.pdf')]);
    library = FakeMediaLibrary(assets: 40);
    clock = PlaybackClock(ticks: ManualPlaybackTickSource());
    scope = AssetCacheScope(producer: FakeAssetProducer(), clock: clock);
    host = _Host();
  });
  tearDown(() async {
    scope.dispose();
    clock.dispose();
    await source.dispose();
    await library.dispose();
  });

  Future<PagesRig> open(
    WidgetTester tester, {
    AttachSheetPolicy policy = _android,
    AttachLimits limits = const AttachLimits(),
    AttachPageId initial = AttachPageId.files,
    AttachPage? gallery,
    FileIntake? otherIntake,
    bool withLibrary = true,
    bool settle = true,
    FileSearchSource? search,
    FilesNoticeBuilder? notice,
    FilesNoticePicture? noticePicture,
    AttachCapabilities? capabilities,
    content.RichText caption = content.RichText.empty,
    Size size = const Size(400, 800),
    Set<String> unreadable = const {},
  }) async {
    final rig = await PagesRig.open(
      tester,
      policy: policy,
      attachPolicy: identical(policy, _ios)
          ? const AttachPolicy.ios()
          : const AttachPolicy.android(),
      limits: limits,
      host: host,
      initial: initial,
      initialCaption: caption,
      capabilities: capabilities,
      settle: false,
      size: size,
      wrap: (app) => AssetCacheProvider(scope: scope, child: app),
      pages: [
        gallery ?? rowsPage('gallery'),
        FilesPage.create(
          source: source,
          intake: otherIntake ?? intake,
          recents: [recent],
          search: search,
          library: withLibrary ? library : null,
          notice: notice,
          noticePicture: noticePicture,
          // The rig's files are nowhere on the disk.
          opens: (file) => !unreadable.contains(file.name),
          label: 'File',
          icon: const SizedBox(width: 24, height: 24),
        ),
      ],
    );
    if (settle) await tester.pumpAndSettle();
    return rig;
  }

  final browser = find.byKey(const ValueKey('attach-files-browser'));
  final header = find.byKey(const ValueKey('attach-files-header'));
  final field = find.byKey(const ValueKey('attach-files-search'));
  final input = find.byType(EditableText);

  Finder inHeader(String text) =>
      find.descendant(of: header, matching: find.text(text));
  Finder button(String label) => find.descendant(
    of: header,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == label,
    ),
  );

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  // Android's back.
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  bool isSelected(WidgetTester tester, String name) => tester
      .widget<FileRow>(
        find.ancestor(of: find.text(name), matching: find.byType(FileRow)),
      )
      .selected;

  double tabsShown(WidgetTester tester) => tester
      .widget<GlassSurface>(find.byKey(const ValueKey('attach-tab-bar-glass')))
      .opacity;

  bool sheetIsOpen() =>
      find.byKey(const ValueKey('attach-sheet')).evaluate().isNotEmpty;

  // The gallery level's cells, by library key.
  Finder cell(int index) => find.byKey(
    ValueKey<MediaKey>(
      LibraryKeys.libraryKeyOf(FakeMediaLibrary.assetAt(index)),
    ),
  );

  group('the system file picker', () {
    testWidgets('its files join the selection as files and audio', (
      tester,
    ) async {
      final rig = await open(tester);
      intake.enqueuePick([
        _file('report.pdf', mime: 'application/pdf'),
        _file('song.mp3', mime: 'audio/mpeg'),
        _file('photo.jpg', mime: 'image/jpeg'),
      ]);

      await tap(tester, find.text('Choose from Files'));

      expect(intake.pickRequests.single.multiple, isTrue);
      expect(rig.selection.items.map((i) => i.kind), [
        AttachKind.file,
        AttachKind.audio,
        AttachKind.file,
      ]);
      expect(
        rig.selection.items.first.source,
        const AttachSource.file('/files/report.pdf'),
      );
      expect(rig.selection.items.first.facts.byteSize, 1000);
      expect(sheetIsOpen(), isTrue);
    });

    testWidgets('single select asks for one file and sends it', (tester) async {
      final rig = await open(
        tester,
        limits: const AttachLimits(singleSelect: true),
      );
      intake.enqueuePick([_file('one.pdf')]);
      await tap(tester, find.text('Choose from Files'));

      expect(intake.pickRequests.single.multiple, isFalse);
      expect(
        (rig.outcome! as AttachOutcome$Send).request.items.single.facts.name,
        'one.pdf',
      );
    });

    testWidgets('an oversize and an empty file are refused with an '
        'interaction each, the rest join', (tester) async {
      final rig = await open(
        tester,
        limits: const AttachLimits(fileSizeLimit: 500),
      );
      intake.enqueuePick([
        _file('big.zip', size: 501),
        _file('fits.txt', size: 500),
        _file('empty.txt', size: 0),
      ]);

      await tap(tester, find.text('Choose from Files'));

      expect(rig.selection.items.single.facts.name, 'fits.txt');
      expect(host.interactions, [
        const AttachInteraction.refused(AttachRefusal.fileTooLarge),
        const AttachInteraction.refused(AttachRefusal.emptyFile),
      ]);
    });

    testWidgets('a file that does not open is refused as such, the rest '
        'join', (tester) async {
      final rig = await open(tester, unreadable: {'locked.pdf'});
      intake.enqueuePick([_file('locked.pdf'), _file('fits.txt')]);
      await tap(tester, find.text('Choose from Files'));

      expect(rig.selection.items.single.facts.name, 'fits.txt');
      expect(host.interactions, [
        const AttachInteraction.refused(AttachRefusal.unreadable),
      ]);
    });

    testWidgets('one that does not open is told to the host', (tester) async {
      await open(tester, otherIntake: const _BrokenIntake());
      await tap(tester, find.text('Choose from Files'));
      expect(host.interactions, [const AttachInteraction.filesUnavailable()]);
    });
  });

  group('recent files', () {
    testWidgets('load behind placeholder rows, then toggle', (tester) async {
      final answer = Completer<void>();
      recent.hold = answer.future;
      final rig = await open(tester, settle: false);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FileRow), findsNothing);
      expect(find.text('Recent files'), findsOneWidget);

      answer.complete();
      await tester.pumpAndSettle();
      await tap(tester, find.text('b.pdf'));
      expect(rig.selection.items.single.facts.name, 'b.pdf');
      expect(isSelected(tester, 'b.pdf'), isTrue);

      await tap(tester, find.text('b.pdf'));
      expect(rig.selection.isEmpty, isTrue);
      expect(isSelected(tester, 'b.pdf'), isFalse);
    });

    testWidgets('are read again when the app is resumed', (tester) async {
      await open(tester);
      final asked = recent.requests.length;
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pumpAndSettle();
      expect(recent.requests.length, greaterThan(asked));
    });
  });

  group('one selection', () {
    testWidgets('files and Gallery picks share it, and a tab switch keeps '
        'it', (tester) async {
      final rig = await open(
        tester,
        initial: AttachPageId.gallery,
        gallery: GalleryPage.create(
          library: library,
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
      );
      // The tabs are away while something is selected, so the switch is asked
      // of the bar's model.
      Future<void> show(AttachPageId page) async {
        tester
            .widget<AttachTabBar>(find.byType(AttachTabBar))
            .model
            .select(page);
        await tester.pumpAndSettle();
      }

      await tester.tapAt(tester.getTopRight(cell(0)) + const Offset(-10, 10));
      await tester.pumpAndSettle();
      await show(AttachPageId.files);
      await tap(tester, find.text('a.pdf'));
      expect(rig.selection.items.map((i) => i.kind.isMedia), [true, false]);

      await show(AttachPageId.gallery);
      await show(AttachPageId.files);
      expect(rig.selection.length, 2);
      expect(isSelected(tester, 'a.pdf'), isTrue);
    });

    testWidgets('a photo of the gallery level joins as a file and goes '
        'through the panel', (tester) async {
      final rig = await open(tester);
      // Picked on the Gallery tab before: media, numbered first.
      rig.selection.toggle(
        AttachPickerSelection.itemOf(FakeMediaLibrary.assetAt(1)),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Gallery'));
      // The album switcher takes the header's title, in its colour.
      expect(
        find.descendant(of: header, matching: find.byType(FileGalleryTitle)),
        findsOneWidget,
      );
      expectChromeText(tester, within: header);
      final album = tester.renderObject<RenderParagraph>(
        find.descendant(of: header, matching: find.byType(RichText)).first,
      );
      expect(album.text.style?.color, const ChromePalette.light().onSurface);
      await tap(tester, cell(0));

      expect(rig.selection.items.map((i) => i.kind), [
        AttachKind.photo,
        AttachKind.file,
      ]);
      expect(rig.selection.items.last.source, isA<AttachSource$Library>());
      expect(
        find.descendant(of: cell(0), matching: find.text('2')),
        findsOneWidget,
      );

      await tap(tester, find.byType(AttachSendButton));
      expect(
        (rig.outcome! as AttachOutcome$Send).request.items.last.kind,
        AttachKind.file,
      );
    });

    testWidgets('without a library the gallery root is left out', (
      tester,
    ) async {
      await open(tester, withLibrary: false);
      expect(find.text('Gallery'), findsNothing);
      expect(find.text('Internal Storage'), findsOneWidget);
    });
  });

  group('deliver, where a tap sends at once', () {
    testWidgets('a tap selects the file and sends it once in a burst', (
      tester,
    ) async {
      final rig = await open(tester, policy: _ios);
      final row = tester.getCenter(find.text('a.pdf'));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(row);
      }
      await tester.pumpAndSettle();

      final request = (rig.outcome! as AttachOutcome$Send).request;
      expect(request.items.single.facts.name, 'a.pdf');
      expect(host.interactions, isEmpty);
    });

    testWidgets('a send refused leaves the file selected and the page '
        'picking', (tester) async {
      final rig = await open(
        tester,
        policy: _ios,
        limits: const AttachLimits(captionLength: 3),
        caption: content.RichText('too long'),
      );
      await tap(tester, find.text('a.pdf'));
      expect(host.interactions.single, isA<AttachInteraction$CaptionTooLong>());
      expect(rig.selection.items.single.facts.name, 'a.pdf');

      await tap(tester, find.text('b.pdf'));
      expect(rig.selection.length, 2);
    });

    testWidgets('a held file offers Select, which starts selecting', (
      tester,
    ) async {
      final rig = await open(tester, policy: _ios);
      await tester.longPress(find.text('a.pdf'));
      await tester.pumpAndSettle();
      final select = find.byKey(
        ChromeMenuRow.keyOf('attach-menu-files-select'),
      );
      expect(select, findsOneWidget);
      expectChromeText(tester, within: select);
      expect(rig.selection.isEmpty, isTrue);

      await tap(tester, select);
      expect(rig.selection.items.single.facts.name, 'a.pdf');
      await tap(tester, find.text('b.pdf'));
      expect(rig.selection.length, 2);
      expect(rig.outcome, isNull);
    });
  });

  group('header and back', () {
    testWidgets('a level raises the sheet, names itself, and back leaves the '
        'search, then the level, then the sheet', (tester) async {
      final rig = await open(tester);
      final rest = rig.top;
      await tap(tester, find.text('Internal Storage'));
      expect(rig.top, lessThan(rest));
      expect(inHeader('Internal Storage'), findsOneWidget);
      await tap(tester, find.text('Docs'));
      expect(inHeader('Docs'), findsOneWidget);
      expect(find.text('report.pdf'), findsOneWidget);

      await tap(tester, button('Search'));
      expect(find.byType(EditableText).hitTestable(), findsOneWidget);
      expect(inHeader('Docs'), findsNothing);

      await back(tester);
      expect(inHeader('Docs'), findsOneWidget);
      await back(tester);
      expect(inHeader('Internal Storage'), findsOneWidget);
      await tap(tester, button('Back'));
      expect(inHeader('Select File'), findsOneWidget);
      expect(sheetIsOpen(), isTrue);
      await back(tester);
      expect(rig.outcome, isA<AttachOutcome$Cancelled>());
    });

    testWidgets("the header's back is the only one, and at the root closes "
        'the sheet as its close button does', (tester) async {
      final rig = await open(tester);
      await tap(tester, find.text('Internal Storage'));
      expect(find.byKey(const ValueKey('attach-pinned-close')), findsNothing);
      await tap(tester, button('Back'));
      await tap(tester, button('Back'));
      expect(rig.outcome, isA<AttachOutcome$Cancelled>());
    });

    testWidgets('the rows start clear of the header on each platform', (
      tester,
    ) async {
      await open(tester, policy: _ios);
      expect(
        tester.getTopLeft(find.text('Choose from Gallery')).dy,
        greaterThanOrEqualTo(tester.getRect(header).bottom),
      );
    });

    testWidgets('pinned at the top, the first row is clear of the header', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.text('Internal Storage'));
      expect(
        tester.getTopLeft(find.text('Docs')).dy,
        greaterThanOrEqualTo(tester.getRect(header).bottom),
      );
    });

    testWidgets('a folder that cannot be read goes back and is told to the '
        'host', (tester) async {
      source.failLevel(_device.id, _docs.path);
      await open(tester);
      await tap(tester, find.text('Internal Storage'));
      await tap(tester, find.text('Docs'));
      expect(inHeader('Internal Storage'), findsOneWidget);
      expect(host.interactions, [const AttachInteraction.filesUnavailable()]);
    });

    testWidgets('the sort button changes the order of the recent files', (
      tester,
    ) async {
      await open(tester);
      await tester.drag(find.text('a.pdf'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tap(tester, button('Sort by name'));
      expect(find.text('Files A–Z'), findsOneWidget);
    });
  });

  group('search', () {
    testWidgets('from the bottom: the field takes the slot, the tabs go and '
        'the sheet rises; closed, both come back', (tester) async {
      recent.files = [for (var i = 0; i < 12; i++) _file('file$i.pdf')];
      final rig = await open(tester, policy: _ios);
      final rest = rig.top;
      expect(find.byType(EditableText).hitTestable(), findsNothing);
      expect(tabsShown(tester), 1);

      await tap(tester, button('Search'));
      expect(rig.top, lessThan(rest));
      expect(tabsShown(tester), 0);
      expect(tester.getRect(field).bottom, 800);
      expectChromeText(tester, within: field);

      await tester.enterText(find.byType(EditableText).last, 'file11');
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('file11.pdf'), findsOneWidget);
      expect(find.text('file2.pdf'), findsNothing);

      await back(tester);
      expect(sheetIsOpen(), isTrue);
      expect(find.descendant(of: field, matching: input), findsNothing);
      expect(tabsShown(tester), 1);
      expect(find.text('file2.pdf'), findsOneWidget);
    });

    testWidgets('left for another page, the search closes', (tester) async {
      await open(tester);
      await tester.drag(find.text('a.pdf'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tap(tester, button('Search'));
      expect(tester.testTextInput.isVisible, isTrue);
      final tabs = tester.widget<AttachTabBar>(find.byType(AttachTabBar)).model
        ..select(AttachPageId.gallery);
      await tester.pumpAndSettle();
      tabs.select(AttachPageId.files);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(inHeader('Select File'), findsOneWidget);
    });

    testWidgets("the host's results show under the device's own and are "
        'picked as any file', (tester) async {
      final rig = await open(
        tester,
        search: FakeFileSearchSource(
          sections: [
            FileSearchSection('Chat', [_file('sent-a.pdf')]),
          ],
        ),
      );
      await tester.drag(find.text('a.pdf'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tap(tester, button('Search'));
      await tester.enterText(find.byType(EditableText).last, 'a.pdf');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('Chat'), findsOneWidget);

      await tap(tester, find.text('sent-a.pdf'));
      expect(rig.selection.items.single.facts.name, 'sent-a.pdf');
    });
  });

  group('a wide screen', () {
    const wide = Size(1024, 768);
    final card = find.byKey(const ValueKey('attach-sheet-card'));

    testWidgets('Android: the sheet has the header, the search in it and '
        'the panel', (tester) async {
      final rig = await open(tester, size: wide);
      expect(card, findsNothing);
      await tap(tester, find.text('Internal Storage'));
      expect(inHeader('Internal Storage'), findsOneWidget);
      await tap(tester, button('Sort by name'));
      expect(button('Sort by date'), findsOneWidget);

      await tap(tester, button('Search'));
      await tester.enterText(find.descendant(of: header, matching: input), 'n');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await tap(tester, find.text('notes.txt'));
      await tap(tester, find.byType(AttachSendButton));
      expect(
        (rig.outcome! as AttachOutcome$Send).request.items.single.facts.name,
        'notes.txt',
      );
    });

    testWidgets('iOS: the card has the header, whose back leaves a level and '
        'then the sheet', (tester) async {
      final rig = await open(tester, policy: _ios, size: wide);
      final frame = tester.getRect(card);
      expect(frame.width, 390);
      expect(inHeader('Select File'), findsOneWidget);
      expect(tester.getTopLeft(header), frame.topLeft);
      expectChromeText(tester, within: header);
      expect(
        tester.getTopLeft(find.text('Choose from Gallery')).dy,
        greaterThanOrEqualTo(tester.getRect(header).bottom),
      );

      await tap(tester, find.text('Choose from Gallery'));
      expect(
        find.descendant(of: header, matching: find.byType(FileGalleryTitle)),
        findsOneWidget,
      );
      await tap(tester, button('Back'));
      expect(inHeader('Select File'), findsOneWidget);
      await tap(tester, button('Back'));
      expect(rig.outcome, isA<AttachOutcome$Cancelled>());
    });

    testWidgets('iOS: a gallery-level pick is sent from the panel on the '
        'card', (tester) async {
      final rig = await open(tester, policy: _ios, size: wide);
      await tap(tester, find.text('Choose from Gallery'));
      await tap(tester, cell(0));
      final send = find.byType(AttachSendButton);
      final frame = tester.getRect(card);
      expect(frame.contains(tester.getCenter(send)), isTrue);

      await tap(tester, send);
      final item = (rig.outcome! as AttachOutcome$Send).request.items.single;
      expect(item.kind, AttachKind.file);
      expect(item.source, isA<AttachSource$Library>());
    });

    testWidgets("iOS: the Gallery page's picks are sent from the card too", (
      tester,
    ) async {
      final rig = await open(
        tester,
        policy: _ios,
        size: wide,
        initial: AttachPageId.gallery,
        gallery: GalleryPage.create(
          library: library,
          label: 'Gallery',
          icon: const SizedBox(width: 24, height: 24),
        ),
      );
      await tester.tapAt(tester.getTopRight(cell(0)) + const Offset(-10, 10));
      await tester.pumpAndSettle();
      await tap(tester, find.byType(AttachSendButton));
      expect(
        (rig.outcome! as AttachOutcome$Send).request.items.single.kind,
        AttachKind.photo,
      );
    });

    testWidgets('iOS: the search field stands at the card, over a raised '
        'keyboard', (tester) async {
      recent.files = [for (var i = 0; i < 12; i++) _file('file$i.pdf')];
      await open(tester, policy: _ios, size: wide);
      final frame = tester.getRect(card);
      await tap(tester, button('Search'));
      expect(tester.getRect(field).bottom, frame.bottom);
      expect(tester.getRect(field).width, frame.width);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      await tester.pumpAndSettle();
      expect(tester.getRect(field).bottom, 768 - 300);
      await tester.enterText(find.descendant(of: field, matching: input), '11');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('file11.pdf'), findsOneWidget);
      expect(find.text('file2.pdf'), findsNothing);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      await back(tester);
      expect(find.descendant(of: field, matching: input), findsNothing);
      expect(tabsShown(tester), 1);
      expect(card, findsOneWidget);
    });

    testWidgets('iOS: the tabs on the card lead to the other pages', (
      tester,
    ) async {
      final rig = await open(tester, policy: _ios, size: wide);
      expect(
        tester.getRect(card).contains(tester.getCenter(rig.tab('gallery'))),
        isTrue,
      );
      await rig.tapTab('gallery');
      expect(rig.shows('gallery'), isTrue);
    });
  });

  group('states', () {
    testWidgets('no files and an empty folder say so in chrome text', (
      tester,
    ) async {
      recent.files = [];
      source.setLevel(_device.id, _docs.path, []);
      await open(tester);
      expect(find.text('No recent files'), findsOneWidget);
      expectChromeText(tester, within: browser);

      await tap(tester, find.text('Internal Storage'));
      await tap(tester, find.text('Docs'));
      expect(find.text('Empty folder'), findsOneWidget);
      expectChromeText(tester, within: browser);
      expectChromeText(tester, within: header);
    });

    testWidgets('the host replaces a state', (tester) async {
      recent.files = [];
      await open(
        tester,
        notice: (context, notice) => switch (notice) {
          FileBrowserNotice$NoFiles() => const Text("The host's own"),
          _ => null,
        },
      );
      expect(find.text("The host's own"), findsOneWidget);
      expect(find.text('No recent files'), findsNothing);
    });

    testWidgets("a picture of the host's stands over the page's words", (
      tester,
    ) async {
      recent.files = [];
      await open(
        tester,
        noticePicture: (context, notice) => switch (notice) {
          FileBrowserNotice$NoFiles() => const SizedBox(key: ValueKey('own')),
          _ => null,
        },
      );
      expect(find.byKey(const ValueKey('own')), findsOneWidget);
      expect(find.text('No recent files'), findsOneWidget);
    });

    testWidgets('a host search that fails says so, not that nothing was '
        'found', (tester) async {
      await open(
        tester,
        search: FakeFileSearchSource(sections: const [])..failure = 'offline',
      );
      await tester.drag(find.text('a.pdf'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tap(tester, button('Search'));
      await tester.enterText(input.last, 'zzz');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(find.text('Search failed'), findsOneWidget);
      expect(find.text('No results'), findsNothing);
    });

    testWidgets('a file from elsewhere is listed at the root, where a tap '
        'lets it go', (tester) async {
      final rig = await open(tester);
      intake.enqueuePick([_file('far.pdf')]);
      await tap(tester, find.text('Choose from Files'));
      expect(find.text('Selected files'), findsOneWidget);
      await tap(tester, find.text('far.pdf'));
      expect(rig.selection.isEmpty, isTrue);
      expect(find.text('Selected files'), findsNothing);
    });

    for (final (name, policy) in [('Android', _android), ('iOS', _ios)]) {
      testWidgets('$name: files, roots and header read in chrome text', (
        tester,
      ) async {
        await open(tester, policy: policy);
        expect(find.byType(FileRow), findsNWidgets(2));
        expectChromeText(tester, within: browser);
        expectChromeText(tester, within: header);
      });
    }
  });

  testWidgets("every row and button presses with the chrome's ink", (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.text('Internal Storage'));
    for (final target in [
      find.text('Docs'),
      find.text('notes.txt'),
      button('Back'),
      button('Search'),
      button('Sort by name'),
    ]) {
      final inks = tester.widgetList<ChromeInk>(
        find.descendant(
          of: target,
          matching: find.byType(ChromeInk),
          matchRoot: true,
        ),
      );
      final ink = inks.isNotEmpty
          ? inks.first
          : tester.widget<ChromeInk>(
              find.ancestor(of: target, matching: find.byType(ChromeInk)).first,
            );
      const palette = ChromePalette.light();
      expect(ink.onTap, isNotNull);
      expect(ink.color, ChromeButtonInks.pressOf(palette));
      expect(ink.hoverColor, ChromeButtonInks.hoverOf(palette));
    }
  });

  testWidgets('files denied while searching: the denial takes the page, the '
      'slot and the header go, the tabs come back; allowed again, the '
      'browser does', (tester) async {
    recent.files = [for (var i = 0; i < 12; i++) _file('file$i.pdf')];
    final rights = FakeChatCapabilitiesSource();
    await open(
      tester,
      policy: _ios,
      capabilities: AttachCapabilities(
        capabilities: rights,
        chatId: 'c1',
        feedback: RecordingCapabilityFeedback(
          texts: const {CapabilityAction.sendFile: 'No files here'},
        ),
      ),
    );
    await tap(tester, button('Search'));
    expect(field, findsOneWidget);

    rights.update(
      sending: SendingCapabilities(
        media: SendableMedia(
          allowed: MediaKindSet.all.without(MediaKindSet.of([MediaKind.file])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No files here'), findsOneWidget);
    expect(browser, findsNothing);
    expect(header, findsNothing);
    expect(field, findsNothing);
    expect(tabsShown(tester), 1);

    rights.update(sending: const SendingCapabilities());
    await tester.pumpAndSettle();
    expect(find.text('file0.pdf'), findsOneWidget);
    expect(header, findsOneWidget);
  });
}
