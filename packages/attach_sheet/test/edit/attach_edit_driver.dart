import 'dart:io';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// A fake library whose originals are pictures the editor can read.
base class PictureLibrary implements MediaLibrary {
  PictureLibrary(this.fake, this.picture);

  /// The assets.
  final FakeMediaLibrary fake;

  /// The file every original is.
  final String picture;

  /// Originals out now.
  int lent = 0;

  /// Fails the next originals, while it is set.
  bool fails = false;

  @override
  ValueListenable<LibraryAccess> get access => fake.access;

  @override
  Stream<LibraryChange> get changes => fake.changes;

  @override
  Future<LibraryAccess> requestAccess() => fake.requestAccess();

  @override
  Future<bool> manageSelected() => fake.manageSelected();

  @override
  Future<void> openSettings() => fake.openSettings();

  @override
  Future<List<LibraryAlbum>> albums() => fake.albums();

  @override
  Future<LibraryPage> page(
    LibraryAlbumId album, {
    required int offset,
    required int limit,
  }) => fake.page(album, offset: offset, limit: limit);

  @override
  Future<Uint8List> thumbnail(
    LibraryAssetId asset, {
    required int pixels,
    CancellationToken? cancellation,
  }) => fake.thumbnail(asset, pixels: pixels, cancellation: cancellation);

  @override
  Future<LibraryFileLease> original(
    LibraryAssetId asset, {
    FetchProgress? onProgress,
    CancellationToken? cancellation,
  }) async {
    if (fails) throw LibraryAssetUnavailable(asset, 'gone');
    lent++;
    return _Lease(picture, () => lent--);
  }

  @override
  Future<Set<LibraryAssetId>> missing(Iterable<LibraryAssetId> assets) =>
      fake.missing(assets);

  @override
  Future<Uri?> playable(LibraryAssetId asset) => fake.playable(asset);

  @override
  bool isCloudHeld(LibraryAssetId asset) => fake.isCloudHeld(asset);

  @override
  Future<void> dispose() => fake.dispose();
}

final class _Lease implements LibraryFileLease {
  _Lease(this.path, this._release);

  @override
  final String path;

  @override
  String? get mimeType => 'image/png';

  VoidCallback? _release;

  @override
  Future<void> release() async {
    _release?.call();
    _release = null;
  }
}

/// [FakePixelEncoder] with the files it names on disk, as an app's are.
final class DiskPixelEncoder implements PixelEncoder {
  final FakePixelEncoder inner = FakePixelEncoder();

  @override
  Set<StillFormat> get formats => inner.formats;

  @override
  Future<EncodedPixels> encode(
    PixelImage pixels, {
    required StillFormat format,
    int quality = 87,
    bool alpha = false,
    String? outputPath,
  }) async {
    final encoded = await inner.encode(
      pixels,
      format: format,
      quality: quality,
      alpha: alpha,
      outputPath: outputPath,
    );
    if (outputPath != null) {
      File(outputPath)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(inner.files[outputPath]!);
    }
    return encoded;
  }
}

final class _Page implements PickerEditPage {
  @override
  bool hold(void Function() onBack) => true;

  @override
  void release() {}

  @override
  Future<void> whenAtRest() async {}

  @override
  Future<void> prepare(MediaKey key, EditedPicture? picture) async {}
}

/// Drives an [AttachEditor] without its surfaces, over real files in a
/// temporary directory. Made and used within a widget test.
final class AttachEditDriver {
  AttachEditDriver._(this.tester, this.root, this.picture);

  static Future<AttachEditDriver> create(WidgetTester tester) async {
    final root = Directory.systemTemp.createTempSync('attach_edit_');
    addTearDown(() => root.deleteSync(recursive: true));
    final picture = '${root.path}/original.png';
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawColor(const ui.Color(0xFF3366CC), ui.BlendMode.src);
      final image = await recorder.endRecording().toImage(80, 60);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File(picture).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    return AttachEditDriver._(tester, root, picture);
  }

  final WidgetTester tester;
  final Directory root;

  /// The path of a real picture.
  final String picture;

  final DiskPixelEncoder encoder = DiskPixelEncoder();
  final FakeMediaLibrary assets = FakeMediaLibrary(assets: 12);
  late final PictureLibrary library = PictureLibrary(assets, picture);

  Set<EditFile> sent = {};
  late final AttachEditFiles files = AttachEditFiles(
    EditFiles.directory('${root.path}/edits'),
    sent: () async => sent,
  );

  AttachSelection selection = AttachSelection(
    policy: const AttachPolicy.android(),
    limits: const AttachLimits(),
  );

  /// The names of the files there are.
  Set<String> get names {
    final directory = Directory('${root.path}/edits');
    if (!directory.existsSync()) return const {};
    return {
      for (final file in directory.listSync())
        file.path.substring(file.path.lastIndexOf('/') + 1),
    };
  }

  final FakePlayerBackend backend = FakePlayerBackend(
    videoSize: const ui.Size(1920, 1080),
    duration: const Duration(seconds: 20),
  );
  late final PlayerPool players = PlayerPool(backend: backend);
  final AttachVideoFiles videoFiles = AttachVideoFiles();

