import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_log.dart';
import 'package:attach_sheet/src/edit/attach_editor.dart';
import 'package:attach_sheet/src/files/attach_file_skin.dart';
import 'package:attach_sheet/src/files/attach_library_labels.dart';
import 'package:attach_sheet/src/files/attach_library_skin.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/gallery/attach_picker_selection.dart';
import 'package:attach_sheet/src/gallery/gallery_access_state.dart';
import 'package:attach_sheet/src/gallery/gallery_banner.dart';
import 'package:attach_sheet/src/gallery/gallery_captures.dart';
import 'package:attach_sheet/src/gallery/gallery_fast_scroll.dart';
import 'package:attach_sheet/src/gallery/gallery_hidden_cell.dart';
import 'package:attach_sheet/src/gallery/gallery_hidden_picture.dart';
import 'package:attach_sheet/src/gallery/gallery_shot_save.dart';
import 'package:attach_sheet/src/gallery/gallery_strip_album.dart';
import 'package:attach_sheet/src/header/attach_floating_header.dart';
import 'package:attach_sheet/src/header/attach_selection_header_view.dart';
import 'package:attach_sheet/src/host/attach_caption_dock.dart';
import 'package:attach_sheet/src/limits/attach_denied_page.dart';
import 'package:attach_sheet/src/limits/attach_op.dart';
import 'package:attach_sheet/src/page/attach_page.dart';
import 'package:attach_sheet/src/panel/attach_interaction.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:attach_sheet/src/panel/attach_send_origins.dart';
import 'package:attach_sheet/src/policy/attach_floating_header_style.dart';
import 'package:attach_sheet/src/policy/attach_gallery_style.dart';
import 'package:attach_sheet/src/policy/attach_selection_header_style.dart';
import 'package:attach_sheet/src/sheet/attach_sheet.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show RichText;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaKey, MediaKey$Local, SourceCodec, SourceVideo;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerPool;
import 'package:mpx_ui/mpx_ui.dart';

/// The camera cell's wiring: the host's camera sessions, where captures are
/// written and then kept, and the system camera for a long press (Android)
/// or when the session cannot open.
@immutable
final class GalleryCamera {
  /// A camera over [sessions], writing into [outputDirectory] and moving
  /// each shot into [cache].
  const GalleryCamera({
    required this.sessions,
    required this.outputDirectory,
    required this.cache,
    this.systemCamera,
    this.gallerySaver,
    this.galleryAlbum,
  });

  /// Saves the camera's shots to the device's gallery on a send, as the
  /// attach policy's `captureGallerySave` says; null saves none (a chat
  /// whose media stays in the app). It asks for the gallery's access itself
  /// the first time; a refusal or a failure is journaled and shown nowhere,
  /// since the send went through.
  final MediaSaver? gallerySaver;

  /// The gallery album (Apple) or sub-folder (Android) the shots go to;
  /// null for the gallery itself.
  final String? galleryAlbum;

  /// Where each shot is kept under a `MediaKey.local`: the bytes store the
  /// host's asset cache reads (for the grid's and the viewer's thumbnails)
  /// and its players read (for a captured video).
  final CaptureCache cache;

  /// Opens the live camera.
  final CameraSessions sessions;

  /// Where the capture surface writes its photos and videos.
  final String outputDirectory;

  /// The system camera (`FileIntake.captureWithSystemCamera`); null for
  /// none.
  final FileIntake? systemCamera;
}

/// The stock **Gallery page**: `mpx_ui`'s library picker (album switcher,
/// access states, the grid, the picker-mode viewer) over the device library,
/// counting into the open's one attach selection.
///
/// Library picks share their order numbers with files and captures; a pick
/// past the cap or of a kind the limits forbid is refused (its cell dimmed)
/// and raised to the host as an attach interaction. The header carries the
/// album switcher and the overflow menu. With a [camera] the first cell is
/// the live preview: a tap opens the capture surface, a long press (Android)
/// or a session that cannot open the system camera; captures join the
/// selection first. The viewer's bottom slot is the panel's caption and
/// Send; Send with nothing checked sends the item shown. The viewer's videos
/// play on [players] (the host answers library keys with
/// `LibraryPlayerSources.of`); without them they show their poster.
///
/// A tap on the panel's count swaps the grid for the **selected-items
/// preview** (`PickerSelectionPreview`): the picks in their order, a tap on
/// a number deselects, a tap on a picture opens the viewer over the picks,
/// and a long press drags an item to another place in the order. The count
/// again, or back, returns to the grid, as does emptying the selection.
///
/// Thumbnails come through the `AssetCacheProvider` above the sheet, whose
/// fetcher sends library keys to `LibraryFetcher(library)`.
abstract final class GalleryPage {
  /// The Gallery page over [library], labelled [label] with [icon].
  ///
  /// The header is the host's to shape, over the sheet policy's
  /// `selectionHeader` rules: [headerBuilder] builds the resting header
  /// over the grid and [pinnedItemsBuilder] the pinned bar's items (both
  /// from the header's behaviour, the album switcher and the overflow
  /// button), and [previewBuilder] wraps or replaces the selected-items
  /// preview. [statePicture] puts the host's picture over the words of a
  /// state without a grid (no access, an empty album, a failed read). Null
  /// takes the stock skin for each.
  static AttachPage create({
    required MediaLibrary library,
    required String label,
    required Widget icon,
    GalleryCamera? camera,
    PlayerPool? players,
    String? viewerTitle,
    AttachPagePermission? permission,
    GalleryHeaderBuilder? headerBuilder,
    GalleryHeaderBuilder? pinnedItemsBuilder,
    Widget Function(BuildContext context, Widget preview)? previewBuilder,
    GalleryStatePicture? statePicture,
  }) => AttachPage(
    id: AttachPageId.gallery,
    label: label,
    icon: icon,
    permission: permission,
    builder: (context, scope) {
      // Back from the selected-items preview returns to the grid.
      scope.dismissGuard = () async => !scope.panel.header.handleBack();
      return GalleryView(
        library: library,
        panel: scope.panel,
        controller: scope.scrollController,
        active: scope.isActive,
        camera: camera,
        players: players,
        viewerTitle: viewerTitle,
        headerBuilder: headerBuilder,
        pinnedItemsBuilder: pinnedItemsBuilder,
        previewBuilder: previewBuilder,
        statePicture: statePicture,
        pinnedItems: (items) => scope.headerItems = items,
        presence: scope.presence,
      );
    },
  );
}

