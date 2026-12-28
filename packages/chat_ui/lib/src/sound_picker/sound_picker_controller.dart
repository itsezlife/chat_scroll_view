import 'dart:async';

import 'package:chat_ui/src/listeners/controller_listeners.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_scope.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// Choosing the sound of a chat's notices, or of a kind of chat's, with no
/// widget: the host's choices and its tone catalogue in, one
/// [SoundPickerState] out, and what the user does in it.
///
/// ```dart
/// final picker = SoundPickerController(
///   scope: SoundPickerScope.chat(chat.id, chat.kind),
///   policy: SoundPickerPolicy.of(platform),
///   catalog: tones,
///   sounds: () => settings.value.sounds,
///   onSave: settings.saveSounds,
///   onPreview: (preview) => switch (preview) {
///     SoundPreview$Play(:final sound) => samples.play(sound),
///     SoundPreview$Stop() => samples.stop(),
///   },
/// );
/// ```
///
/// ## What the user does
///
/// | Call | The choice | The preview |
/// | --- | --- | --- |
/// | [choose], a row | that row | the last one stops; it plays, unless it is none or its file is not here yet |
/// | [choose], the same row in [SoundPickerPolicy.tapWindow] | — | — |
/// | [moveVolume] | its volume | — |
/// | [setVolume] | its volume | plays again at it |
/// | [add] | the new tone, by [SoundPickerPolicy.choosesAdded] | stops when the choice changed |
/// | [remove], the chosen tone | the default | stops |
/// | [confirm] | is saved | — |
/// | [dispose] | is saved, by [SoundPickerPolicy.saves] | stops |
///
/// Only what the user changed is saved: a picker that was opened and left
/// saves nothing.
///
/// ## Listeners
///
/// [addListener] hears [value] change and [addNoticeListener] what to tell
/// the user. A listener added twice hears once. After [dispose] every call is
/// a silent no-op.
final class SoundPickerController implements ValueListenable<SoundPickerState> {
  /// A picker of the sound of [scope], loading [catalog] at once.
  ///
  /// [sounds] reads the choices as they are now, [onSave] takes them with the
  /// new one, and [onPreview] is bound to the host's sample player. The
  /// [catalog] is the host's and is not disposed here. [clock] gives a time
  /// that never goes back, for tests.
  SoundPickerController({
    required this.scope,
    required this.policy,
    required ToneCatalog catalog,
    required ValueGetter<NoticeSounds> sounds,
    required ValueChanged<NoticeSounds> onSave,
    required ValueChanged<SoundPreview> onPreview,
    ValueGetter<Duration>? clock,
  }) : _catalog = catalog,
       _sounds = sounds,
       _onSave = onSave,
       _onPreview = onPreview,
       _clock = clock ?? _elapsed {
    final sounds = _sounds();
    final own = scope.ownIn(sounds);
    final current = scope.soundIn(sounds);
    _row = own == null && policy.defaultFollowsKind
        ? const NoticeSound.standard()
        : current.withVolume(null);
    _volume = own?.volume;
    _kindVolume = current.volume;
    if (policy.offersTones) {
      _catalog.tones.addListener(_refresh);
      unawaited(load());
    } else {
      _isLoaded = true;
      _refresh();
    }
  }

  /// Whose sound is chosen.
  final SoundPickerScope scope;

  /// The rules.
  final SoundPickerPolicy policy;

  final ToneCatalog _catalog;
  final ValueGetter<NoticeSounds> _sounds;
  final ValueChanged<NoticeSounds> _onSave;
  final ValueChanged<SoundPreview> _onPreview;
  final ValueGetter<Duration> _clock;

  /// The chosen row, with no volume.
  late NoticeSound _row;

  /// The volume chosen for the scope itself; without one, the kind's.
  double? _volume;
  double? _kindVolume;

  /// Whether the user changed something that is not saved.
  bool _isTouched = false;

  bool _isLoading = false;
  bool _isLoaded = false;
  bool _isAdding = false;
  final Set<NoticeToneId> _removing = {};

  /// Whether a preview was started and not stopped since.
  bool _isPreviewing = false;

