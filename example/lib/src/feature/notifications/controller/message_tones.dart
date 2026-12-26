import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:l/l.dart';

/// "Save for notifications" over the media of the chats' messages: which
/// voice or music may become a tone, and making it one.
final class MessageTones {
  /// Saves into [tones] the bytes [read] gives of a message's file; null when
  /// there is none. A voice, which has no name, is called [voiceName], and
  /// [idOf] says which tone a file is once it is one.
  MessageTones({
    required ToneCatalog tones,
    required Future<Uint8List?> Function(ContentKey key) read,
    required String Function() voiceName,
    required NoticeToneId Function(ToneCandidate file) idOf,
  }) : _tones = tones,
       _saver = ToneSaver(tones),
       _read = read,
       _voiceName = voiceName,
       _idOf = idOf;

  // What a voice's file is, for the name it has none of.
  static const String _voiceEnding = '.ogg';

  final ToneCatalog _tones;
  final ToneSaver _saver;
  final Future<Uint8List?> Function(ContentKey key) _read;
  final String Function() _voiceName;
  final NoticeToneId Function(ToneCandidate file) _idOf;

  // Which are tones already is known only once the tones are read.
  bool _$isLoaded = false;
  bool _$isSaving = false;

  /// Whether [item] may be saved now. [isProtected]: nothing of the message
  /// may.
  bool offers(MediaItem item, {required bool isProtected}) {
    if (!_tones.rules.takesAny) return false;
    if (!_$isLoaded) unawaited(_load());
    return switch (_toneOf(item, isProtected: isProtected)) {
      final tone? => _saver.offers(tone),
      null => false,
    };
  }

  /// Saves [item]; null when it may not be, and while another is.
  Future<ToneSaving?> save(MediaItem item, {required bool isProtected}) async {
    final tone = _toneOf(item, isProtected: isProtected);
    if (_$isSaving || tone == null) return null;
    _$isSaving = true;
    try {
      final bytes = await _read(item.descriptor.key);
      if (bytes == null) {
        return const ToneSaving.failed(SoundPickerNotice.addFailed());
      }
      return await _saver.save(
        _toneOf(
          item,
          isProtected: isProtected,
          file: Uri.dataFromBytes(bytes),
        )!,
      );
    } on Object catch (error, stackTrace) {
      l.w("A message's sound did not read: $error", stackTrace);
      return const ToneSaving.failed(SoundPickerNotice.addFailed());
    } finally {
      _$isSaving = false;
    }
  }

  Future<void> _load() async {
    _$isLoaded = true;
    try {
      await _tones.load();
    } on Object catch (error, stackTrace) {
      _$isLoaded = false;
      l.w('The tones did not load: $error', stackTrace);
    }
  }

  // The item as a tone; null for one that is no sound, and for a file whose
  // size the message does not say.
  MessageTone? _toneOf(MediaItem item, {required bool isProtected, Uri? file}) {
    final MediaItem(:kind, :descriptor, :lifetime) = item;
    final isVoice = kind == MediaItemKind.voice;
    final bytes = descriptor.byteSize;
    if (bytes == null || !isVoice && kind != MediaItemKind.audio) return null;
    final candidate = ToneCandidate(
      file: file ?? Uri(),
      name:
          descriptor.fileName ??
          (isVoice ? '${_voiceName()}$_voiceEnding' : ''),
      bytes: bytes,
      length: descriptor.duration,
      mimeType: descriptor.mimeType,
    );
    return MessageTone(
      candidate,
      id: _idOf(candidate),
      isViewOnce: lifetime == MediaLifetime.once,
      isProtected: isProtected,
    );
  }
}
