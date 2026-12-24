import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/attach_file_skin.dart';
import 'package:attach_sheet/src/files/files_session.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/gallery/gallery_page.dart';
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
  /// [actions] are the host's rows after the roots, [thumbnailOf] a file's
  /// picture, [notice] the host's own empty states, and [onOpenSettings]
  /// leads to the system's settings from a root whose access was refused.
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
    FilesNoticeBuilder? notice,
    VoidCallback? onOpenSettings,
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
          recents: recents,
          search: search,
        ),
        library: library,
        actions: actions,
        thumbnailOf: thumbnailOf,
        notice: notice,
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
    required this.notice,
    required this.onOpenSettings,
  });

  final AttachPageScope scope;
  final FilesSession Function() open;
  final MediaLibrary? library;
  final List<FileBrowserAction> actions;
  final MediaKey? Function(IntakeFile file)? thumbnailOf;
  final FilesNoticeBuilder? notice;
  final VoidCallback? onOpenSettings;

  @override
  State<_FilesView> createState() => _FilesViewState();
}

class _FilesViewState extends State<_FilesView> {
  late final FilesSession _session = widget.open();
  // The album of the gallery level, chosen in the header.
  final LibraryAlbumChoice _albums = LibraryAlbumChoice();
  late final AppLifecycleListener _$lifecycle;
  // The gallery level's own, sharing the sheet's drag: during a level change
  // the list that leaves still holds the page's.
  ScrollController? _$gridScroll;
  // The bottom field stays for its motion after the search closed.
  Timer? _$fieldLeaves;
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
    _$fieldLeaves?.cancel();
    _$lifecycle.dispose();
    _panel.capabilities?.sending.removeListener(_rightsChanged);
    _scope.isActive.removeListener(_activeChanged);
    _session.dispose();
    _albums.dispose();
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
    final field = browses && (_$fieldLeaves != null || _fieldShown);
    _scope
      ..headerItems = browses
          ? _FilesHeader(browser: _browser, albums: _albums, onClose: _close)
          : null
      ..headerLeads = browses
      ..dismissGuard = browses ? _back : null
      ..tabBarHidden = browses && _fieldShown
      ..bottomSlot = field ? _FilesSearchField(browser: _browser) : null;
  }

  bool get _fieldShown => _fieldAtBottom && _searching;

  Future<bool> _back() async => !_browser.back();

  // The header's back at the root: the sheet's own, which asks before it
  // drops a selection.
  void _close() =>
      unawaited(AttachSheetController.of(context).requestDismiss());

  void _levelsChanged() {
    if (_headerAtTop && _browser.level is! FileBrowserLevel$Root) {
      _scope.requestExpansion();
    }
  }

  void _searchChanged() {
    final searching = _browser.search.value.isOpen;
    if (searching == _searching) return;
    _searching = searching;
    _$fieldLeaves?.cancel();
    _$fieldLeaves = null;
    if (searching) {
      _scope.requestExpansion();
    } else if (_fieldAtBottom) {
      _$fieldLeaves = Timer(_browser.policy.searchField.enterDuration, () {
        _$fieldLeaves = null;
        _place();
      });
    }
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

  // --- Content ---

  void _offerSelect(IntakeFile file, Rect row) => unawaited(
    AttachMenu.show(
      context,
      anchor: row,
      byHold: true,
      entries: [
        AttachMenuEntry(
          id: 'files-select',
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
      : _browser.policy.header.height;

  Widget _list(BuildContext context) => FileBrowserList(
    key: const ValueKey('attach-files-browser'),
    controller: _browser,
    skin: AttachFileSkin.of(context, policy: _browser.policy),
    scrollController: _scope.scrollController,
    // The sheet's bottom padding already counts the tabs, the panel, the
    // search field and the keyboard.
    padding: EdgeInsets.only(
      top: _top,
      bottom: MediaQuery.paddingOf(context).bottom,
    ),
    actions: widget.actions,
    gallery: widget.library == null ? null : _gallery,
    thumbnailOf: widget.thumbnailOf,
    notice: widget.notice,
    onOfferSelect: _offerSelect,
    onOpenSettings: widget.onOpenSettings,
  );

  Widget _gallery(BuildContext context, FileBrowserLevel$Gallery level) {
    final strings = ChromeStringsScope.attachOf(context);
    return Padding(
      padding: EdgeInsets.only(top: _top),
      child: FileGalleryLevel(
        controller: _browser,
        library: widget.library!,
        labels: GalleryView.gridLabelsOf(strings),
        stateLabels: GalleryView.stateLabelsOf(strings),
        tokens: AttachFileSkin.gridTokensOf(context),
        albums: _albums,
        scrollController: _$gridScroll ??= AttachSheetController.of(
          context,
        ).createScrollController(),
      ),
    );
  }
}

/// The browser's header as the page's items in the sheet's pinned header.
class _FilesHeader extends StatelessWidget {
  const _FilesHeader({
    required this.browser,
    required this.albums,
    required this.onClose,
  });

  final FileBrowserController browser;
  final LibraryAlbumChoice albums;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final skin = AttachFileSkin.of(context, policy: browser.policy);
    return _FieldRoot(
      child: FileBrowserHeader(
        key: const ValueKey('attach-files-header'),
        controller: browser,
        skin: skin,
        onBack: onClose,
        title: (context, level) => switch (level) {
          FileBrowserLevel$Gallery() => FileGalleryTitle(
            albums: albums,
            labels: GalleryView.stateLabelsOf(strings),
            policy: browser.policy.grid,
            tokens: AttachFileSkin.gridTokensOf(context),
            albumMenu: AttachMenu.presentAlbums,
            child: FileBrowserTitle(
              controller: browser,
              skin: skin,
              level: level,
            ),
          ),
          _ => null,
        },
      ),
    );
  }
}

/// The browser's search field in the page's bottom slot.
class _FilesSearchField extends StatelessWidget {
  const _FilesSearchField({required this.browser});

  final FileBrowserController browser;

  @override
  Widget build(BuildContext context) => _FieldRoot(
    child: FileBrowserSearchField(
      key: const ValueKey('attach-files-search'),
      controller: browser,
      skin: AttachFileSkin.of(context, policy: browser.policy),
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
