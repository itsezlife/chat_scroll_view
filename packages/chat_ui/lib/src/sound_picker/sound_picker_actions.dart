import 'dart:async';

import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Lets the user pick an audio file; null when they picked none.
typedef ToneFilePicker = Future<ToneCandidate?> Function();

/// Asks the user whether to delete [tones].
typedef ToneDeletionQuestion = Future<bool> Function(List<NoticeTone> tones);

/// What a sound picker's surface does beside choosing, with no widget: a file
/// picked and made a tone, the user's own tones selected, deleted and shared.
///
/// One thing at a time: while a file is being picked or added [upload] does
/// nothing, while a question is open [delete] does nothing. The [picker] keeps
/// its rules; this only hands it what the user came to.
///
/// A listener added twice hears once. After [dispose] every call is a silent
/// no-op. The [picker] is not disposed
/// here.
final class SoundPickerActions implements Listenable {
  /// The actions over [picker].
  ///
  /// [pickFile] is the host's, null where it has none and nothing can be
  /// added. [onShare] gives the files of tones to another app, null where that
  /// is not offered. [onNotice] hears what to tell the user, the [picker]'s
  /// notices included.
  SoundPickerActions({
    required this.picker,
    ToneFilePicker? pickFile,
    ValueChanged<List<NoticeTone>>? onShare,
    ValueChanged<SoundPickerNotice>? onNotice,
  }) : _pickFile = pickFile,
       _onShare = onShare,
       _onNotice = onNotice {
    picker
      ..addListener(_tell)
      ..addNoticeListener(_notify);
  }

  /// What they are over.
  final SoundPickerController picker;

  final ToneFilePicker? _pickFile;
  final ValueChanged<List<NoticeTone>>? _onShare;
  final ValueChanged<SoundPickerNotice>? _onNotice;

  /// Whether a tone can be added here.
  bool get canUpload => _pickFile != null && picker.canAdd;

  /// Whether a file is being picked or added.
  bool get isUploading => _isPicking || picker.value is SoundPickerState$Adding;
  bool _isPicking = false;

  bool _isDisposed = false;

  /// Whether tones can be shared here.
  bool get canShare => _onShare != null;

  /// The user's tones that are selected, in the order of the list.
  List<NoticeTone> get selected => _selected.isEmpty
      ? const []
      : [
          for (final tone in _own)
            if (_selected.contains(tone.id)) tone,
        ];
  final Set<NoticeToneId> _selected = {};

  Iterable<NoticeTone> get _own => picker.value.tones.where(
    (tone) => tone.origin == NoticeToneOrigin.account,
  );

  /// Whether the user selects: a tap on a tone then selects it.
  bool get isSelecting => selected.isNotEmpty;

  /// Lets the user pick a file and makes a tone of it.
  Future<void> upload() async {
    final pick = _pickFile;
    if (_isDisposed || pick == null || !canUpload || isUploading) return;
    _isPicking = true;
    _tell();
    ToneCandidate? file;
    try {
      file = await pick();
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.pickFailed.report(error, stackTrace);
      if (!_isDisposed) _notify(const SoundPickerNotice.addFailed());
    }
    if (_isDisposed) return;
    _isPicking = false;
    if (file != null) unawaited(picker.add(file));
    _tell();
  }

  /// Selects the tone of [id], or no longer; whether it can be selected.
  bool toggle(NoticeToneId id) {
    if (_isDisposed || !_own.any((tone) => tone.id == id)) return false;
    if (!_selected.remove(id)) _selected.add(id);
    _tell();
    return true;
  }

  /// Selects nothing.
  void clearSelection() {
    if (_isDisposed || _selected.isEmpty) return;
    _selected.clear();
    _tell();
  }

  /// Shares the selected tones and ends the selection.
  void shareSelected() {
    final tones = selected;
    if (_isDisposed || tones.isEmpty) return;
    clearSelection();
    _onShare?.call(tones);
  }

  /// Deletes the tones of [ids] the user added, once [ask] says so; without
  /// [ask] at once.
  Future<void> delete(
    Iterable<NoticeToneId> ids, {
    ToneDeletionQuestion? ask,
  }) async {
    if (_isDisposed || _isAsking) return;
    final wanted = ids.toSet();
    final tones = [
      for (final tone in _own)
        if (wanted.contains(tone.id)) tone,
    ];
    if (tones.isEmpty) return;
    if (ask != null) {
      _isAsking = true;
      final bool isMeant;
      try {
        isMeant = await ask(tones);
      } finally {
        _isAsking = false;
      }
      if (_isDisposed || !isMeant) return;
    }
    clearSelection();
    await Future.wait([for (final tone in tones) picker.remove(tone.id)]);
  }

  bool _isAsking = false;

  void _notify(SoundPickerNotice notice) => _onNotice?.call(notice);

  final ControllerListeners<VoidCallback> _listeners = ControllerListeners();

  void _tell() => _listeners.tell((listener) => listener());

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  /// Lets go of the [picker].
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    picker
      ..removeListener(_tell)
      ..removeNoticeListener(_notify);
    _listeners.close();
  }
}
