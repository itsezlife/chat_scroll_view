import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// One action of an app sheet (`AppSheet`): an icon and its words, the whole
/// row a target that presses as the chrome does.
class AppSheetRow extends StatelessWidget {
  /// The row that says [label].
  const AppSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  /// The row's height, before the theme's density.
  static const double height = 56;

  /// What the action is, before the words.
  final IconData icon;

  /// The words.
  final String label;

  /// Called on a tap.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      child: ChromeInk(
        color: scheme.onSurface.withAlpha(0x14),
        hoverColor: scheme.onSurface.withAlpha(0x0A),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: height + theme.visualDensity.baseSizeAdjustment.dy,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 24, 8),
            child: Row(
              spacing: 16 + theme.visualDensity.horizontal * 2,
              children: [
                Icon(icon, color: scheme.onSurfaceVariant),
                Expanded(
                  child: Text(
                    label,
                    style: ChromeTypography.of(
                      context,
                    ).copyWith(color: scheme.onSurface),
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
