import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
// The cell's own part of the page, without the sheet around it.
// ignore: implementation_imports
import 'package:attach_sheet/src/gallery/gallery_hidden_cell.dart';
// ignore: implementation_imports
import 'package:attach_sheet/src/gallery/gallery_hidden_picture.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart' show FakeMediaLibrary;
import 'package:mpx_ui/mpx_ui.dart';

import 'former_cover.dart';
import 'veil_arms.dart';

/// The attach gallery's grid with hidden picks, over the bundle's photos.
class GalleryScene extends StatefulWidget {
  const GalleryScene({
    required this.arm,
    required this.hidden,
    this.stride = 1,
    this.controller,
    this.isPreview = false,
    super.key,
  });

  /// The number of pictures a grid of this scene pages through.
  static const int assets = 300;

  final VeilArm arm;

  /// How many of the assets are picked and hidden, one in [stride] of them.
  final int hidden;
  final int stride;
  final ScrollController? controller;

  /// Whether the picks' preview stands in the grid's place.
  final bool isPreview;

  /// Which of [count] pictures the thumbnail of [key] shows; null for a key
  /// that is not the library's.
  static int? pictureOf(MediaKey key, int count) =>
      switch (LibraryKeys.read(key)) {
        final target? => int.parse(target.asset.value.split('-').last) % count,
        null => null,
      };

  @override
  State<GalleryScene> createState() => _GallerySceneState();
}

class _GallerySceneState extends State<GalleryScene> {
  static const AttachSheetPolicy _policy = AttachSheetPolicy.android();

  final FakeMediaLibrary _library = FakeMediaLibrary(
    assets: GalleryScene.assets,
  );
  late final AttachSelection _selection = AttachSelection(
    policy: const AttachPolicy.android(),
    limits: const AttachLimits(),
  );
  late final AttachPickerSelection _picker = AttachPickerSelection(
    selection: _selection,
    source: _library,
  );
  final ValueNotifier<AttachItemId?> _opened = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.hidden; i++) {
      final item = AttachPickerSelection.itemOf(
        FakeMediaLibrary.assetAt(i * widget.stride),
      );
      _selection
        ..toggle(item)
        ..update(item.id, (item) => item.copyWith(spoiler: true));
    }
  }

  @override
  void dispose() {
    _opened.dispose();
    super.dispose();
  }

  Widget? _veil(BuildContext context, LibraryAsset asset) {
    final id = AttachPickerSelection.idOf(asset.id);
    return switch (widget.arm) {
      VeilArm.none => null,
      VeilArm.former =>
        _selection.items.any((item) => item.id == id)
            ? FormerGalleryVeil(seed: id.hashCode)
            : null,
      _ => GalleryHiddenCell(
        id: id,
        selection: _selection,
        opened: _opened,
        style: _policy.galleryStyle.hidden!,
      ),
    };
  }

  @override
  Widget build(BuildContext context) => widget.isPreview ? _preview() : _grid();

  Widget _preview() => PickerSelectionPreview(
    selection: _picker,
    policy: _policy.libraryGrid,
    labels: _labels,
    decorationBuilder: (context, key, picture) {
      final id = AttachPickerSelection.idOf(LibraryKeys.read(key)!.asset);
      return switch (widget.arm) {
        VeilArm.none => null,
        VeilArm.former => FormerPictureVeil(seed: id.hashCode, child: picture),
        _ => GalleryHiddenPicture(
          id: id,
          selection: _selection,
          style: _policy.galleryStyle.hidden!,
          picture: picture,
        ),
      };
    },
  );

  static const LibraryGridLabels _labels = LibraryGridLabels(
    photo: 'Photo',
    video: 'Video',
    open: 'Open',
    select: 'Select',
  );

  Widget _grid() => LibraryGrid(
    library: _picker.library,
    album: const LibraryAlbum(
      id: FakeMediaLibrary.allMedia,
      kind: LibraryAlbumKind.system,
      title: '',
      count: GalleryScene.assets,
    ),
    selection: _picker,
    policy: _policy.libraryGrid,
    controller: widget.controller,
    decorationBuilder: _veil,
    labels: _labels,
  );
}
