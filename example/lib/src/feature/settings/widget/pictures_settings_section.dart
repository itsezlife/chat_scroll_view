import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart' show ChatAvatar;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The pictures the user makes for the app, in the settings: the profile
/// picture and the chats' background, each changed from the menu of its row.
class PicturesSettingsSections extends StatelessWidget {
  /// The sections over [pictures].
  const PicturesSettingsSections({
    required this.pictures,
    required this.name,
    super.key,
  });

  /// The user's name.
  final String name;

  /// Key of the profile picture's row, which opens its menu.
  static const ValueKey<String> avatarKey = ValueKey('settings-avatar');

  /// Key of the background's row, which opens its menu.
  static const ValueKey<String> wallpaperKey = ValueKey('settings-wallpaper');

  /// Key of the profile picture, once there is one.
  static const ValueKey<String> pictureKey = ValueKey('settings-avatar-image');

  /// The profile picture's side.
  static const double avatarSize = 40;

  /// What is kept, and how it is made.
  final AppPictures pictures;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<KeptEditsRecord>(
    valueListenable: pictures.kept,
    builder: (context, kept, _) => _sections(context, kept),
  );

  Widget _sections(BuildContext context, KeptEditsRecord kept) {
    final l10n = context.l10n;
    final surfaces = EditorSurfaces$Screen(pictures.editor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSection(
          title: l10n.settingsProfileSection,
          rows: [
            _MenuRow(
              rowKey: avatarKey,
              title: name,
              detail: l10n.settingsAvatar,
              leading: _Avatar(
                name: name,
                image: switch (kept.avatar) {
                  final avatar? => pictures.imageOf(avatar),
                  null => null,
                },
              ),
              entries: () => [
                ChromeMenuEntry.action(
                  id: 'edit',
                  icon: const ChromeIcon(ChromeIconId.image),
                  label: l10n.settingsPickPhoto,
                  onSelected: () => unawaited(
                    pictures.changeAvatar(context, surfaces: surfaces),
                  ),
                ),
                ChromeMenuEntry.action(
                  id: 'crop',
                  icon: const ChromeIcon(ChromeIconId.enlarge),
                  label: l10n.settingsCropOnly,
                  onSelected: () => unawaited(
                    pictures.changeAvatar(
                      context,
                      surfaces: surfaces,
                      cropOnly: true,
                    ),
                  ),
                ),
                if (kept.avatar != null)
                  ChromeMenuEntry.action(
                    id: 'remove',
                    icon: const ChromeIcon(ChromeIconId.delete),
                    label: l10n.settingsRemovePhoto,
                    destructive: true,
                    onSelected: () => unawaited(
                      pictures.removeAvatar(context, surfaces: surfaces),
                    ),
                  ),
              ],
            ),
          ],
        ),
        SettingsSection(
          title: l10n.settingsAppearanceSection,
          rows: [
            _MenuRow(
              rowKey: wallpaperKey,
              title: l10n.settingsWallpaper,
              detail: kept.wallpaper == null
                  ? l10n.settingsWallpaperDefault
                  : l10n.settingsWallpaperOwn,
              entries: () => [
                ChromeMenuEntry.action(
                  id: 'edit',
                  icon: const ChromeIcon(ChromeIconId.image),
                  label: l10n.settingsPickPhoto,
                  onSelected: () => unawaited(
                    pictures.changeWallpaper(context, surfaces: surfaces),
                  ),
                ),
                if (kept.wallpaper != null)
                  ChromeMenuEntry.action(
                    id: 'reset',
                    icon: const ChromeIcon(ChromeIconId.retry),
                    label: l10n.settingsWallpaperReset,
                    onSelected: () => unawaited(
                      pictures.resetWallpaper(context, surfaces: surfaces),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// A settings row whose tap opens a menu under it.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.rowKey,
    required this.title,
    required this.entries,
    required this.detail,
    this.leading,
  });

  final Key rowKey;
  final String title;
  final Widget? leading;
  final String detail;
  final List<ChromeMenuEntry> Function() entries;

  @override
  Widget build(BuildContext context) => ChromeMenuAnchor(
    look: const GlassMenuLook(),
    entries: entries,
    child: ChromeMenuTrigger(
      child: Builder(
        builder: (context) => SettingsRow(
          key: rowKey,
          title: title,
          detail: detail,
          leading: leading,
          onTap: () => unawaited(ChromeMenuAnchor.of(context).open()),
        ),
      ),
    ),
  );
}

/// The user's picture in its circle, over their initials.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.image});

  final String name;

  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    const size = PicturesSettingsSections.avatarSize;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ChatAvatar(
            chat: name,
            title: name,
            size: size,
            textSize: 16,
            saved: false,
            picture: false,
          ),
          if (image case final image?)
            ClipOval(
              child: Image(
                key: PicturesSettingsSections.pictureKey,
                image: ResizeImage(image, width: pixels, height: pixels),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
        ],
      ),
    );
  }
}
