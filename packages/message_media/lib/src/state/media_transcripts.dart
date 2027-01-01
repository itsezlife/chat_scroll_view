import 'dart:async';

import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/playback/watched_values.dart';
import 'package:message_media/src/policy/row/media_row_policy.dart';
import 'package:message_media/src/state/message_media_state.dart';

/// Told that [item] was not transcribed, and why.
typedef MediaTranscriptRefused =
    void Function(TranscribedItem item, TranscriptionFailure reason);

/// Told that [item] needs a model that is fetched only when the user asks for
/// it, for [language] where it is known: the host opens the place where that
/// is done, at that language.
typedef MediaTranscriptModelMissing =
    void Function(TranscribedItem item, TranscribedLanguage? language);

/// The transcribe buttons of one chat: what each shows, and what a tap on
/// it does.
///
/// It stands between the host's [Transcription] (who may, what was heard)
/// and the rows: the row policy says which items have the button and what a
/// tap means (`TranscriptionPolicy`), the chat's [MessageMediaState] keeps
/// what is open. It draws nothing: the rows below a [MediaTranscriptsScope]
/// draw what [of] answers, and a host with rows of its own reads the same.
///
/// | The host's access | Button | Tap |
/// | --- | --- | --- |
/// | hidden | none | — |
/// | locked | with a lock | [onRefused] |
/// | too long | plain | [onRefused] |
/// | allowed | plain | the transcript |
///
/// A transcript that is there opens and closes whatever the access is.
///
/// One transcript is asked for once however often the button is tapped.
/// [dispose] it with the chat: a request that is still running is then
/// dropped where the policy closes it with its text
/// (`TranscriptionPolicy.closeCancels`).
final class MediaTranscripts {
  /// The buttons of [chat] over [transcription], as [rows] says.
  MediaTranscripts({
    required this.chat,
    required Transcription transcription,
    required MessageMediaState state,
    required MediaRowPolicy rows,
    this.onRefused,
    this.onModelMissing,
  }) : _transcription = transcription,
       _state = state,
       _rows = rows;

  /// The chat.
  final CachedChatId chat;

  /// Hears why an item was not transcribed: no access to it, or a request
  /// the host turned down. The host says it on its denial feedback, on the
  /// surface on top.
  final MediaTranscriptRefused? onRefused;

  /// Hears that a transcript the user asked for here needs a model first. The
  /// row says it too, where its look does.
  final MediaTranscriptModelMissing? onModelMissing;

  final Transcription _transcription;
  final MessageMediaState _state;
  final MediaRowPolicy _rows;
  final Map<TranscribedItem, _ItemTranscript> _items = {};
  bool _disposed = false;

  /// The button and the open transcript of [item] of [message], whose
  /// message has [traits]; null while the item has no button.
  ///
  /// The answer is the same for every reader; the traits of the last call
  /// count.
  ValueListenable<MediaTranscript?> of(
    MediaItem item, {
    required int message,
    Set<TranscriptionBar> traits = const {},
  }) => _of(item, message)..traits = traits;

  /// The user tapped the button of [item] of [message].
  void tap(MediaItem item, {required int message}) {
    if (_disposed) return;
    _of(item, message).tap();
  }

  /// Drops what the policy says goes with the chat.
  void dispose() {
    _disposed = true;
    for (final item in _items.values.toList()) {
      item.close();
    }
    _items.clear();
  }

  _ItemTranscript _of(MediaItem item, int message) {
    final id = (chat: chat, message: message, item: item.id);
    return (_items[id] ??= _ItemTranscript(this, id, item))..item = item;
  }
}