  /// The paths of the videos that were read, in order.
  final List<String> probed = [];

  /// What [editor] edits videos with.
  AttachVideoEditing videos({
    bool allowsCover = true,
    VideoExcerpts? excerpts,
  }) {
    addTearDown(players.dispose);
    return AttachVideoEditing(
      players: () => players,
      files: videoFiles,
      excerpts: excerpts,
      allowsCover: allowsCover,
      probe: (path) async {
        probed.add(path);
        return SourceVideo(
          dimensions: const MediaDimensions(1920, 1080),
          duration: backend.duration,
          codec: SourceCodec.h264,
          videoBitrate: 8000000,
          frameRate: 25,
        );
      },
    );
  }

  /// Puts [asset] on the viewer's page and waits until it is open.
  Future<VideoEditController> showVideo(
    AttachEditor editor,
    LibraryAsset asset,
  ) async {
    editor.picker.show(asset, policy: EditPolicy.$Android);
    await until(() => editor.picker.desk.value!.isOpen);
    return editor.picker.desk.value!.session!.video!;
  }

  AttachEditor editor({
    Future<Set<EditFile>> Function()? drafted,
    CapturedFileOf? capturedFile,
    AttachVideoEditing? video,
    EntityPicture? entityPicture,
    int lostEdits = 0,
  }) {
    final editor = AttachEditor(
      selection: selection,
      files: files,
      encoder: encoder,
      library: library,
      capturedFile: capturedFile,
      drafted: drafted,
      video: video,
      entityPicture: entityPicture,
      lostEdits: lostEdits,
    );
    addTearDown(editor.dispose);
    return editor;
  }

  /// Runs [call] in real time: it reads and writes files.
  Future<T> real<T>(Future<T> Function() call) async {
    late T result;
    await tester.runAsync(() async => result = await call());
    return result;
  }

  Future<void> until(bool Function() condition, {AttachEditor? without}) async {
    for (var i = 0; !condition(); i++) {
      if (i > 400) fail('It never came.');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      // A surface without its widget is given its time here.
      if (without?.picker.state.value case PickerEditState$Open(
        :final surface,
      )) {
        surface.advance(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  EditSurfaceController surfaceOf(AttachEditor editor) =>
      (editor.picker.state.value as PickerEditState$Open).surface;

  /// Whether a tool of [editor] is up and at rest.
  bool isInTool(AttachEditor editor) => switch (editor.picker.state.value) {
    PickerEditState$Open(:final surface) =>
      surface.value.tool != null && surface.value.isResting,
    _ => false,
  };

  /// The page [draw] works on.
  final PickerEditPage page = _Page();

  /// Draws on [asset] and leaves the tool up.
  Future<void> draw(AttachEditor editor, LibraryAsset asset) async {
    final entered = editor.picker.enter(
      asset,
      EditTool.brush,
      page: page,
      policy: EditPolicy.$Android,
    );
    expect(entered, isTrue);
    await until(() => isInTool(editor), without: editor);
    surfaceOf(editor).session.paint
      ..addShape(PaintShapeKind.ellipse)
      ..releaseShape();
  }

  /// Puts content of the host that moves over [asset], and is done.
  Future<void> move(AttachEditor editor, LibraryAsset asset) async {
    final entered = editor.picker.enter(
      asset,
      EditTool.brush,
      page: page,
      policy: EditPolicy.$Android,
    );
    expect(entered, isTrue);
    await until(() => isInTool(editor), without: editor);
    final surface = surfaceOf(editor);
    addMoving(surface);
    surface.accept();
    await until(() => !editor.isBusy, without: editor);
  }

  static void addMoving(EditSurfaceController surface) =>
      surface.session.entities.add(
        EntityPick.host(
          content: const HostContentKey('duck'),
          size: SourceSize(1, 1),
          animated: true,
        ),
      );

  static void _drawShape(EditSurfaceController surface) => surface.session.paint
    ..addShape(PaintShapeKind.ellipse)
    ..releaseShape();

  /// Works in the editor's own route, once it is up, and is done: draws, or
  /// what [change] does.
  Future<void> editInRoute(
    AttachEditor editor, {
    void Function(EditSurfaceController surface) change = _drawShape,
  }) async {
    await until(() => find.byType(EditSurface).evaluate().isNotEmpty);
    final surface = tester
        .widget<EditSurface>(find.byType(EditSurface))
        .controller;
    await until(() => surface.session.value is EditSessionState$Editing);
    surface.enter(EditTool.brush);
    await tester.pumpAndSettle();
    change(surface);
    surface.accept();
    // What moves never settles.
    await until(() => surface.value.tool == null && surface.value.isResting);
    surface.done();
    await until(() => !editor.isBusy);
    await tester.pumpAndSettle();
  }

  /// Edits [asset] once, whole.
  Future<void> edit(AttachEditor editor, LibraryAsset asset) async {
    await draw(editor, asset);
    surfaceOf(editor).accept();
    await until(() => !editor.isBusy, without: editor);
  }
}