  /// Which preview is the last one, so that a file looked up for an earlier
  /// one is not played.
  int _previewTurn = 0;

  /// The row tapped last, and when.
  NoticeSound? _tappedRow;
  Duration _tappedAt = Duration.zero;

  static final Stopwatch _stopwatch = Stopwatch()..start();
  static Duration _elapsed() => _stopwatch.elapsed;

  final ControllerValue<SoundPickerState> _$state = ControllerValue(
    const SoundPickerState.loading(chosen: NoticeSound.none()),
  );

  @override
  SoundPickerState get value => _$state.value;

  /// Whether the user can add a tone here.
  bool get canAdd => policy.offersTones && _catalog.rules.takesAny;

  /// Whether [dispose] was called.
  bool get isDisposed => _isDisposed;
  bool _isDisposed = false;

  final ControllerListeners<ValueChanged<SoundPickerNotice>> _noticeListeners =
      ControllerListeners();

  @override
  void addListener(VoidCallback listener) => _$state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _$state.removeListener(listener);

  /// Hears what to tell the user, on the surface the picker is on.
  void addNoticeListener(ValueChanged<SoundPickerNotice> listener) =>
      _noticeListeners.add(listener);

  /// Stops [listener] from hearing it.
  void removeNoticeListener(ValueChanged<SoundPickerNotice> listener) =>
      _noticeListeners.remove(listener);

  void _notify(SoundPickerNotice notice) {
    _noticeListeners.tell((listener) => listener(notice));
  }

  /// Brings the tones up to date again, after [SoundPickerState.failed].
  Future<void> load() async {
    if (_isDisposed || _isLoading || !policy.offersTones) return;
    _isLoading = true;
    _refresh();
    try {
      await _catalog.load();
      _isLoaded = true;
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.loadFailed.report(error, stackTrace);
      _isLoaded = false;
    } finally {
      _isLoading = false;
      _refresh();
    }
  }

  /// Chooses the row of [sound]; its own volume says nothing.
  void choose(NoticeSound sound) {
    if (_isDisposed || !_isListed(sound)) return;
    final row = sound.withVolume(null);
    final now = _clock();
    final isRepeated = _tappedRow == row && now - _tappedAt < policy.tapWindow;
    _tappedRow = row;
    _tappedAt = now;
    if (isRepeated) return;
    _pick(row);
    _preview();
  }

  bool _isListed(NoticeSound sound) =>
      sound is! NoticeSound$Tone ||
      value.tones.any((tone) => tone.id == sound.id);

  void _pick(NoticeSound sound) {
    _row = sound.withVolume(null);
    _changed();
  }

  // The user changed the choice.
  void _changed() {
    _isTouched = true;
    _refresh();
    if (policy.saves == SoundPickerSaves.atOnce) _save();
  }

  void _save() {
    if (!_isTouched) return;
    _isTouched = false;
    final follows = policy.defaultFollowsKind && _row is NoticeSound$Standard;
    _onSave(scope.choose(_sounds(), follows ? null : _row.withVolume(_volume)));
  }

  void _refresh() {
    if (_isDisposed) return;
    final tones = policy.offersTones
        ? _catalog.tones.value
        : const <NoticeTone>[];
    final row = _row;
    final isGone =
        _isLoaded &&
        row is NoticeSound$Tone &&
        !tones.any((tone) => tone.id == row.id);
    final chosen = (isGone ? const NoticeSound.standard() : row).withVolume(
      _volume ?? _kindVolume,
    );
    final phase = switch ((_isAdding, _isLoading, _isLoaded)) {
      (true, _, _) => SoundPickerState.adding,
      (_, true, _) => SoundPickerState.loading,
      (_, _, true) => SoundPickerState.ready,
      _ => SoundPickerState.failed,
    };
    _$state.value = phase(chosen: chosen, tones: tones);
  }

  /// The volume while the user still moves it.
  void moveVolume(double volume) {
    if (_isDisposed || !policy.offersVolume || !value.hasVolume) return;
    _volume = volume.clamp(policy.leastVolume, 1);
    _isTouched = true;
    _refresh();
  }