/// One item's button. It watches the host's answers while someone watches
/// it, or while a request of its own runs.
final class _ItemTranscript extends ChangeNotifier
    implements ValueListenable<MediaTranscript?> {
  _ItemTranscript(this._owner, this.id, this._item);

  final MediaTranscripts _owner;
  final TranscribedItem id;
  MediaItem _item;
  Set<TranscriptionBar> _traits = const {};
  MediaTranscript? _last;
  bool _watching = false;
  bool _asked = false;
  Timer? _shortest;

  TranscriptionPolicy get _policy => _owner._rows.transcription;
  ValueListenable<TranscriptionAccess> get _access =>
      ValueListenableBridge(_owner._transcription.accessTo(id));
  ValueListenable<TranscriptionState> get _transcript =>
      ValueListenableBridge(_owner._transcription.stateOf(id));
  bool get _isOpen => _owner._state.isTranscriptOpen(id.item);

  set item(MediaItem item) => _item = item;

  // Read as the row is built: what it changes is in the value that build
  // reads, so nothing is notified.
  set traits(Set<TranscriptionBar> traits) {
    _traits = traits;
    if (_watching) _last = _read();
  }

  @override
  MediaTranscript? get value => _watching ? _last : _read();

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _watch();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    _settle();
  }

  void tap() {
    final state = _transcript.value;
    switch (_policy.tapOn(
      _shortest == null ? state : TranscriptionState.pending,
      open: _isOpen,
    )) {
      case TranscriptionTap.ignore:
        break;
      case TranscriptionTap.transcribe:
        if (_access.value.refusal case final reason?) {
          _owner.onRefused?.call(id, reason);
          return;
        }
        _asked = true;
        _watch();
        final least = _owner._rows.transcript.shortestLoad;
        if (least > Duration.zero) _shortest = Timer(least, _onShortest);
        _open(true);
        _owner._transcription.transcribe(id);
        // Refused at once for the reason it had before: no change is told.
        if (_asked && !_transcript.value.isRunning) _onTranscript();
      case TranscriptionTap.open:
        _open(true);
      case TranscriptionTap.close:
        _open(false);
      case TranscriptionTap.cancel:
        _open(false);
        _owner._transcription.cancel(id);
    }
    _changed();
  }

  void close() {
    final runs = _asked;
    _asked = false;
    _shortest?.cancel();
    _shortest = null;
    _unwatch();
    if (runs && _policy.closeCancels) {
      _owner._transcription.cancel(id);
      _open(false);
    }
  }

  // ignore: avoid_positional_boolean_parameters
  void _open(bool open) => _owner._state.setTranscriptOpen(id.item, open: open);

  void _onShortest() {
    _shortest = null;
    _changed();
    _settle();
  }

  void _watch() {
    if (_watching || _owner._disposed) return;
    _watching = true;
    _access.addListener(_changed);
    _transcript.addListener(_onTranscript);
    _owner._state.of(id.item).addListener(_changed);
    _last = _read();
  }

  void _unwatch() {
    if (!_watching) return;
    _watching = false;
    _access.removeListener(_changed);
    _transcript.removeListener(_onTranscript);
    _owner._state.of(id.item).removeListener(_changed);
  }

  // Forgotten once nobody watches it and nothing of its own runs.
  void _settle() {
    if (hasListeners || _asked || _shortest != null) return;
    _unwatch();
    if (identical(_owner._items[id], this)) _owner._items.remove(id);
  }

  void _onTranscript() {
    final state = _transcript.value;
    if (_asked && !state.isRunning) {
      _asked = false;
      if (state case TranscriptionState$Failed(
        :final reason,
        :final language,
      )) {
        _shortest?.cancel();
        _shortest = null;
        switch (reason) {
          case TranscriptionFailure.locked ||
              TranscriptionFailure.hidden ||
              TranscriptionFailure.tooLong:
            _owner.onRefused?.call(id, reason);
          case TranscriptionFailure.modelMissing:
            _owner.onModelMissing?.call(id, language);
          case _:
        }
      }
    }
    _changed();
    _settle();
  }

  void _changed() {
    if (!_watching) return;
    final next = _read();
    if (next == _last) return;
    _last = next;
    notifyListeners();
  }

  MediaTranscript? _read() {
    final state = _transcript.value;
    final button = _policy.buttonOf(
      _item,
      access: _access.value,
      traits: _traits,
    );
    if (button == TranscriptionButton.hidden) return null;
    // What came sooner than the button may stop is not shown yet.
    final held = _shortest != null;
    return MediaTranscript(
      isLocked:
          button == TranscriptionButton.locked &&
          state is! TranscriptionState$Done &&
          !state.isRunning,
      isLoading: held || state.isRunning,
      text: _isOpen ? _textOf(state, held: held) : null,
    );
  }

  MediaTranscriptText? _textOf(
    TranscriptionState state, {
    required bool held,
  }) => switch (state) {
    TranscriptionState$Downloading(
      :final received,
      :final total,
      :final language,
    )
        when !held && _owner._rows.transcript.showsDownload =>
      MediaTranscriptText.downloading(
        received: received,
        total: total,
        language: language,
      ),
    TranscriptionState$Partial(:final text, :final words)
        when text.isNotEmpty =>
      MediaTranscriptText.heard(text, words: words),
    TranscriptionState$Done(:final text, :final words)
        when !held && text.isNotEmpty =>
      MediaTranscriptText.heard(text, words: words),
    TranscriptionState$Done() when !held => switch (_policy.empty) {
      TranscriptionEmpty.notice => const MediaTranscriptText.nothing(),
      TranscriptionEmpty.closed => null,
      TranscriptionEmpty.failure => _failed(TranscriptionFailure.other),
    },
    TranscriptionState$Failed(:final reason, :final language) => _failed(
      reason,
      language,
    ),
    _ => null,
  };

  MediaTranscriptText? _failed(
    TranscriptionFailure reason, [
    TranscribedLanguage? language,
  ]) => _owner._rows.transcript.showsFailure
      ? MediaTranscriptText.failed(reason, language: language)
      : null;
}