/// The picker of the Gallery page, which a host may also show on its own.
class GalleryView extends StatefulWidget {
  /// A picker over [library] picking into [panel]'s selection.
  const GalleryView({
    required this.library,
    required this.panel,
    this.controller,
    this.active,
    this.camera,
    this.players,
    this.viewerTitle,
    this.showsOverflow = true,
    this.headerBuilder,
    this.pinnedItemsBuilder,
    this.previewBuilder,
    this.statePicture,
    this.pinnedItems,
    this.presence,
    super.key,
  });

  /// The page's presence on a page switch; the camera preview fades by it.
  /// Null for always present.
  final ValueListenable<double>? presence;

  /// Builds the resting header over the grid; null for
  /// [AttachSelectionHeader].
  final GalleryHeaderBuilder? headerBuilder;

  /// Builds the pinned bar's items; null for [AttachPinnedItems].
  final GalleryHeaderBuilder? pinnedItemsBuilder;

  /// Wraps or replaces the selected-items preview; null shows it as it is.
  final Widget Function(BuildContext context, Widget preview)? previewBuilder;

  /// The host's picture over a state without a grid; null for the stock
  /// glyphs.
  final GalleryStatePicture? statePicture;

  /// Where the view puts its pinned bar's items (the page's pinned header);
  /// null for a view on its own, whose header then always carries the album
  /// switcher.
  final ValueSetter<Widget?>? pinnedItems;

  /// The device library.
  final MediaLibrary library;

  /// The panel's state: its selection, its policy, its host.
  final AttachSendController panel;

  /// The grid's scroll controller (the sheet's, so a drag moves the sheet).
  final ScrollController? controller;

  /// Whether the view is the one shown; the camera pauses while not.
  final ValueListenable<bool>? active;

  /// The camera cell's wiring; null for no camera cell.
  final GalleryCamera? camera;

  /// The players the viewer's videos play on; null shows their posters.
  final PlayerPool? players;

  /// The viewer's title: the name of the chat the media goes to.
  final String? viewerTitle;

  /// The viewer's info line under the title for [asset]: for a video the
  /// device can compress, what is sent at the default step of the platform's
  /// [policy] (`WxH, m:ss, ~size`); nothing for a photo, or for a video that
  /// goes as it is.
  static String? viewerInfoOf(LibraryAsset asset, {PreparationPolicy? policy}) {
    if (asset.kind != LibraryAssetKind.video) return null;
    final dimensions = asset.dimensions;
    final duration = asset.duration;
    if (dimensions == null || duration == null) return null;
    final source = SourceVideo(
      dimensions: dimensions,
      duration: duration,
      codec: SourceCodec.other,
    );
    final rules =
        policy ?? PreparationPolicy.forPlatform(defaultTargetPlatform);
    final preset = rules.defaultPreset(source, byteSize: asset.byteSize);
    if (preset == null) return null;
    final plan = preset.planFor(source);
    final bits =
        (plan.videoBitrate + plan.audioBitrate) *
        duration.inMilliseconds /
        1000;
    return [
      '${plan.size.width}x${plan.size.height}',
      LibraryGridLabels.formatDuration(duration),
      '~${PickerViewer.formatBytes((bits / 8).round())}',
    ].join(', ');
  }

  /// Whether the header carries the overflow menu.
  final bool showsOverflow;

  @override
  State<GalleryView> createState() => _GalleryViewState();
}

