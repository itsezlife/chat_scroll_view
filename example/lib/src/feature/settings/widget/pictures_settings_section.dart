import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/media_editor/data/demo_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart' show ChatAvatar;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The pictures the user makes for the app, in the settings: the profile
/// picture and the chats' background, each changed from the menu of its row.
class PicturesSettingsSections extends StatelessWidget {
  /// The sections over [pictures].
  const PicturesSettingsSections({required this.pictures, super.key});

  /// Key of the profile picture's row, which opens its menu.
  static const ValueKey<String> avatarKey = ValueKey('settings-avatar');

  /// Key of the background's row, which opens its menu.
  static const ValueKey<String> wallpaperKey = ValueKey('settings-wallpaper');

  /// Key of the profile picture, once there is one.
  static const ValueKey<String> pictureKey = ValueKey('settings-avatar-image');

  /// The profile picture's side.
  static const double avatarSize = 40;

  /// What is kept, and how it is made.
  final DemoPictures pictures;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<KeptEditsRecord>(
    valueListenable: pictures.kept,
    builder: (context, kept, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSection(
          title: 'Профиль',
          rows: [
            _MenuRow(
              rowKey: avatarKey,
              title: DemoOutbox.defaultSender,
              detail: 'Фото профиля',
              leading: _Avatar(
                image: switch (kept.avatar) {
                  final avatar? => pictures.imageOf(avatar),
                  null => null,
                },
              ),
              entries: () => [
                ChromeMenuEntry.action(
                  id: 'edit',
                  icon: const ChromeIcon(ChromeIconId.image),
                  label: 'Выбрать фото',
                  onSelected: () => unawaited(pictures.changeAvatar(context)),
                ),
                ChromeMenuEntry.action(
                  id: 'crop',
                  icon: const ChromeIcon(ChromeIconId.enlarge),
                  label: 'Только обрезать',
                  onSelected: () =>
                      unawaited(pictures.changeAvatar(context, cropOnly: true)),
                ),
                if (kept.avatar != null)
                  ChromeMenuEntry.action(
                    id: 'remove',
                    icon: const ChromeIcon(ChromeIconId.delete),
                    label: 'Удалить фото',
                    destructive: true,
                    onSelected: () => unawaited(pictures.removeAvatar(context)),
                  ),
              ],
            ),
          ],
        ),
        SettingsSection(
          title: 'Оформление',
          rows: [
            _MenuRow(
              rowKey: wallpaperKey,
              title: 'Фон чатов',
              detail: kept.wallpaper == null ? 'Стандартный' : 'Своё фото',
              entries: () => [
                ChromeMenuEntry.action(
                  id: 'edit',
                  icon: const ChromeIcon(ChromeIconId.image),
                  label: 'Выбрать фото',
                  onSelected: () =>
                      unawaited(pictures.changeWallpaper(context)),
                ),
                if (kept.wallpaper != null)
                  ChromeMenuEntry.action(
                    id: 'reset',
                    icon: const ChromeIcon(ChromeIconId.retry),
                    label: 'Вернуть стандартный',
                    onSelected: () =>
                        unawaited(pictures.resetWallpaper(context)),
                  ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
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
  const _Avatar({required this.image});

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
          const ChatAvatar(
            chat: DemoOutbox.defaultSender,
            title: DemoOutbox.defaultSender,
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
