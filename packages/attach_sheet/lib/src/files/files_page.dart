import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/attach_file_selection.dart';
import 'package:attach_sheet/src/files/attach_file_skin.dart';
import 'package:attach_sheet/src/files/attach_library_labels.dart';
import 'package:attach_sheet/src/files/attach_library_skin.dart';
import 'package:attach_sheet/src/files/files_session.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/gallery/gallery_access_state.dart';
import 'package:attach_sheet/src/gallery/gallery_banner.dart';
import 'package:attach_sheet/src/limits/attach_denied_page.dart';
import 'package:attach_sheet/src/limits/attach_op.dart';
import 'package:attach_sheet/src/page/attach_page.dart';
import 'package:attach_sheet/src/page/attach_page_scope.dart';
import 'package:attach_sheet/src/panel/attach_panel.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:attach_sheet/src/sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// Builds a state the **file browser** shows in place of files (an empty
/// folder, a search without results); an answer of null is the stock one.
typedef FilesNoticeBuilder =
    Widget? Function(BuildContext context, FileBrowserNotice notice);

/// The stock **Files page**: the **file browser** of the sheet's platform
/// over the host's file source, its picks joined to the open's **attach
/// selection** as files or audio, checked against the attach limits.
///
/// - The browser's header is the page's: pinned at the sheet's top, back
///   closing the search, then a level, then the sheet. Entering a level or
///   searching raises the sheet where the header shows only at its top.
/// - Where the platform searches from the bottom, the field stands in the
///   page's bottom slot and the tab bar is away while it is open.
/// - A file the browser delivers (a tap where the platform sends at once, an
///   open for one item) is selected and sent through the panel.
/// - A chat that denies files shows the denial in the browser's place.
abstract final class FilesPage {
  /// The Files page over [source], which stays the host's, as every source
  /// here does.
  ///
  /// [recents] are asked in order, the first with files shown; [search] adds
  /// results from beyond the device. [library] is behind the source's
  /// gallery root, which is left out without one. [items] is shared with the
  /// send, so the host reads a file back by its item.
  ///
  /// [actions] are the host's rows after the roots and [thumbnailOf] a file's
  /// picture. [noticePicture] puts the host's picture over the words of an
  /// empty state, and [notice] replaces the whole state; [galleryPicture] does
  /// the first for the states of the gallery level. [onOpenSettings]
  /// leads to the system's settings from a root whose access was refused.
  /// [opens] says whether a picked file can be read; one that cannot is
  /// refused as unreadable.
  static AttachPage create({
    required FileSource source,
    required FileIntake intake,
    required String label,
    required Widget icon,
    List<RecentFiles> recents = const [],
    FileSearchSource? search,
    MediaLibrary? library,
    IntakeItems? items,
    List<FileBrowserAction> actions = const [],
    MediaKey? Function(IntakeFile file)? thumbnailOf,
    FilesNoticePicture? noticePicture,
    FilesNoticeBuilder? notice,
    GalleryStatePicture? galleryPicture,
    VoidCallback? onOpenSettings,
    FileOpens opens = AttachFileSelection.opensOnDevice,
  }) {
    final known = items ?? IntakeItems();
    return AttachPage(
      id: AttachPageId.files,
      label: label,
      icon: icon,
      builder: (context, scope) => _FilesView(
        scope: scope,
        open: () => FilesSession(
          panel: scope.panel,
          source: source,
          intake: intake,
          items: known,
          gallery: library != null,
          opens: opens,
          recents: recents,
          search: search,
        ),
        library: library,
        actions: actions,
        thumbnailOf: thumbnailOf,
        noticePicture: noticePicture,
        notice: notice,
        galleryPicture: galleryPicture,
        onOpenSettings: onOpenSettings,
      ),
    );
  }
}

class _FilesView extends StatefulWidget {
  const _FilesView({
    required this.scope,
    required this.open,
    required this.library,
    required this.actions,
    required this.thumbnailOf,
    required this.noticePicture,
    required this.notice,
    required this.galleryPicture,
    required this.onOpenSettings,
  });

  final AttachPageScope scope;
  final FilesSession Function() open;
  final MediaLibrary? library;
  final List<FileBrowserAction> actions;
  final MediaKey? Function(IntakeFile file)? thumbnailOf;
  final FilesNoticePicture? noticePicture;
  final FilesNoticeBuilder? notice;
  final GalleryStatePicture? galleryPicture;
  final VoidCallback? onOpenSettings;

  @override
  State<_FilesView> createState() => _FilesViewState();
}