class _GalleryViewState extends State<GalleryView>
    with SingleTickerProviderStateMixin {
  late final AttachPickerSelection _$picker = AttachPickerSelection(
    selection: widget.panel.selection,
    source: widget.library,
    onRefused: widget.panel.host.interaction,
    onItemRefused: widget.panel.refused,
    captures: _$shots,
    editor: _editor,
  );
  final IntakeItems _$intake = IntakeItems();

  // The camera's shots of this open: the grid's captures, selected last,
  // released if the sheet goes without sending them.
  late final GalleryCaptures? _$shots = switch (widget.camera) {
    final camera? => GalleryCaptures(
      selection: widget.panel.selection,
      release: (key) => unawaited(camera.cache.release(key)),
      onRefused: widget.panel.host.interaction,
      keepPoster: (shot) => _keepPoster(camera.cache, shot),
      onRemoved: (key) => _editor?.dropKey(key),
    ),
    null => null,
  };
  CameraSession? _$session;
  bool _cameraDenied = false;
  final GlobalKey<LibraryPickerState> _$pickerKey = GlobalKey();
  // Whether the capture surface is shown: a viewer opened now is the
  // camera's (its caption leads with add-photo, and back may take the shot
  // back).
  bool _surfaceOpen = false;
  final GlobalKey _$slot = GlobalKey();

  // Where the focus rests in the sheet's route when no field holds it (the
  // viewer gone, its caption unfocused).
  final FocusNode _restFocus = FocusNode(
    debugLabel: 'Gallery',
    skipTraversal: true,
  );
  final LibraryGridLookup _$lookup = LibraryGridLookup();
  // The hidden item the viewer was opened on, bare until it closes.
  final ValueNotifier<AttachItemId?> _$opened = ValueNotifier(null);
  ScrollController? _$ownController;

  AttachSelection get _selection => widget.panel.selection;
  AttachGalleryStyle get _look => widget.panel.policy.galleryStyle;

  AttachEditor? get _editor => widget.panel.editor;

  // Whether the host lets media in at all; the chat's rights are drawn
  // apart (the denied page, items not selectable), so they do not hide the
  // grid behind the library's own message.
  bool get _mediaAllowed {
    final limits = widget.panel.capabilities?.base ?? _selection.limits;
    return limits.allows(AttachKind.photo) || limits.allows(AttachKind.video);
  }

  // A selected item of a kind the chat now denies: marked over its cell, as
  // the send is refused while it is there.
  // Every cell's mark: its send origin, under the denied mark when the
  // chat denies the item's kind.
  Widget _cellMark(BuildContext context, LibraryAsset asset) {
    final item = AttachPickerSelection.itemOf(asset);
    final policy = widget.panel.policy.libraryGrid;
    return AttachSendOrigin(
      id: item.id,
      origins: widget.panel.origins,
      // A picked cell draws its picture smaller, centred in the cell.
      scale: policy.selectedImageScale,
      scaled: () => widget.panel.selection.contains(item.id),
      child: switch (_look.hidden) {
        final hidden? => Stack(
          fit: StackFit.expand,
          children: [
            GalleryHiddenCell(
              id: item.id,
              selection: _selection,
              opened: _$opened,
              style: hidden,
            ),
            _deniedTap(item, _deniedMark(context, asset)),
          ],
        ),
        null => _deniedTap(item, _deniedMark(context, asset)),
      },
    );
  }

  // A picture of a kind the chat denies opens no viewer: a tap on it
  // reports the denial (the host's `onDenied`, once per guard window), as
  // a tap on its check does. The mark lies over the picture and under the
  // check, so it takes the picture's tap and leaves the check its own.
  Widget _deniedTap(AttachItem item, Widget? mark) {
    final child = mark ?? const SizedBox.expand();
    final gate = widget.panel.capabilities;
    if (gate == null || !gate.denies(item.kind)) return child;
    return GestureDetector(
      key: ValueKey('attach-gallery-denied-tap-${item.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => widget.panel.refused(item, AttachRefusal.kindNotAllowed),
      child: child,
    );
  }

  Widget? _deniedMark(BuildContext context, LibraryAsset asset) {
    final gate = widget.panel.capabilities;
    if (gate == null) return null;
    final item = AttachPickerSelection.itemOf(asset);
    if (!gate.isDeniedPick(item)) return null;
    return IgnorePointer(
      child: ColoredBox(
        key: ValueKey('attach-gallery-denied-${item.id}'),
        color: ChromeThemeScope.attachOf(
          context,
        ).background.withValues(alpha: 0.6),
      ),
    );
  }

  CaptureKinds? get _kinds => switch ((
    _selection.limits.allows(AttachKind.photo),
    _selection.limits.allows(AttachKind.video),
  )) {
    (true, true) => CaptureKinds.photoAndVideo,
    (true, false) => CaptureKinds.photo,
    (false, true) => CaptureKinds.video,
    (false, false) => null,
  };

  @override
  void initState() {
    super.initState();
    widget.panel.hostSelectionPreview(present: true);
    if (_ownsHeader) _publishPinned();
    if (_floating != null) _followPage();
    widget.panel.header.addListener(_previewSwitched);
    _$shots?.restore();
    if (widget.camera case final camera? when _kinds != null) {
      unawaited(_openCamera(camera));
    }
  }

  Future<void> _openCamera(GalleryCamera camera) async {
    try {
      final session = await camera.sessions.open(frameRateCap: 30);
      if (!mounted) {
        unawaited(session.dispose());
        return;
      }
      setState(() {
        _$session = session;
        _cameraDenied = session.value.value.state == CameraSessionState.denied;
      });
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'attach_sheet',
          context: ErrorDescription('opening the gallery camera'),
        ),
      );
      if (mounted) setState(() => _cameraDenied = true);
    }
  }

  @override
  void dispose() {
    widget.panel.header.removeListener(_previewSwitched);
    _$previewFade.dispose();
    _hold?.cancel();
    _scrolled?.removeListener(_followScroll);
    _$albums?.removeListener(_followAlbum);
    _$headerPage.dispose();
    _$previewController?.dispose();
    _$albums?.dispose();
    _camera.dispose();
    _viewer.dispose();
    _restFocus.dispose();
    widget.panel.hostSelectionPreview(present: false);
    _$lookup.dispose();
    _$ownController?.dispose();
    unawaited(_$session?.dispose());
    final sent = widget.panel.sent?.items ?? const <AttachItem>[];
    final sentIds = {for (final item in sent) item.id};
    // The shots the send puts into the gallery too, and the shots the sheet
    // did not send, which go with it (once saved, when they are).
    if (_$shots case final shots?) {
      final rule = _selection.policy.captureGallerySave;
      final saving = switch ((widget.camera?.gallerySaver, widget.panel.sent)) {
        (_?, _?) => shots.toSave(rule, sent: sent, fromCamera: _sentFromCamera),
        _ => const <PickerCapture>[],
      };
      shots
        ..discard(sent: sentIds, saving: {for (final c in saving) c.key})
        ..dispose();
      if ((widget.camera, widget.camera?.gallerySaver) case (
        final camera?,
        final saver?,
      ) when saving.isNotEmpty) {
        unawaited(
          GalleryShotSave(
            camera: camera,
            saver: saver,
            shots: shots,
            captures: saving,
            fields: {
              'rule': rule.name,
              'fromCamera': _sentFromCamera,
              'captures': saving.length,
              'sent': saving
                  .where((c) => sentIds.contains(GalleryCaptures.idOf(c.key)))
                  .length,
            },
          ).run(),
        );
      }
    }
    super.dispose();
  }

  /// A system camera capture joins the selection ahead of everything
  /// picked, as a file.
  void _captured(String path, {required bool isVideo, String? mimeType}) {
    final item = AttachItem(
      id: AttachItemId('captured:$path'),
      source: AttachSource.file(path),
      kind: isVideo ? AttachKind.video : AttachKind.photo,
      facts: AttachFacts(mimeType: mimeType),
    );
    if (_selection.selectFirst(item) case AttachToggle$Refused(:final reason)) {
      widget.panel.refused(item, reason);
    }
  }

  // One camera at a time, whichever way it is asked for: the grid's cell (a
  // tap, a long press), a state's button or tile.
  final RequestGuard _camera = RequestGuard();
  // One viewer over the picks at a time.
  final RequestGuard _viewer = RequestGuard();

  Future<void> _systemCamera() async {
    final intake = widget.camera?.systemCamera;
    final kinds = _kinds;
    if (intake == null || kinds == null || !intake.canCaptureWithSystemCamera) {
      return;
    }
    final file = await intake.captureWithSystemCamera(
      kinds.photos ? IntakeCaptureKind.photo : IntakeCaptureKind.video,
    );
    if (file == null || !mounted) return;
    final item = _$intake.itemOf(file, asMedia: true);
    _captured(
      switch (file.source) {
        IntakeSource$Path(:final path) => path,
        IntakeSource$Blob() => item.id,
      },
      isVideo: item.kind == AttachKind.video,
      mimeType: file.mimeType,
    );
  }

  Future<void> _openCaptureSurface() async {
    final camera = widget.camera;
    final session = _$session;
    final kinds = _kinds;
    if (camera == null || kinds == null || _surfaceOpen) return;
    if (session == null || !session.value.value.isAvailable) {
      return _systemCamera();
    }
    final strings = ChromeStringsScope.attachOf(context);
    final box = _$slot.currentContext?.findRenderObject() as RenderBox?;
    _surfaceOpen = true;
    _$shots?.cameraOpened();
    try {
      await _showSurface(camera, session, kinds, strings, box);
    } finally {
      // A send closes the camera: it was pressed while the camera was up.
      if (widget.panel.sent != null) _sentFromCamera = true;
      _surfaceOpen = false;
      _$shots?.cameraClosed();
    }
  }

  // Whether the send was pressed while the camera was up (its viewer):
  // which shots go to the gallery may hang on it.
  bool _sentFromCamera = false;

  Future<void> _showSurface(
    GalleryCamera camera,
    CameraSession session,
    CaptureKinds kinds,
    AttachStrings strings,
    RenderBox? box,
  ) async {
    // The strip lists the grid's album after the shots, as the grid does.
    final album = switch (_$pickerKey.currentState?.pages) {
      final pages? => GalleryStripAlbum(pages),
      null => null,
    };
    try {
      await _showSurfaceWith(camera, session, kinds, strings, box, album);
    } finally {
      album?.dispose();
    }
  }

  Future<void> _showSurfaceWith(
    GalleryCamera camera,
    CameraSession session,
    CaptureKinds kinds,
    AttachStrings strings,
    RenderBox? box,
    GalleryStripAlbum? album,
  ) async {
    final shots = _$shots;
    final policy = CaptureSurfacePolicy.forPlatform(Theme.of(context).platform);
    await CameraCaptureSurface.show(
      context,
      session: session,
      labels: CaptureSurfaceLabels(
        close: strings.captureClose,
        shutter: strings.captureShutter,
        switchCamera: strings.captureSwitchCamera,
        flash: strings.captureFlash,
        videoMode: strings.captureVideoMode,
        photoMode: strings.capturePhotoMode,
        shotsCount: (photos, videos) => shotsCount(strings, photos, videos),
      ),
      outputDirectory: camera.outputDirectory,
      kinds: kinds,
      cache: camera.cache,
      from: switch (box) {
        final box? => MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
        null => null,
      },
      // The platform's surface: Android's shutter, or iOS's modes, lenses
      // and results strip.
      policy: policy,
      // A send pops the camera with the sheet: it goes the platform's way
      // for a send (at once, or slid down), not back into its cell as the
      // user's close does.
      exit: () => widget.panel.sent == null
          ? CaptureSurfaceExit.morph
          : policy.sendExit,
      onCaptured: (shot) => shots?.add(shot),
      // The strip and the counter show the shots this open keeps; the
      // counter opens the viewer over them, at the newest.
      shots: shots?.shots,
      onShotsTap: shots == null ? null : _openCaptures,
      // The strip's own cells, numbered by the selection; a tap toggles.
      shotOrder: (shot) => switch (shot.key) {
        final key? => _$picker.orderOf(key),
        null => null,
      },
      onShotToggle: (shot) {
        if (shot.key case final key?) _$picker.toggle(key);
      },
      shotSelection: _$picker,
      // The counter counts the whole selection by kind, the shots and the
      // strip's picks alike, as it changes.
      counted: _countedMedia,
      gallery: album,
      galleryOrder: _$picker.orderOf,
      onGalleryToggle: (key) => _$picker.toggle(key),
      onShotRemoved: shots?.remove,
      // A hold where videos may not be sent, or one whose microphone was
      // refused: the host says so.
      onVideoRefused: (refusal) => widget.panel.host.interaction(
        AttachInteraction.videoRefused(switch (refusal) {
          CaptureVideoRefusal.notAllowed => AttachVideoRefusal.notAllowed,
          CaptureVideoRefusal.microphone => AttachVideoRefusal.microphone,
        }),
      ),
    );
  }

  // The selection's media by kind, for the shots counter: a video is a
  // video, any other medium a photo; files are not counted.
  ({int photos, int videos}) _countedMedia() {
    var photos = 0;
    var videos = 0;
    for (final item in _selection.items) {
      if (item.kind == AttachKind.video) {
        videos++;
      } else if (item.kind.isMedia) {
        photos++;
      }
    }
    return (photos: photos, videos: videos);
  }

  /// The shots counter's words: so many photos, videos, or media of both,
  /// upper-cased.
  @visibleForTesting
  static String shotsCount(AttachStrings strings, int photos, int videos) {
    final n = photos + videos;
    final words = switch ((photos, videos)) {
      (_, 0) => strings.capturedPhotos(n),
      (0, _) => strings.capturedVideos(n),
      _ => strings.capturedMedia(n),
    };
    return words.toUpperCase();
  }

  // The shots counter: the viewer over the shots, at the newest; back from
  // it may take a lone shot back.
  void _openCaptures() {
    final picker = _$pickerKey.currentState;
    if (picker == null) return;
    _$shots?.viewerOpenedFromCamera();
    unawaited(picker.openCaptures());
  }

  // A viewer closed: the camera's may take its lone shot back, unless it
  // closed with a send (the sheet closes it), which carries the shot.
  void _viewerClosed() {
    if (mounted) _$opened.value = null;
    if (_surfaceOpen && widget.panel.sent == null) _$shots?.viewerClosed();
  }

  // A recording's poster (the first frame the platform wrote beside it)
  // kept in the capture cache as a still under a key of its own: the
  // grid's cell draws it. The poster's file stays where the camera wrote it
  // (the surface's strip reads it too).
  static Future<MediaKey$Local?> _keepPoster(
    CaptureCache cache,
    CameraShot shot,
  ) async {
    final path = shot.output.posterPath;
    if (path == null) return null;
    final key = cache.mintKey();
    await cache.put(
      key,
      CaptureOutput(
        path: path,
        size: await File(path).length(),
        duration: Duration.zero,
        dimensions: shot.output.dimensions,
        headerRewritten: false,
      ),
      deleteSource: false,
    );
    return key;
  }

  Widget _cameraSlotOf(
    BuildContext context,
    ValueListenable<CameraSlotSignals> signals,
  ) {
    final session = _$session;
    if (session == null) {
      return KeyedSubtree(key: _$slot, child: const _CameraPlaceholder());
    }
    return ListenableBuilder(
      key: _$slot,
      listenable: Listenable.merge([signals, session.value]),
      builder: (context, _) =>
          _livePreview(context, session, paused: signals.value.shouldPause),
    );
  }

  // The camera's picture under its icon, which stands in the corner once
  // the camera runs.
  Widget _livePreview(
    BuildContext context,
    CameraSession session, {
    required bool paused,
  }) {
    final icon = _look.cameraIcon;
    final live = session.value.value.isAvailable;
    final preview = CameraSlotPreview(
      session: session,
      paused: paused,
      // Stands under the picture until there is one, denied too.
      placeholder: _CameraPlaceholder(icon: !live),
      // Reported while the preview builds: mark the camera denied after
      // the frame.
      onUnavailable: (_) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_cameraDenied) setState(() => _cameraDenied = true);
      }),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        preview,
        if (live)
          PositionedDirectional(
            key: const ValueKey('attach-gallery-camera-icon'),
            top: icon.top,
            end: icon.end,
            child: IgnorePointer(
              child: ChromeIcon(
                ChromeIconId.camera,
                size: icon.size,
                color: const Color(0xFFFFFFFF),
              ),
            ),
          ),
      ],
    );
  }

  // The live preview fades out with the page leaving on a switch, and in
  // with the one coming.
  Widget _cameraSlot(
    BuildContext context,
    ValueListenable<CameraSlotSignals> signals,
  ) {
    final slot = _cameraSlotOf(context, signals);
    return switch (widget.presence) {
      final presence? => ValueListenableBuilder<double>(
        valueListenable: presence,
        child: slot,
        builder: (context, value, slot) => Opacity(
          key: const ValueKey('attach-gallery-camera-presence'),
          opacity: value,
          child: slot,
        ),
      ),
      null => slot,
    };
  }

  /// The viewer's bottom slot: the panel's caption and Send; Send with
  /// nothing selected selects the item shown first.
  ///
  /// Over the media it is the floating caption bar in the night palette,
  /// on its own dock from the host (the keyboard's place and the panel), as
  /// the sheet's caption is. The viewer stands the slot on the screen's
  /// bottom and never lifts it (`bottomSlotHoldsKeyboard`): the dock's
  /// place holds the keyboard and the safe area.
  Widget _viewerSlot(BuildContext context, PickerViewerItem item) =>
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        // The slot's root is the viewer page's surface root, and the slot
        // its bottom bar: a notice raised while the viewer is up shows over
        // the viewer, above the caption.
        child: ChromeTextRoot(
          child: ChromeSurfaceBar(
            child: _ViewerCaption(
              key: const ValueKey('attach-viewer-slot'),
              controller: widget.panel,
              item: switch (item.asset) {
                final asset? => _$picker.shownItemOf(asset),
                null => null,
              },
              sheetRest: _restFocus,
              chromeShown: item.chromeShown,
              // The camera's viewer leads its caption with add-photo, back to
              // the camera for another shot, unless one item is all it takes.
              addMore: switch (_$shots) {
                final shots?
                    when _surfaceOpen && !_selection.limits.singleSelect =>
                  () {
                    shots.addMore();
                    unawaited(item.close());
                  },
                _ => null,
              },
              // A shown item the selection refuses (a kind the chat denied
              // while the viewer was open) is reported and stays out, so
              // the send that follows has nothing and is no send.
              beforeSend: () {
                if (_selection.isNotEmpty) return;
                if (item.asset case final asset?) {
                  final shown = _$picker.shownItemOf(asset);
                  if (_selection.toggle(shown) case AttachToggle$Refused(
                    :final reason,
                  )) {
                    widget.panel.refused(shown, reason);
                  }
                }
              },
            ),
          ),
        ),
      );

  /// Opens the viewer over the picks, at [key]'s place among them (the
  /// preview's own index counts what the album may not hold).
  Future<void> _openSelected(MediaKey key, int _) async {
    final album = _$picker.selectedAlbumNow;
    final index = _$picker.selectedIndexOf(key);
    if (index == null) return;
    final pages = LibraryPages(library: _$picker.library, album: album);
    final source = LibraryGallerySource(pages, editor: _editor?.picker);
    try {
      await PickerViewer.show(
        context,
        source: source,
        initialIndex: index,
        selection: _$picker,
        labels: AttachLibraryLabels.gridOf(
          ChromeStringsScope.attachOf(context),
        ),
        gridPolicy: widget.panel.policy.libraryGrid,
        tokens: _tokens(context),
        players: widget.players,
        bottomBuilder: _viewerSlot,
        bottomSlotHoldsKeyboard: true,
        onReorder: _$picker.move,
        assetOf: _$picker.assetOf,
        title: widget.viewerTitle,
        subtitleOf: GalleryView.viewerInfoOf,
      );
    } finally {
      source.dispose();
      pages.dispose();
    }
  }

  LibraryGridTokens _tokens(BuildContext context, {TextStyle? title}) =>
      AttachLibrarySkin.tokensOf(
        context,
        title: title,
        background: ChromeThemeScope.attachOf(context).background,
        style: _look,
      );

  // The preview's own scroll controller, sharing the sheet's drag: the
  // grid keeps the page's while it stays mounted under the preview.
  ScrollController? _$previewController;
  ScrollController get _previewController => _$previewController ??=
      AttachSheetController.maybeOf(context)?.createScrollController() ??
      ScrollController();

  Widget _preview(BuildContext context) => ColoredBox(
    color: ChromeThemeScope.attachOf(context).background,
    // Its list fills it, so the area below the picks drags the sheet too.
    child: PickerSelectionPreview(
      key: const ValueKey('attach-gallery-preview'),
      selection: _$picker,
      editor: _editor?.picker,
      labels: AttachLibraryLabels.gridOf(ChromeStringsScope.attachOf(context)),
      policy: widget.panel.policy.libraryGrid,
      tokens: _tokens(context),
      // Clear of the bar at the bottom (the caption, the tabs), as the
      // grid keeps.
      padding:
          EdgeInsets.all(widget.panel.policy.libraryGrid.padding) +
          EdgeInsets.only(top: _floating?.height ?? 0) +
          EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      controller: _previewController,
      onOpen: (key, index) =>
          unawaited(_viewer.run(() => _openSelected(key, index))),
      onReorder: _$picker.move,
      // The marks the grid shows on the item (a video's duration, HD).
      assetOf: _$picker.assetOf,
      decorationBuilder: _previewMark,
      onRefused: (_, _) {},
    ),
  );

  // A pick that goes hidden is hidden in the preview as in the grid.
  Widget? _previewMark(BuildContext context, MediaKey key, Widget picture) {
    final style = _look.hidden;
    final asset = _$picker.assetOf(key);
    if (style == null || asset == null) return null;
    return GalleryHiddenPicture(
      id: AttachPickerSelection.itemOf(asset).id,
      selection: _selection,
      style: style,
      picture: picture,
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = ListenableBuilder(
      listenable: Listenable.merge([
        widget.panel.header,
        widget.panel.options,
        _$previewFade,
      ]),
      builder: (context, _) {
        // The preview fades over the grid where the header floats; elsewhere
        // it takes the grid's place at once.
        final previewing = widget.panel.header.value.previewing;
        final fades = widget.panel.policy.selectionHeader.floating != null;
        final share = fades ? _$previewFade.value : (previewing ? 1.0 : 0.0);
        // The grid stays mounted under the preview, still and hidden: back
        // from the preview it is as it was (its pages, its scroll).
        return Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: share == 1,
              child: TickerMode(
                enabled: !previewing,
                child: _grid(context, previewing: previewing),
              ),
            ),
            if (previewing || share > 0)
              IgnorePointer(
                ignoring: !previewing,
                child: Opacity(
                  opacity: share,
                  child: switch (widget.previewBuilder) {
                    final wrap? => wrap(context, _preview(context)),
                    null => _preview(context),
                  },
                ),
              ),
          ],
        );
      },
    );
    final page = Focus(
      focusNode: _restFocus,
      child: _ownsHeader && _floating == null
          // The header stands over the grid and the preview alike, so it
          // swaps between them as one.
          ? ColoredBox(
              color: ChromeThemeScope.attachOf(context).background,
              child: Column(
                children: [
                  // Once the picker has its albums (its access states and
                  // loading take the whole page).
                  ListenableBuilder(
                    listenable: _albums,
                    builder: (context, _) => switch (_albums.selected) {
                      _? =>
                        (widget.headerBuilder ?? AttachSelectionHeader.builder)(
                          context,
                          _parts(_title(context)),
                        ),
                      null => const SizedBox.shrink(),
                    },
                  ),
                  Expanded(child: body),
                ],
              ),
            )
          : body,
    );
    final gate = widget.panel.capabilities;
    if (gate == null) return page;
    // The chat's rights, by group: a slow mode tick does not reach here.
    return ValueListenableBuilder<Object?>(
      valueListenable: gate.sending,
      builder: (context, _, page) {
        if (!_deniedPage) return page!;
        return AttachDeniedPage(
          key: const ValueKey('attach-gallery-denied'),
          text: gate.denialText(
            AttachKind.photo,
            form: AttachDenialForm.galleryPage,
          ),
          form: widget.panel.policy.deniedForm,
          controller: widget.controller,
        );
      },
      child: page,
    );
  }

  // The part of the grid the pinned bar covers at the sheet's top: the
  // bar's height less where the grid starts there (the sheet's bleed and
  // the band over the grid, whose growth goes upward).
  double _pinnedOverGrid(BuildContext context) {
    if (_floating case final floating?) return floating.height;
    if (widget.pinnedItems == null) return 0;
    final size = MediaQuery.sizeOf(context);
    final policy = widget.panel.policy;
    final style = policy.selectionHeader;
    final band = _ownsHeader ? style.band : 0.0;
    return math.max(
      0,
      policy.pinnedBarHeight(size) - (policy.topBleed(size) + band),
    );
  }

  // Whether the header is the view's own, over the grid and the preview
  // (the album switcher in the pinned bar), rather than the picker's.
  bool get _ownsHeader =>
      widget.pinnedItems != null &&
      switch (widget.panel.policy.selectionHeader) {
        AttachSelectionHeaderStyle(floating: _?) =>
          widget.headerBuilder == null,
        final style => style.switcherPinned,
      };

  // The header floating over the grid and the preview, in the sheet's own
  // header; null for a header in the page.
  AttachFloatingHeaderStyle? get _floating =>
      _ownsHeader ? widget.panel.policy.selectionHeader.floating : null;

  // What the floating header follows of the page.
  final ValueNotifier<GalleryHeaderPage> _$headerPage = ValueNotifier(
    const GalleryHeaderPage(),
  );
  ScrollController? _scrolled;
  Timer? _hold;
  LibraryAlbumId? _albumShown;

  void _followPage() {
    _scrolled = widget.controller?..addListener(_followScroll);
    _albums.addListener(_followAlbum);
    _albumShown = _albums.selected?.id;
  }

  void _followScroll() {
    final style = _floating;
    final controller = _scrolled;
    if (style == null || controller == null || !controller.hasClients) return;
    _headerPage(scroll: style.scrollOf(controller.positions.first.pixels));
  }

  // Another album: the header stays as at the top while it takes the grid.
  void _followAlbum() {
    final album = _albums.selected?.id;
    final switched = _albumShown != null && album != null;
    if (album == _albumShown) return;
    _albumShown = album;
    final style = _floating;
    if (!switched || style == null) return;
    _hold?.cancel();
    _hold = Timer(style.albumHold, () => _headerPage(switchingAlbum: false));
    _headerPage(switchingAlbum: true);
  }

  void _headerPage({AttachHeaderScroll? scroll, bool? switchingAlbum}) {
    final page = _$headerPage.value;
    _$headerPage.value = GalleryHeaderPage(
      scroll: scroll ?? page.scroll,
      switchingAlbum: switchingAlbum ?? page.switchingAlbum,
    );
  }

  late final AnimationController _$previewFade = AnimationController(
    vsync: this,
    value: widget.panel.header.value.previewing ? 1 : 0,
  );

  late bool _previewShown = widget.panel.header.value.previewing;

  void _previewSwitched() {
    final fade = widget.panel.policy.selectionHeader.floating?.previewFade;
    if (fade == null) return;
    final previewing = widget.panel.header.value.previewing;
    if (previewing == _previewShown) return;
    _previewShown = previewing;
    final spec = fade.withSpeed(ChromeMotionScope.of(context).speed);
    _$previewFade
        .animateTo(
          previewing ? 1 : 0,
          duration: spec.duration,
          curve: spec.curve,
        )
        .whenCompleteOrCancel(() {
          if (mounted) widget.panel.header.switchSettled();
        });
  }

  // Whether the chat's rights leave the denial in the page's place.
  bool get _deniedPage {
    final gate = widget.panel.capabilities;
    return widget.panel.policy.galleryDeniedPage &&
        gate != null &&
        gate.denies(AttachKind.photo) &&
        gate.denies(AttachKind.video);
  }

  // The album of the grid, where the switcher stands apart from it.
  LibraryAlbumChoice? _$albums;
  LibraryAlbumChoice get _albums =>
      _$albums ??= LibraryAlbumChoice(_$picker.library);

  // The album switcher, over [_albums] as they are: the page's plain name,
  // with nothing to press, while there is no album to choose (the access is
  // gone, the chat allows no media).
  //
  // [text] is the header's own style for the name; null for the switcher's.
  Widget _title(BuildContext context, [TextStyle? text]) {
    final strings = ChromeStringsScope.attachOf(context);
    final tokens = _tokens(context, title: text);
    final name = Padding(
      key: const ValueKey('attach-gallery-title'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(
        strings.files.gallery.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tokens.title,
      ),
    );
    return ListenableBuilder(
      listenable: Listenable.merge([widget.panel.capabilities?.sending]),
      builder: (context, _) => _deniedPage
          ? name
          : FileGalleryTitle(
              albums: _albums,
              labels: AttachLibraryLabels.statesOf(strings),
              policy: widget.panel.policy.libraryGrid,
              tokens: tokens,
              // The album list in the sheet's classic menu.
              albumMenu: AttachMenu.presentAlbums,
              press: AttachFileSkin.press,
              child: name,
            ),
    );
  }

  GalleryHeaderParts _parts(Widget switcher) {
    final style = widget.panel.policy.selectionHeader;
    return GalleryHeaderParts(
      header: widget.panel.header,
      // A view on its own keeps the switcher in its header.
      style: _ownsHeader
          ? style
          : style.copyWith(showsSelection: false, switcherPinned: false),
      albumSwitcher: switcher,
      hasOverflow: widget.showsOverflow,
      titleBuilder: _title,
      overflow: widget.showsOverflow
          ? AttachOverflowButton(controller: widget.panel)
          : const SizedBox.shrink(),
    );
  }

  // The picker's header slot, where the header is not the view's own: the
  // album switcher the picker built, in the header.
  Widget _header(BuildContext context, Widget switcher) =>
      (widget.headerBuilder ?? AttachSelectionHeader.builder)(
        context,
        _parts(switcher),
      );

  // The title goes to the page's pinned bar once this frame is built: it is
  // another part of the tree. It follows the albums and the rights by itself.
  void _publishPinned() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    widget.pinnedItems?.call(
      Builder(
        builder: (context) {
          final parts = _parts(_title(context));
          return switch ((widget.pinnedItemsBuilder, _floating)) {
            (final items?, _) => items(context, parts),
            (null, final floating?) => _floatingHeader(
              context,
              parts,
              floating,
            ),
            (null, null) => AttachPinnedItems(parts: parts),
          };
        },
      ),
    );
  });

  Widget _floatingHeader(
    BuildContext context,
    GalleryHeaderParts parts,
    AttachFloatingHeaderStyle style,
  ) {
    final labels = AttachLibraryLabels.statesOf(
      ChromeStringsScope.attachOf(context),
    );
    return ListenableBuilder(
      listenable: Listenable.merge([
        _albums,
        widget.panel.capabilities?.sending,
      ]),
      builder: (context, _) => AttachFloatingHeader(
        parts: parts,
        style: style,
        page: _$headerPage,
        albumName: switch (_albums.selected) {
          final album? when !_deniedPage => labels.titleOf(album),
          _ => null,
        },
      ),
    );
  }

  Widget _grid(BuildContext context, {bool previewing = false}) {
    final strings = ChromeStringsScope.attachOf(context);
    final camera = widget.camera;
    final android =
        widget.panel.policy.libraryGrid == LibraryGridPolicy.$Android;
    // The sheet's, so a drag moves the sheet; on its own, the ambient one
    // or the view's.
    final controller =
        widget.controller ??
        PrimaryScrollController.maybeOf(context) ??
        (_$ownController ??= ScrollController());
    Widget picker({bool active = true}) => LibraryPicker(
      key: _$pickerKey,
      library: _$picker.library,
      selection: _$picker,
      // The camera's shots, ahead of the library; the first opens the
      // viewer on it.
      captures: _$shots?.list,
      // An edited photo shows edited in the grid, the strip and the viewer,
      // whose page has the tools.
      editor: _editor?.picker,
      labels: AttachLibraryLabels.gridOf(strings),
      stateLabels: AttachLibraryLabels.statesOf(strings),
      policy: widget.panel.policy.libraryGrid,
      tokens: _tokens(context),
      // The album list in the sheet's classic menu.
      albumMenu: AttachMenu.presentAlbums,
      albumChoice: _ownsHeader ? _albums : null,
      press: AttachFileSkin.press,
      bannerBuilder: (_, banner) => GalleryBanner(banner: banner, style: _look),
      players: widget.players,
      // A checked photo shows HD while the send options are high quality.
      highQuality: widget.panel.options.value.highQuality,
      viewerTitle: widget.viewerTitle,
      viewerSubtitleOf: GalleryView.viewerInfoOf,
      // A selected item a library change took away leaves the selection;
      // the ones after it move up a number.
      onRemoved: _$picker.remove,
      decorationBuilder: _cellMark,
      mediaAllowed: _mediaAllowed,
      cameraDenied: _cameraDenied,
      cameraSlotBuilder: camera == null || _kinds == null ? null : _cameraSlot,
      onCameraTap: camera == null
          ? null
          : () => unawaited(_camera.run(_openCaptureSurface)),
      onCameraLongPress: camera == null || !android
          ? null
          : () => unawaited(_camera.run(_systemCamera)),
      onCamera: camera == null
          ? null
          : () => unawaited(_camera.run(_systemCamera)),
      viewerBottomBuilder: _viewerSlot,
      viewerBottomSlotHoldsKeyboard: true,
      onViewerClosed: _viewerClosed,
      // A long press on the viewer strip's item drags it in the order.
      onReorder: _$picker.move,
      // Picks from another album keep their marks in the viewer's strip.
      viewerAssetOf: _$picker.assetOf,
      // The sheet's scroll controller: a drag on the grid raises the sheet
      // to its top before the grid scrolls, and at the grid's top lowers or
      // dismisses it, in one gesture.
      controller: controller,
      lookup: _$lookup,
      gridBuilder: (context, grid) => GalleryFastScroll(
        controller: controller,
        lookup: _$lookup,
        policy: widget.panel.policy,
        topInset: _pinnedOverGrid(context),
        child: grid,
      ),
      headerBuilder: _header,
      // Without a grid the page shows its own state, laid out where the sheet
      // at rest shows it and scrolling with the sheet.
      statusBuilder: (context, status) => GalleryStatusView(
        status: status,
        grid: widget.panel.policy.libraryGrid,
        style: _look,
        controller: controller,
        onCapture: camera == null || _kinds == null
            ? null
            : () => unawaited(_camera.run(_openCaptureSurface)),
        picture: widget.statePicture,
        topInset: _floating?.height ?? 0,
      ),
      // The bar pinned over the grid's top covers the viewer's flight as it
      // covers the cells (the bars over its bottom come as its padding).
      chromeOverGrid: EdgeInsets.only(top: _pinnedOverGrid(context)),
      topInset: _floating?.height ?? 0,
      active: active,
    );
    return switch (widget.active) {
      final active? => ValueListenableBuilder<bool>(
        valueListenable: active,
        builder: (context, shown, _) => picker(active: shown && !previewing),
      ),
      null => picker(active: !previewing),
    };
  }
}

