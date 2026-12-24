import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// Draws the picture of a state the **file browser** shows in place of files
/// (an empty folder, a search without results), over its stock words; an
/// answer of null is the stock picture. It fills the square it is given.
typedef FilesNoticePicture =
    Widget? Function(BuildContext context, FileBrowserNotice notice);

/// The attach strings and tokens as the media set's file rows and **file
/// browser** take them: one look for every surface of the attach sheet that
/// lists files.
abstract final class AttachFileSkin {
  /// The skin of a browser of [style] under [context], with the host's
  /// [noticePicture] over the states without a file.
  static FileBrowserSkin of(
    BuildContext context, {
    required FileBrowserStyle style,
    FilesNoticePicture? noticePicture,
  }) => FileBrowserSkin(
    style: style,
    labels: labelsOf(ChromeStringsScope.attachOf(context), style: style),
    tokens: tokensOf(context, style: style),
    glyph: glyph,
    press: press,
    noticePicture: noticePicture,
  );

  // --- A file row ---

  /// The colours of a file row and its badge; [behind] is the colour the row
  /// stands on, a card's when null.
  static FileRowTokens rowTokensOf(BuildContext context, {Color? behind}) {
    final palette = ChromeThemeScope.paletteOf(context);
    final files = ChromeThemeScope.attachOf(context).files;
    return FileRowTokens(
      name: files.name,
      subtitle: files.subtitle,
      badgeBlue: files.badgeBlue,
      badgeGreen: files.badgeGreen,
      badgeRed: files.badgeRed,
      badgeYellow: files.badgeYellow,
      badgeForeground: files.onColor,
      checkFill: palette.accent,
      checkMark: palette.onAccent,
      checkRing: behind ?? files.card,
      pressed: ChromeButtonInks.pressOf(palette),
    );
  }

  /// The units of a file's size.
  static FileSizeLabels sizesOf(AttachStrings strings) => FileSizeLabels(
    bytes: strings.files.byte,
    kilobytes: strings.files.kilobyte,
    megabytes: strings.files.megabyte,
    gigabytes: strings.files.gigabyte,
    decimalMark: strings.files.decimalMark,
  );

  /// The chrome's ink on a control of the browser or a file row.
  static Widget press(BuildContext context, FilePress press) {
    final ink = ChromeInk(
      color: press.color,
      hoverColor: ChromeButtonInks.hoverOf(ChromeThemeScope.paletteOf(context)),
      borderRadius: press.radius,
      onTap: press.onTap,
      child: press.child,
    );
    return switch (press.onLongPress) {
      null => ink,
      final onLongPress => GestureDetector(
        excludeFromSemantics: true,
        onLongPress: onLongPress,
        child: ink,
      ),
    };
  }

  // --- The browser ---

  /// The colours of a browser in [style]. Where its roots have no discs,
  /// its header's buttons are filled and its section headers muted.
  static FileBrowserTokens tokensOf(
    BuildContext context, {
    required FileBrowserStyle style,
  }) {
    final palette = ChromeThemeScope.paletteOf(context);
    final files = ChromeThemeScope.attachOf(context).files;
    final skeleton = ChromeThemeScope.placeholderOf(context).skeleton;
    final discs = style.folderRow.onDisc;
    return FileBrowserTokens(
      row: rowTokensOf(context),
      background: files.background,
      card: files.card,
      divider: files.divider,
      sectionHeader: discs ? files.sectionHeader : files.subtitle,
      resultsHeader: files.subtitle,
      accent: palette.accent,
      storageDisc: files.storageDisc,
      removableDisc: files.removableDisc,
      galleryDisc: files.galleryDisc,
      folderDisc: files.folderDisc,
      discForeground: files.onColor,
      title: files.name,
      icon: files.icon,
      buttonFill: discs ? files.button.withAlpha(0) : files.button,
      field: files.field,
      fieldText: files.name,
      fieldHint: files.subtitle,
      cursor: palette.accent,
      placeholder: skeleton,
      placeholderLight: skeleton.withValues(alpha: skeleton.a * 2),
      noticeGlyph: files.subtitle,
      noticeTitle: files.name,
      noticeText: files.subtitle,
    );
  }