class _FilesViewState extends State<_FilesView> {
  late final FilesSession _session = widget.open();
  // The album of the gallery level, chosen in the header.
  late final LibraryAlbumChoice? _albums = switch (widget.library) {
    final library? => LibraryAlbumChoice(library),
    null => null,
  };
  late final AppLifecycleListener _$lifecycle;
  // The gallery level's own, sharing the sheet's drag: during a level change
  // the list that leaves still holds the page's.
  ScrollController? _$gridScroll;
  bool _searching = false;
  bool _placing = false;

  AttachPageScope get _scope => widget.scope;
  AttachSendController get _panel => _scope.panel;
  AttachSheetPolicy get _policy => _panel.policy;
  FileBrowserController get _browser => _session.browser;

  bool get _fieldAtBottom =>
      _browser.policy.searchPlacement == FileSearchPlacement.bottom;

  // Whether the header shows only while the sheet is at its top.
  bool get _headerAtTop => _policy.selectionHeader.closeInPinnedBar;

  @override
  void initState() {
    super.initState();
    _browser.levels.addListener(_levelsChanged);
    _browser.search.addListener(_searchChanged);
    _scope.isActive.addListener(_activeChanged);
    _panel.capabilities?.sending.addListener(_rightsChanged);
    // Files come and go while the user is elsewhere.
    _$lifecycle = AppLifecycleListener(onResume: _browser.refresh);
    _place();
  }

  @override
  void dispose() {
    _$lifecycle.dispose();
    _panel.capabilities?.sending.removeListener(_rightsChanged);
    _scope.isActive.removeListener(_activeChanged);
    _session.dispose();
    _albums?.dispose();
    _$gridScroll?.dispose();
    super.dispose();
  }

  // --- Placement in the sheet ---