  /// The volume the user came to.
  void setVolume(double volume) {
    if (_isDisposed || !policy.offersVolume || !value.hasVolume) return;
    _volume = volume.clamp(policy.leastVolume, 1);
    _changed();
    _preview();
  }

  void _preview() {
    _stopPreview();
    final sound = switch ((scope, value.chosen)) {
      // The default of a chat that follows its kind is what its kind has.
      (SoundPickerScope$Chat(:final kind), NoticeSound$Standard())
          when policy.defaultFollowsKind =>
        SoundPickerScope.kind(kind).soundIn(_sounds()),
      (_, final chosen) => chosen,
    };
    if (sound.isSilent) return;
    if (sound is NoticeSound$Tone) {
      unawaited(_previewTone(sound));
    } else {
      _play(PlayableNoticeSound.standard(volume: sound.volume));
    }
  }

  // A tone whose file is not here is not played, and nothing in its place:
  // the user asked to hear that one. Asking for it brings it.
  Future<void> _previewTone(NoticeSound$Tone sound) async {
    final turn = _previewTurn;
    final ToneFile file;
    try {
      file = await _catalog.resolve(sound.id);
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.resolveFailed.report(error, stackTrace);
      return;
    }
    if (_isDisposed || turn != _previewTurn) return;
    if (file is ToneFile$Ready) {
      _play(PlayableNoticeSound.file(file.uri, volume: sound.volume));
    }
  }

  void _play(PlayableNoticeSound sound) {
    _isPreviewing = true;
    _onPreview(SoundPreview.play(sound));
  }

  void _stopPreview() {
    _previewTurn++;
    if (!_isPreviewing) return;
    _isPreviewing = false;
    _onPreview(const SoundPreview.stop());
  }

  /// Makes a tone of a file the user picked, when it may be one.
  Future<void> add(ToneCandidate candidate) async {
    if (_isDisposed || _isAdding || !canAdd) return;
    final rules = _catalog.rules;
    final saved = value.tones
        .where((tone) => tone.origin == NoticeToneOrigin.account)
        .length;
    if (rules.check(candidate, saved: saved) case final reason?) {
      return _notify(SoundPickerNotice.refused(reason, rules));
    }
    _isAdding = true;
    _refresh();
    ToneAddition? addition;
    try {
      addition = await _catalog.add(candidate);
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.addFailed.report(error, stackTrace);
      addition = null;
    }
    if (_isDisposed) return;
    _isAdding = false;
    _refresh();
    switch (addition) {
      case ToneAddition$Added(:final tone) when policy.choosesAdded:
        _stopPreview();
        _pick(NoticeSound.tone(tone.id));
      case ToneAddition$Added():
        break;
      case ToneAddition$Refused(:final reason):
        _notify(SoundPickerNotice.refused(reason, rules));
      case null:
        _notify(const SoundPickerNotice.addFailed());
    }
  }

  /// Deletes a tone the user added.
  Future<void> remove(NoticeToneId id) async {
    if (_isDisposed) return;
    final isOwn = value.tones.any(
      (tone) => tone.id == id && tone.origin == NoticeToneOrigin.account,
    );
    if (!isOwn || !_removing.add(id)) return;
    var isRemoved = false;
    try {
      await _catalog.remove(id);
      isRemoved = true;
    } on Object catch (error, stackTrace) {
      ToneCatalogOp.removeFailed.report(error, stackTrace);
      isRemoved = false;
    }
    _removing.remove(id);
    if (_isDisposed) return;
    if (!isRemoved) return _notify(const SoundPickerNotice.removeFailed());
    if (_row case NoticeSound$Tone(id: final chosen) when chosen == id) {
      _stopPreview();
      _pick(const NoticeSound.standard());
    }
  }

  /// Saves the choice. The picker is then left by the host.
  void confirm() {
    if (!_isDisposed) _save();
  }

  /// Leaves the picker.
  void dispose() {
    if (_isDisposed) return;
    _stopPreview();
    if (policy.saves == SoundPickerSaves.onLeave) _save();
    _isDisposed = true;
    if (policy.offersTones) _catalog.tones.removeListener(_refresh);
    _noticeListeners.close();
    _$state.dispose();
  }
}