  /// The colours of the gallery level: the grid, its access states and its
  /// album switcher on the browser's own background.
  static LibraryGridTokens gridTokensOf(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final files = ChromeThemeScope.attachOf(context).files;
    const base = LibraryGridTokens();
    return LibraryGridTokens(
      background: files.background,
      cameraSlotBackground: files.background,
      checkFill: palette.accent,
      accent: palette.accent,
      title: base.title.copyWith(color: files.name),
      text: base.text.copyWith(color: files.name),
      secondaryText: base.secondaryText.copyWith(color: files.subtitle),
      bannerFill: files.card,
      menuFill: files.card,
    );
  }

  /// The words of a browser in [style]. Where its roots have no line under
  /// them, the gallery and the system file picker are named by what they do.
  static FileBrowserLabels labelsOf(
    AttachStrings strings, {
    required FileBrowserStyle style,
  }) {
    final files = strings.files;
    return FileBrowserLabels(
      sizes: sizesOf(strings),
      title: files.title,
      back: files.back,
      search: files.search,
      clearSearch: files.clearSearch,
      closeSearch: files.closeSearch,
      sortByDate: files.sortByDate,
      sortByName: files.sortByName,
      rootOf: (root) => switch (root.kind) {
        FileRootKind.deviceStorage => _named(root, files.storage),
        FileRootKind.removableStorage => _named(root, files.removable),
        FileRootKind.appFolder => _named(root, files.appFolder),
        FileRootKind.gallery when !style.folderRow.showsSubtitle =>
          FileBrowserText(strings.chooseFromGallery),
        FileRootKind.gallery => _named(root, files.gallery),
        FileRootKind.systemFiles => FileBrowserText(strings.chooseFromFiles),
        FileRootKind.host => FileBrowserText(
          root.name ?? files.folder,
          files.folder,
        ),
      },
      folder: files.folder,
      pickedElsewhere: files.pickedElsewhere,
      recentFiles: strings.recentFiles,
      sentFiles: files.sentFiles,
      filesByName: files.filesByName,
      loading: files.loading,
      noFiles: _text(files.noFiles),
      emptyFolder: _text(files.emptyFolder),
      noResults: (query) =>
          FileBrowserText(files.noResultsTitle, files.noResultsText(query)),
      searchFailed: (_) =>
          FileBrowserText(files.searchFailedTitle, files.searchFailedText),
      noAccess: (access) =>
          FileBrowserText(files.noAccessTitle, switch (access) {
            FileRootAccess.available ||
            FileRootAccess.needsGrant => files.accessNeeded,
            FileRootAccess.denied => files.accessDenied,
            FileRootAccess.gone => files.accessGone,
          }),
      allowAccess: strings.libraryAllowAccess,
      openSettings: strings.libraryOpenSettings,
      dateOf: (date) => files.date(date.toLocal()),
    );
  }

  /// The chrome's icon for [glyph] where the registry has one, else the
  /// media set's.
  static Widget glyph(BuildContext context, FileBrowserGlyph glyph) =>
      switch (glyph) {
        FileBrowserGlyph.back => Transform.flip(
          flipX: Directionality.of(context) == TextDirection.rtl,
          child: const ChromeIcon(ChromeIconId.back),
        ),
        FileBrowserGlyph.search => const ChromeIcon(ChromeIconId.search),
        FileBrowserGlyph.close => const ChromeIcon(ChromeIconId.close),
        FileBrowserGlyph.folder => const ChromeIcon(ChromeIconId.folder),
        FileBrowserGlyph.gallery => const ChromeIcon(ChromeIconId.image),
        FileBrowserGlyph.noAccess => const ChromeIcon(ChromeIconId.lock),
        FileBrowserGlyph.clear ||
        FileBrowserGlyph.sortByDate ||
        FileBrowserGlyph.sortByName ||
        FileBrowserGlyph.deviceStorage ||
        FileBrowserGlyph.removableStorage ||
        FileBrowserGlyph.systemFiles ||
        FileBrowserGlyph.noFiles => FileBrowserGlyph.stock(context, glyph),
      };

  // A root under the name the system gave it, where it gave one.
  static FileBrowserText _named(FileRoot root, AttachFilesText words) =>
      FileBrowserText(root.name ?? words.title, words.text);

  static FileBrowserText _text(AttachFilesText words) =>
      FileBrowserText(words.title, words.text);
}
