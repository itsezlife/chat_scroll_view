import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart'
    show CapabilityFeedback, ChatCapabilitiesSource;
import 'package:chat_outbox/chat_outbox.dart'
    show OutgoingSendItem, OutgoingTake, OutgoingTakeFile;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/take_player.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/record_refusals.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;
import 'package:uuid/uuid.dart';

/// The recording of one open chat: the control behind its button, and a take
/// on its way into the outbox.
///
/// It lives with the chat's session. What it cannot know, the question to the
/// user and where a sent recording flies from, its screen gives it ([ask],
/// [startFlight]).
final class ChatRecording implements RecordingChat {
  /// The recording of [chatId] through [app], sent by [sender] into [outbox].
  ///
  /// [offersViewOnce]: whether what is recorded here may be opened only once.
  /// [recordsRound] is told while a round video is recorded. [notice] says
  /// why nothing records, in the words of [l10n]; [onActivity] hears what the
  /// user does, for the chat's peers.
  ChatRecording({
    required this.chatId,
    required AppRecording app,
    required OutboxChat outbox,
    required OutgoingMedia media,
    required String Function() sender,
    required bool offersViewOnce,
    required ChatCapabilitiesSource capabilities,
    required CapabilityFeedback feedback,
    required ValueNotifier<bool> recordsRound,
    required ValueChanged<String> notice,
    required AppLocalizations Function() l10n,
    ValueChanged<SendActionKind?>? onActivity,
  }) : _app = app,
       _outbox = outbox,
       _media = media,
       _sender = sender,
       _offersViewOnce = offersViewOnce,
       _recordsRound = recordsRound,
       _notice = notice,
       _l10n = l10n {
    _close = app.open(chatId, this);
    control = ChatRecordController(
      session: app.session,
      desk: app.desk,
      ownerKey: chatId,
      policy: ChatRecordPolicy.of(app.platform),
      kinds: app.kinds,
      confirm: (question) async => await ask?.call(question) ?? false,
      capabilities: capabilities,
      feedback: feedback,
      onActivity: onActivity,
      onRefused: _onRefused,
      hintsShown: app.hints.timesOf,
      onHintShown: app.hints.keep,
    )..addListener(_onControl);
  }

  static const Uuid _uuid = Uuid();

  // What the recorder writes: a square of the round video's own size.
  static const int _roundSide = 384;

  /// The chat.
  final ChatId chatId;

  final AppRecording _app;
  final OutboxChat _outbox;
  final OutgoingMedia _media;
  final String Function() _sender;
  final bool _offersViewOnce;
  final ValueNotifier<bool> _recordsRound;
  final ValueChanged<String> _notice;
  final AppLocalizations Function() _l10n;
  late final VoidCallback _close;
  bool _$disposed = false;

  /// Whose look and rules the control has.
  SoundPlatform get platform => _app.platform;

  /// The control behind the button.
  late final ChatRecordController control;

  /// Asks the user; without a screen the answer is no.
  Future<bool> Function(ChatRecordQuestion question)? ask;

  /// Lets a sent recording go from its control; null where nothing flies.
  Rect? Function(RecordKind kind)? startFlight;

  /// Whether the chat lets go of its recording: asked before it is left,
  /// before what plays is closed and before a jump leads away.
  Future<bool> letGo() async => _$disposed || await control.letGo();

  /// Whether there is a recording or a take to lose.
  bool get holds => control.value.panel != ChatRecordPanel.none;

  void _onControl() => _recordsRound.value =
      control.value.isRecording && control.value.kind == RecordKind.round;

  void _onRefused(RecordRefusal refusal) {
    if (refusal.text(_l10n(), control.value.kind) case final text?) {
      _notice(text);
    }
  }

  @override
  bool offersOnce(RecordKind kind) => _offersViewOnce;

  @override
  Future<bool> send(RecordedTake take) async {
    final size = await _app.sizeOf(take.path);
    if (size == 0 || _$disposed || _outbox.bindingOrNull == null) return false;
    final key = _media.mint();
    final isRound = take.kind == RecordKind.round;
    final lifetime = take.viewOnce ? MediaLifetime.once : MediaLifetime.none;
    final file = OutgoingTakeFile.finished(take.path, byteSize: size);
    final outgoing = isRound
        ? OutgoingTake.round(
            file: file,
            duration: take.duration,
            size: const ContentSize(_roundSide, _roundSide),
            lifetime: lifetime,
            mimeType: 'video/mp4',
          )
        : OutgoingTake.voice(
            file: file,
            duration: take.duration,
            waveform: Waveform.fromPeaks(take.waveform),
            lifetime: lifetime,
            mimeType: 'audio/ogg',
          );
    final facts = OutgoingMediaItem(
      mediaKey: key,
      kind: outgoing.kind,
      width: isRound ? _roundSide : null,
      height: isRound ? _roundSide : null,
      byteSize: size,
      duration: take.duration,
      mimeType: outgoing.mimeType,
      form: isRound ? MediaForm.video : null,
      audio: isRound
          ? null
          : AudioDetails.voice(Waveform.fromPeaks(take.waveform)),
      lifetime: lifetime,
      // A page's object is no file: it is found by [SentRecordings].
      source: $recordingsLast ? OutgoingSource.file(take.path) : null,
    );
    final localKey = OutgoingMediaItem.localKeyOf(key);
    final id = MediaItemId('take:${_uuid.v4()}');
    if (facts.source case final source?) {
      _media.know(key, source, descriptor: facts.mediaDescriptor);
    }
    // Before the row is there: it is drawn as what it is from its first frame.
    _app.sent.keep(
      outgoing.itemOf(id, localKey),
      page: $recordingsLast ? null : TakePlayer.uriOf(take.path),
    );
    final message = _outbox.binding.sendTake(
      outgoing,
      itemId: id,
      origin: startFlight?.call(take.kind),
      payload: (item, sentAt) => OutgoingPayload(
        sender: _sender(),
        body: '',
        items: [facts],
        sentAt: sentAt,
      ),
      itemOf: (outgoing) => OutgoingSendItem(
        localKey: localKey,
        mediaKey: key,
        source: $recordingsLast
            ? PublishSource.prepared(
                PreparedMedia(
                  kind: isRound ? PreparedKind.video : PreparedKind.file,
                  path: take.path,
                  isOriginal: true,
                  byteSize: size,
                  mimeType: outgoing.mimeType,
                  duration: take.duration,
                  hasAudio: true,
                ),
              )
            : const PublishSource.remote(),
      ),
    );
    return message != null;
  }

  /// The chat is gone; its recording is kept as the platform keeps one.
  /// Idempotent.
  void dispose() {
    if (_$disposed) return;
    // The recorder may still hand a take over as the chat is left.
    control
      ..removeListener(_onControl)
      ..dispose();
    _recordsRound.value = false;
    _$disposed = true;
    _close();
    ask = null;
    startFlight = null;
  }
}
