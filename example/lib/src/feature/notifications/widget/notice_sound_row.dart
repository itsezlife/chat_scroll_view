import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart' show SoundPickerScope;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:l/l.dart';

/// The settings row of the sound of [scope]'s notices: its name, and a tap
/// opens the choice.
class NoticeSoundRow extends StatefulWidget {
  /// The row of [scope], whose name is [name].
  const NoticeSoundRow({
    required this.pickers,
    required this.scope,
    required this.name,
    super.key,
  });

  /// Opens the choice.
  final NoticeSoundPickers pickers;

  /// Whose sound it is.
  final SoundPickerScope scope;

  /// What the choice says of whose it is.
  final String name;

  @override
  State<NoticeSoundRow> createState() => _NoticeSoundRowState();
}

class _NoticeSoundRowState extends State<NoticeSoundRow> {
  NoticeSoundPickers get _pickers => widget.pickers;

  @override
  void initState() {
    super.initState();
    // A chosen tone is called by its name only once the tones are read.
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await _pickers.tones.load();
    } on Object catch (error, stackTrace) {
      l.w('The tones did not load: $error', stackTrace);
    }
  }

  // A tone that is gone plays the default.
  String _nameOf(NoticeSound sound) {
    final l10n = context.l10n;
    return switch (sound) {
      NoticeSound$None() => l10n.soundPickerNone,
      NoticeSound$Standard() => l10n.soundPickerStandard,
      NoticeSound$Tone(:final id) =>
        _pickers.tones.tones.value
                .where((tone) => tone.id == id)
                .firstOrNull
                ?.title ??
            l10n.soundPickerStandard,
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _pickers.settings.settings,
      ListenableBridge(_pickers.tones.tones),
    ]),
    builder: (context, _) => SettingsRow(
      title: context.l10n.soundPickerTitle,
      detail: _nameOf(
        widget.scope.soundIn(_pickers.settings.settings.value.sounds),
      ),
      onTap: () =>
          unawaited(_pickers.open(context, widget.scope, name: widget.name)),
    ),
  );
}
