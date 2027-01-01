import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart'
    show CapabilityFeedback, ChatCapabilitiesSource;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/outgoing_recording.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/take_player.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/record_refusals.dart';
import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/closed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:mpx_core/mpx_core.dart';
import 'package:uuid/uuid.dart';

/// The recording of one open chat: the control behind its button, and a take
/// on its way into the outbox.
///
/// It lives with the chat's session. What it cannot know, the question to the
/// user and where a sent recording flies from, its screen gives it ([ask],
/// [startFlight]).
final class ChatRecording implements RecordingChat {
  /// The recording of [chatId] through [app], sent into [outbox].
  ///
  /// [offersViewOnce]: whether what is recorded here may be opened only once.
  /// [recordsRound] is told while a round video is recorded. [notice] says
  /// why nothing records, in the words of [l10n]; [onActivity] hears what the
  /// user does, for the chat's peers. [closedRights] are those the chat leaves
  /// behind for words that come after it closed. Spoken words go to [onKeepText] for the
  /// field and to [onSendText] as a message. [onSpeechSettings] opens the
  /// settings of speech over the recording.
  ChatRecording({
    required this.chatId,
    required AppRecording app,
    required OutboxChat outbox,
    required OutgoingMedia media,
    required bool offersViewOnce,
    required this.capabilities,
    required ValueGetter<ClosedChatRights> closedRights,
    required CapabilityFeedback feedback,
    required ValueNotifier<bool> recordsRound,
    required ValueChanged<String> notice,
    required AppLocalizations Function() l10n,
    required ValueChanged<String> onKeepText,
    required Future<bool> Function(String text) onSendText,
    required VoidCallback onSpeechSettings,
    ValueChanged<SendActionKind?>? onActivity,
  }) : _app = app,
       _outbox = outbox,
       _media = media,
       _offersViewOnce = offersViewOnce,
       _recordsRound = recordsRound,
       _notice = notice,
       _closedRights = closedRights,
       _onKeepText = onKeepText,
       _onSendText = onSendText,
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
      onSpeechSettings: onSpeechSettings,
      hintsShown: app.hints.ofRecording,
      onHintShown: app.hints.keepRecording,
    )..addListener(_onControl);
  }

  static const Uuid _uuid = Uuid();

  /// The chat.
  final ChatId chatId;

  @override
  final ChatCapabilitiesSource capabilities;

  final AppRecording _app;
  final OutboxChat _outbox;
  final OutgoingMedia _media;
  final bool _offersViewOnce;
  final ValueNotifier<bool> _recordsRound;
  final ValueChanged<String> _notice;
  final AppLocalizations Function() _l10n;
  final ValueGetter<ClosedChatRights> _closedRights;
  final ValueChanged<String> _onKeepText;
  final Future<bool> Function(String text) _onSendText;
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
    if (size == 0 || _$disposed) return false;
    final key = _media.mint();
    final recording = OutgoingRecording.of(
      take,
      key: key,
      byteSize: size,
      filesLast: $recordingsLast,
    );
    var facts = recording.facts;
    if (facts.source case final source?) {
      final descriptor = facts.mediaDescriptor;
      _media.know(key, source, thumbnail: take.cover, descriptor: descriptor);
      // The row has its picture from its first frame on.
      if (take.cover != null && descriptor != null) {
        await _media.readPreview(descriptor);
        if (_$disposed) return false;
        if (_media.keptPreviewOf(key) case final kept?) {
          facts = facts.withPreview(kept);
        }
      }
    } else {
      _app.pages.keep(recording.item.localKey, TakePlayer.uriOf(take.path));
    }
    final message = _outbox.sendTake(
      recording.take,
      facts: facts,
      itemId: MediaItemId('take:${_uuid.v4()}'),
      origin: startFlight?.call(take.kind),
      itemOf: (outgoing) => recording.item,
    );
    return message != null;
  }

  @override
  ClosedChatRights closedRights() => _closedRights();

  @override
  void keepText(String text) => _onKeepText(text);

  @override
  Future<bool> sendText(String text) => _onSendText(text);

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