  /// Hands the sheet the page's parts after the frame: they are built above
  /// the page.
  void _place() {
    if (_placing) return;
    _placing = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _placing = false;
        if (mounted) _placeNow();
      })
      ..ensureVisualUpdate();
  }

  void _placeNow() {
    final browses = !_session.denied;
    _scope
      ..headerItems = browses
          ? _FilesHeader(
              browser: _browser,
              skinOf: _skinOf,
              galleryOf: _galleryOf,
              albums: _albums,
              onClose: _close,
            )
          : null
      ..headerLeads = browses
      ..dismissGuard = browses ? _back : null
      ..tabBarHidden = browses && _fieldAtBottom && _searching
      // The field comes and goes by itself and takes no room while the search
      // is closed, so it stands there throughout.
      ..bottomSlot = browses && _fieldAtBottom
          ? _FilesSearchField(browser: _browser, skinOf: _skinOf)
          : null;
  }

  Future<bool> _back() async => !_browser.back();

  // The header's back at the root: the sheet's own, which asks before it
  // drops a selection.
  void _close() =>
      unawaited(AttachSheetController.of(context).requestDismiss());

  void _levelsChanged() {
    if (_headerAtTop && !_browser.level.isRoot) {
      _scope.requestExpansion();
    }
  }

  void _searchChanged() {
    final searching = _browser.search.value.isOpen;
    if (searching == _searching) return;
    _searching = searching;
    if (searching) _scope.requestExpansion();
    _place();
  }

  // A search left open would raise the keyboard as its page comes back.
  void _activeChanged() {
    if (!_scope.isActive.value) _browser.closeSearch();
  }

  // The chat's rights by group: a slow mode tick does not reach here.
  void _rightsChanged() {
    if (_session.denied) _browser.closeSearch();
    _place();
    setState(() {});
  }

  // --- Look ---

  FileBrowserSkin _skinOf(BuildContext context) => AttachFileSkin.of(
    context,
    style: _policy.fileBrowserStyle,
    noticePicture: widget.noticePicture,
  );

  FileBrowserGallery? _galleryOf(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    return switch (widget.library) {
      final library? => FileBrowserGallery(
        library: library,
        labels: AttachLibraryLabels.gridOf(strings),
        stateLabels: AttachLibraryLabels.statesOf(strings),
        tokens: AttachLibrarySkin.tokensOf(
          context,
          background: ChromeThemeScope.attachOf(context).files.background,
          style: _policy.galleryStyle,
        ),
        albumMenu: AttachMenu.presentAlbums,
      ),
      null => null,
    };
  }

  // --- Content ---

  void _offerSelect(IntakeFile file, Rect row) => unawaited(
    AttachMenu.show(
      context,
      anchor: row,
      byHold: true,
      entries: [
        AttachMenuEntry(
          id: 'files-select',
          icon: ChromeIconId.select,
          label: ChromeStringsScope.attachOf(context).librarySelect,
          onSelected: (_) async => _browser.select(file),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => switch (_panel.capabilities) {
    // Files denied: the tab stays, its content is the denial text.
    final gate? when _session.denied => AttachDeniedPage(
      key: const ValueKey('attach-files-denied'),
      text: gate.denialText(
        AttachKind.file,
        form: switch (_policy.deniedForm) {
          AttachDeniedForm.text => AttachDenialForm.filesPage,
          AttachDeniedForm.emptyState => AttachDenialForm.filesEmptyState,
        },
      ),
      form: _policy.deniedForm,
      controller: _scope.scrollController,
    ),
    _ => _list(context),
  };

  // What the header, or the grabber's band under it, takes of the top.
  double get _top => _headerAtTop
      ? _policy.selectionHeader.band
      : _policy.fileBrowserStyle.header.height;

  Widget _list(BuildContext context) => FileBrowserList(
    key: const ValueKey('attach-files-browser'),
    controller: _browser,
    skin: _skinOf(context),
    scrollController: _scope.scrollController,
    // The sheet's bottom padding already counts the tabs, the panel, the
    // search field and the keyboard.
    padding: EdgeInsets.only(
      top: _top,
      bottom: MediaQuery.paddingOf(context).bottom,
    ),
    actions: widget.actions,
    gallery: _galleryLevel,
    thumbnailOf: widget.thumbnailOf,
    notice: widget.notice,
    onOfferSelect: _offerSelect,
    onOpenSettings: widget.onOpenSettings,
  );

  ScrollController _gridScroll(BuildContext context) => _$gridScroll ??=
      AttachSheetController.of(context).createScrollController();

  // Its root is not offered without a library.
  Widget _galleryLevel(BuildContext context, FileBrowserLevel$Gallery level) =>
      switch (_galleryOf(context)) {
        FileBrowserGallery(
          :final library,
          :final labels,
          :final stateLabels,
          :final tokens,
        ) =>
          Padding(
            padding: EdgeInsets.only(top: _top),
            child: FileGalleryLevel(
              controller: _browser,
              library: library,
              labels: labels,
              stateLabels: stateLabels,
              tokens: tokens,
              albums: _albums,
              scrollController: _gridScroll(context),
              // As the Gallery page shows them, without a camera.
              statusBuilder: (context, status) => GalleryStatusView(
                status: status,
                grid: _browser.policy.grid,
                style: _policy.galleryStyle,
                controller: _gridScroll(context),
                picture: widget.galleryPicture,
              ),
              bannerBuilder: (_, banner) =>
                  GalleryBanner(banner: banner, style: _policy.galleryStyle),
              press: AttachFileSkin.press,
            ),
          ),
        null => const SizedBox.expand(),
      };
}

/// The browser's header as the page's items in the sheet's pinned header.
class _FilesHeader extends StatelessWidget {
  const _FilesHeader({
    required this.browser,
    required this.skinOf,
    required this.galleryOf,
    required this.albums,
    required this.onClose,
  });

  final FileBrowserController browser;
  final FileBrowserSkin Function(BuildContext context) skinOf;
  final FileBrowserGallery? Function(BuildContext context) galleryOf;
  final LibraryAlbumChoice? albums;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final skin = skinOf(context);
    return _FieldRoot(
      child: FileBrowserHeader(
        key: const ValueKey('attach-files-header'),
        controller: browser,
        skin: skin,
        onBack: onClose,
        title: (context, level) => FileBrowserTitle(
          controller: browser,
          skin: skin,
          level: level,
          gallery: galleryOf(context),
          albums: albums,
        ),
      ),
    );
  }
}

/// The browser's search field in the page's bottom slot.
class _FilesSearchField extends StatelessWidget {
  const _FilesSearchField({required this.browser, required this.skinOf});

  final FileBrowserController browser;
  final FileBrowserSkin Function(BuildContext context) skinOf;

  @override
  Widget build(BuildContext context) => _FieldRoot(
    child: FileBrowserSearchField(
      key: const ValueKey('attach-files-search'),
      controller: browser,
      skin: skinOf(context),
    ),
  );
}

/// Text under the chrome's style for a browser's part that holds the search
/// field: the field's style stands alone, so it has to name its baseline.
class _FieldRoot extends StatelessWidget {
  const _FieldRoot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: ChromeTypography.of(
      context,
    ).copyWith(textBaseline: TextBaseline.alphabetic),
    child: child,
  );
}
