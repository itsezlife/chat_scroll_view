import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// The audio of a message, as one that may become a tone.
@immutable
final class MessageTone {
  /// The audio [file].
  const MessageTone(
    this.file, {
    this.id,
    this.isViewOnce = false,
    this.isProtected = false,
  });

  /// The audio file.
  final ToneCandidate file;

  /// The tone it is once saved, or null when the host cannot tell before.
  final NoticeToneId? id;

  /// Whether it may be heard once only.
  final bool isViewOnce;

  /// Whether the chat or the message lets nothing be saved of it.
  final bool isProtected;
}

/// What came of saving a tone.
@immutable
sealed class ToneSaving {
  const ToneSaving._();

  /// It is in the catalogue as [tone].
  const factory ToneSaving.saved(NoticeTone tone) = ToneSaving$Saved;

  /// It is not, and [notice] is what to tell the user.
  const factory ToneSaving.failed(SoundPickerNotice notice) = ToneSaving$Failed;
}

/// See [ToneSaving.saved].
final class ToneSaving$Saved extends ToneSaving {
  /// It is in the catalogue as [tone].
  const ToneSaving$Saved(this.tone) : super._();

  /// The new tone.
  final NoticeTone tone;

  @override
  bool operator ==(Object other) =>
      other is ToneSaving$Saved && other.tone == tone;

  @override
  int get hashCode => Object.hash(ToneSaving$Saved, tone);

  @override
  String toString() => 'ToneSaving.saved($tone)';
}

/// See [ToneSaving.failed].
final class ToneSaving$Failed extends ToneSaving {
  /// It is not, and [notice] is what to tell the user.
  const ToneSaving$Failed(this.notice) : super._();

  /// What to tell the user.
  final SoundPickerNotice notice;

  @override
  bool operator ==(Object other) =>
      other is ToneSaving$Failed && other.notice == notice;

  @override
  int get hashCode => Object.hash(ToneSaving$Failed, notice);

  @override
  String toString() => 'ToneSaving.failed($notice)';
}

/// "Save for notifications" of a message: whether it is offered, and saving.
///
/// It is offered when the file passes the check an upload in the picker goes
/// through, so the two never disagree; when it is no tone yet; when it is
/// neither for one hearing nor protected; and when the host lets it.
final class ToneSaver {
  /// Saves into [catalog]. [isAllowed] is the host's own gate, asked each
  /// time; without one there is none.
  ToneSaver(this.catalog, {ValueGetter<bool>? isAllowed})
    : _isAllowed = isAllowed;

  /// Where the tones are.
  final ToneCatalog catalog;
  final ValueGetter<bool>? _isAllowed;

  bool _isSaving = false;

  /// Whether the menu of the message of [tone] offers to save it.
  bool offers(MessageTone tone) =>
      _allows(tone) &&
      catalog.rules.check(
            tone.file,
            saved: catalog.tones.value
                .where((tone) => tone.origin == NoticeToneOrigin.account)
                .length,
          ) ==
          null;

  /// Saves [tone]; null when it may not be saved at all, and while another is
  /// being saved.
  Future<ToneSaving?> save(MessageTone tone) async {
    if (_isSaving || !_allows(tone)) return null;
    _isSaving = true;
    try {
      return switch (await catalog.add(tone.file)) {
        ToneAddition$Added(:final tone) => ToneSaving.saved(tone),
        ToneAddition$Refused(:final reason) => ToneSaving.failed(
          SoundPickerNotice.refused(reason, catalog.rules),
        ),
      };
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.addFailed.report(error, stackTrace);
      return const ToneSaving.failed(SoundPickerNotice.addFailed());
    } finally {
      _isSaving = false;
    }
  }

  // Everything but the file's own check, whose answer can change while the
  // menu is open and is then told.
  bool _allows(MessageTone tone) =>
      !tone.isViewOnce &&
      !tone.isProtected &&
      !catalog.tones.value.any((known) => known.id == tone.id) &&
      (_isAllowed?.call() ?? true);
}
