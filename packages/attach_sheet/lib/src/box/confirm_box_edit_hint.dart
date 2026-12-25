import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Whether a confirm box still tells that a click on a photo edits it: until
/// the editor was opened so many times, over all boxes.
final class ConfirmBoxEditHint {
  /// A hint that goes for good after [times] opens, counted in [store].
  ConfirmBoxEditHint(this._store, {required this.times}) {
    unawaited(_read());
  }

  /// The namespace of the count.
  static const String namespace = 'attach_sheet';

  /// Its key.
  static const String key = 'box-edit-hint';

  static const int _version = 1;

  final KeyValueStore _store;

  /// How many opens it takes.
  final int times;

  int? _opened;
  bool _counted = false;
  bool _isDisposed = false;

  /// Whether to show it. False until the count is read.
  ValueListenable<bool> get isShown => _isShown;
  final ValueNotifier<bool> _isShown = ValueNotifier(false);

  Future<void> _read() async {
    final stored = await _store.read(namespace, key);
    if (_isDisposed) return;
    final opened = switch (stored) {
      StoredValue(version: _version, :final value) => int.tryParse(value) ?? 0,
      _ => 0,
    };
    _opened = opened;
    _isShown.value = opened < times;
  }

  /// The editor opened from the box: one box counts once.
  void editorOpened() {
    final opened = _opened;
    if (opened == null || opened >= times || _counted) return;
    _counted = true;
    _opened = opened + 1;
    unawaited(
      _store.write(
        namespace,
        key,
        StoredValue('${opened + 1}', version: _version),
      ),
    );
  }

  /// Stops telling.
  void dispose() {
    _isDisposed = true;
    _isShown.dispose();
  }
}