/// The camera cell without a picture of the camera: no session yet, or the
/// camera denied. A tap on the cell still leads to the system camera.
class _CameraPlaceholder extends StatelessWidget {
  const _CameraPlaceholder({this.icon = true});

  /// Whether the camera's icon stands in the middle.
  final bool icon;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return ColoredBox(
      key: const ValueKey('attach-gallery-camera-placeholder'),
      color: palette.surfaceDim,
      child: icon
          ? Center(
              child: ChromeIcon(
                ChromeIconId.camera,
                size: GalleryAccessState.cameraIconSize,
                color: palette.onSurfaceMuted,
              ),
            )
          : null,
    );
  }
}

/// The caption bar of the viewer's bottom slot, on a dock of its own.
///
/// The viewer's caption is its own field over the sheet caption's text: its
/// own focus and keyboard, so the field the viewer takes away when it goes
/// is its own, never the sheet's. Whenever the viewer's chrome goes (a
/// dismiss drag starting, a tap that hides the chrome) and whenever the
/// viewer closes (back, the close button, a dismiss, a send), the field
/// lets go: its panel closes, its focus goes, the keyboard goes down.
///
/// The sheet's caption is as the viewer found it: a panel that was up is
/// still up, and its caption has the focus again (its keyboard held back);
/// otherwise the focus is in the sheet's route on [sheetRest], never the
/// caption, so a keyboard that was down stays down and one that was up
/// (down as the viewer opened) does not come back.
class _ViewerCaption extends StatefulWidget {
  const _ViewerCaption({
    required this.controller,
    required this.item,
    required this.sheetRest,
    required this.chromeShown,
    required this.beforeSend,
    this.addMore,
    super.key,
  });

