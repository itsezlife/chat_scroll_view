import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_settings.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:flutter/widgets.dart';

/// The settings page's section of what is opened once.
class OnceSettingsSection extends StatelessWidget {
  /// The section over [settings]; nothing until they are read.
  const OnceSettingsSection({required this.settings, super.key});

  /// What it shows and changes.
  final OnceSettings settings;

  /// Key of the row of the user's own view.
  static const ValueKey<String> ownCountsKey = ValueKey<String>(
    'settings-once-own-counts',
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => switch (settings.ownCounts) {
      final ownCounts? => SettingsSection(
        title: context.l10n.viewOnceSection,
        rows: [
          SettingsSwitchRow(
            key: ownCountsKey,
            title: context.l10n.viewOnceOwnCounts,
            detail: context.l10n.viewOnceOwnCountsDetail,
            value: settings.countsOwn,
            onChanged: (on) => unawaited(ownCounts.set(on)),
          ),
        ],
      ),
      null => const SizedBox.shrink(),
    },
  );
}
