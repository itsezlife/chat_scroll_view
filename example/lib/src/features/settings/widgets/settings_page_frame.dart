import 'package:bulletins/bulletins.dart' show BulletinSurface;
import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

/// A page of the settings' kind: the dim surface, the glass header with a
/// back and the [title] (and [actions]), and the [children] scrolling
/// under it. The page has its own notices (a [BulletinSurface]): [children]
/// are built with a context under it, so a notice raised from them shows on
/// this page, not behind it. Its text starts from the chrome text root.
class SettingsPageFrame extends StatefulWidget {
  /// A page titled [title] listing [children].
  const SettingsPageFrame({
    required this.title,
    required this.children,
    this.actions = const [],
    this.backKey,
    super.key,
  });

  /// The header's title.
  final String title;

  /// Builds the rows, under the header, from a context under the page's
  /// notices.
  final List<Widget> Function(BuildContext context) children;

  /// The header's buttons after the title.
  final List<Widget> actions;

  /// The back button's key, for a test.
  final Key? backKey;

  @override
  State<SettingsPageFrame> createState() => _SettingsPageFrameState();
}

class _SettingsPageFrameState extends State<SettingsPageFrame> {
  final HeaderTapGuard _guard = HeaderTapGuard();

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final top =
        MediaQuery.viewPaddingOf(context).top + GlassHeaderMetrics.barHeight;
    // Material's reorderable list and fields ink on a Material: a
    // transparent one, under the chrome text root.
    return Material(
      type: MaterialType.transparency,
      child: BulletinSurface(
        child: ChromeTextRoot(
          child: ColoredBox(
            color: palette.surfaceDim,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Builder(
                    builder: (context) => ListView(
                      padding: EdgeInsets.only(
                        top: top + 8,
                        bottom: MediaQuery.viewPaddingOf(context).bottom + 16,
                      ),
                      children: widget.children(context),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: GlassHeaderBar(
                    leading: GlassHeaderButton.back(
                      key: widget.backKey,
                      onPressed: () => _guard.run(
                        () => Navigator.of(context).maybePop(),
                        leaves: true,
                      ),
                    ),
                    title: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        widget.title,
                        style: ChromeTypography.of(context).copyWith(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w600,
                          color: palette.onSurface,
                        ),
                      ),
                    ),
                    actions: widget.actions,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A header button reading [label] in words ("Done", "Save"), on a glass
/// pill as the header's other buttons.
class SettingsHeaderTextButton extends StatelessWidget {
  /// A button reading [label], running [onPressed].
  const SettingsHeaderTextButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// The words.
  final String label;

  /// What a tap does; null greys it.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: GlassHeaderPill(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                label,
                style: ChromeTypography.of(context).copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: onPressed == null
                      ? palette.onSurfaceMuted
                      : palette.accent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