  final AttachSendController controller;

  /// The item shown, whose caption the field edits (the shared one, or its
  /// own, by the policy's rule); null for the shared caption.
  final AttachItem? item;
  final FocusNode sheetRest;

  /// Whether the viewer's chrome (this slot in it) is shown: false the
  /// moment it starts to go (a dismiss drag, a close, a tap that hides it).
  final ValueListenable<bool> chromeShown;
  final VoidCallback beforeSend;

  /// The caption's add-photo button, in the camera's viewer: back to the
  /// camera for another shot; null for none.
  final VoidCallback? addMore;

  @override
  State<_ViewerCaption> createState() => _ViewerCaptionState();
}

class _ViewerCaptionState extends State<_ViewerCaption> {
  // The field's own text, drawn as the sheet's is: it holds the caption of
  // the item shown and is loaded again as the page changes.
  late final ComposerTextController? _text = widget.controller.host
      .createCaptionText();
  late final ComposerController _caption = ComposerController(text: _text);

  AttachSelection get _selection => widget.controller.selection;
  var _loading = false;

  RichText get _shownCaption => switch (widget.item) {
    final item? => _selection.captionOf(item.id),
    null => _selection.caption,
  };

  // Loads the shown item's caption, unless the field already holds it
  // (an edit of ours coming back), so the caret stays where it is.
  void _load() {
    final caption = _shownCaption;
    if (caption == _caption.richText) return;
    _loading = true;
    try {
      _caption.restore(caption);
    } finally {
      _loading = false;
    }
  }