/// Gives the rows below it the chat's [transcripts].
class MediaTranscriptsScope extends InheritedWidget {
  /// Provides [transcripts] to [child] and below.
  const MediaTranscriptsScope({
    required this.transcripts,
    required super.child,
    super.key,
  });

  /// The chat's transcripts.
  final MediaTranscripts transcripts;

  /// The transcripts of the nearest scope, or null.
  static MediaTranscripts? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MediaTranscriptsScope>()
      ?.transcripts;

  @override
  bool updateShouldNotify(MediaTranscriptsScope oldWidget) =>
      transcripts != oldWidget.transcripts;
}

/// Builds a message with the transcripts of its [items], for its layout
/// input (`MediaLayoutInput.transcripts`), and again when one of them
/// changes. Without a [MediaTranscriptsScope] there are none.
class MediaTranscriptsBuilder extends StatefulWidget {
  /// The transcripts of [items] of [message].
  const MediaTranscriptsBuilder({
    required this.items,
    required this.message,
    required this.builder,
    this.traits = const {},
    super.key,
  });

  /// The message's items.
  final List<MediaItem> items;

  /// The message.
  final int message;

  /// What of the message may keep the button off it.
  final Set<TranscriptionBar> traits;

  /// Builds the message.
  final Widget Function(
    BuildContext context,
    Map<MediaItemId, MediaTranscript> transcripts,
  )
  builder;

  @override
  State<MediaTranscriptsBuilder> createState() =>
      _MediaTranscriptsBuilderState();
}

class _MediaTranscriptsBuilderState extends State<MediaTranscriptsBuilder> {
  late final _watched = WatchedValues<MediaItemId, MediaTranscript?>(_changed);

  void _changed() => setState(() {});

  void _sync(MediaTranscripts? transcripts) => _watched.watch({
    if (transcripts != null)
      for (final item in widget.items)
        item.id: transcripts.of(
          item,
          message: widget.message,
          traits: widget.traits,
        ),
  });

  @override
  void dispose() {
    _watched.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _sync(MediaTranscriptsScope.maybeOf(context));
    return widget.builder(context, {
      for (final MapEntry(:key, :value) in _watched.entries) key: ?value,
    });
  }
}