  void _edited() {
    if (_loading) return;
    final text = _caption.richText;
    if (text == _shownCaption) return;
    switch (widget.item) {
      case final item?:
        _selection.setCaptionOf(item, text);
      case null:
        _selection.caption = text;
    }
  }

  late final AttachCaptionDock? _dock = widget.controller.host
      .createCaptionDock(_caption);
  // Whether the sheet's caption panel was up as the viewer opened.
  late bool _sheetPanelWasUp;

  @override
  void initState() {
    super.initState();
    // The sheet's caption rests under the viewer: its panel's search
    // closes and the search's keyboard goes; its panel stays up.
    widget.controller.captionDock?.settle();
    _sheetPanelWasUp = widget.controller.captionDock?.panelUp ?? false;
    widget.chromeShown.addListener(_onChrome);
    _load();
    _caption.text.addListener(_edited);
    _selection.captionChanges.addListener(_load);
  }

  @override
  void didUpdateWidget(_ViewerCaption oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chromeShown, widget.chromeShown)) {
      oldWidget.chromeShown.removeListener(_onChrome);
      widget.chromeShown.addListener(_onChrome);
    }
    // Another page: the field shows that item's caption.
    if (oldWidget.item?.id != widget.item?.id) _load();
  }

  // The chrome going (a dismiss drag starts, a tap hides it, a close): a
  // caption no one sees holds no keyboard.
  void _onChrome() {
    if (!widget.chromeShown.value) _letGo('the chrome goes');
  }

  void _letGo(String why) {
    final focused = _caption.focusNode.hasFocus;
    final panel = _dock?.panelUp ?? false;
    if (!focused && !panel) return;
    AttachLog.log(
      AttachLog.focus,
      'viewer caption lets go ($why): focus $focused, panel $panel',
    );
    _dock?.closePanel();
    if (focused) {
      _caption.focusNode.unfocus();
      unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
    }
  }

  @override
  void dispose() {
    _letGo('the viewer closes');
    widget.chromeShown.removeListener(_onChrome);
    final rest = widget.sheetRest;
    final sheetCaption = widget.controller.caption;
    final panelUp =
        _sheetPanelWasUp && (widget.controller.captionDock?.panelUp ?? false);
    // Once the viewer has gone, the focus is back in the sheet's route (a
    // route that asks for no focus of its own would leave it at the app's
    // root): on the caption under its panel, or on the sheet's rest.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (rest.context == null) return;
      AttachLog.log(
        AttachLog.focus,
        'viewer gone: focus back to the sheet '
        '(${panelUp ? 'the caption, its panel up' : 'its rest'})',
      );
      if (panelUp) {
        sheetCaption.requestFocus();
      } else {
        rest.requestFocus();
      }
    });
    _selection.captionChanges.removeListener(_load);
    _caption.text.removeListener(_edited);
    _dock?.dispose();
    _caption.dispose();
    _text?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    // Any close of the viewer lets go before it goes.
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _letGo('the viewer closes');
    },
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AttachCaptionBar(
          controller: widget.controller,
          caption: _caption,
          dock: _dock,
          beforeSend: widget.beforeSend,
          addMore: widget.addMore,
          timerFor: widget.item,
          showsCount: widget.controller.policy.panel.viewerSendShowsCount,
        ),
        switch (_dock) {
          final dock? => dock.buildPlace(context),
          // With no dock the viewer does not lift the slot: the keyboard's
          // inset or the safe area, whichever is taller, under the bar.
          null => SizedBox(
            height: math.max(
              MediaQuery.viewInsetsOf(context).bottom,
              MediaQuery.viewPaddingOf(context).bottom,
            ),
          ),
        },
      ],
    ),
  );
}
