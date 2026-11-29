import 'dart:convert';

import 'package:content_model/content_model.dart';
import 'package:l/l.dart';
import 'package:meta/meta.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// When the app asks for the notification permission the transfer
/// envelope's notification needs (Android 13 and later), and what follows a
/// refusal.
///
/// [run] is called when the first screen shows, once per process:
///
/// 1. Nothing when the notification already shows
///    (`TransferNotificationAccess.shows`), or while an earlier refusal's
///    wait runs.
/// 2. The system's prompt while it can still ask.
/// 3. Refused (or refused for good earlier), the host's explanation
///    (`explain`): confirmed, it asks the system once more, or opens the
///    notification settings when the prompt no longer asks.
/// 4. A refusal that stands waits a day before the next launch asks, then
///    3, 7 and 30 days, and 30 from then on ([waits]).
///
/// Sending never depends on it: without the permission the envelope still
/// holds the process, its notification hidden.
final class NotificationPrompt {
  /// A prompt for [envelope]'s notification, its waits kept in [store],
  /// reading the time from [now].
  NotificationPrompt({
    required TransferEnvelope envelope,
    required KeyValueStore store,
    DateTime Function() now = DateTime.now,
  }) : _envelope = envelope,
       _store = store,
       _now = now;

  /// The store namespace of the prompt's schedule.
  static const String namespace = 'notification_prompt';

  /// How long each refusal in a row waits before the next ask; the last
  /// repeats.
  static const List<Duration> waits = [
    Duration(days: 1),
    Duration(days: 3),
    Duration(days: 7),
    Duration(days: 30),
  ];

  static const String _scheduleKey = 'schedule';
  static const int _version = 1;
  static const NotificationPromptScheduleCodec _codec =
      NotificationPromptScheduleCodec();

  final TransferEnvelope _envelope;
  final KeyValueStore _store;
  final DateTime Function() _now;

  // One run per prompt: a screen built again asks nothing more.
  Future<TransferNotificationAccess>? _$run;

  /// Runs the prompt once (see [NotificationPrompt]); a later call answers
  /// the first one's access. [explain] shows the host's explanation for the
  /// access a refusal left and answers whether the user confirmed it.
  Future<TransferNotificationAccess> run({
    required Future<bool> Function(TransferNotificationAccess access) explain,
  }) => _$run ??= _run(explain);

  Future<TransferNotificationAccess> _run(
    Future<bool> Function(TransferNotificationAccess access) explain,
  ) async {
    var access = await _envelope.notificationAccess();
    if (access.shows) return access;
    final schedule = await _schedule();
    if (schedule.askAfter case final after? when _now().isBefore(after)) {
      l.i('[notifications] ${access.name}, asked again after $after');
      return access;
    }
    if (access == TransferNotificationAccess.askable) {
      access = await _envelope.requestNotificationAccess();
      if (access.shows) return _granted(access);
    }
    final confirmed = await explain(access);
    switch ((confirmed, access)) {
      case (true, TransferNotificationAccess.blocked):
        l.i('[notifications] blocked: the settings opened');
        await _envelope.openNotificationSettings();
        return access;
      case (true, _):
        access = await _envelope.requestNotificationAccess();
        if (access.shows) return _granted(access);
      case (false, _):
        break;
    }
    await _askLater(schedule);
    return access;
  }

  Future<TransferNotificationAccess> _granted(
    TransferNotificationAccess access,
  ) async {
    await _store.remove(namespace, _scheduleKey);
    return access;
  }

  Future<void> _askLater(NotificationPromptSchedule schedule) async {
    final wait = waits[schedule.step.clamp(0, waits.length - 1)];
    final next = NotificationPromptSchedule(
      askAfter: _now().add(wait),
      step: schedule.step + 1,
    );
    l.i('[notifications] refused: asked again in ${wait.inDays} days');
    await _store.write(
      namespace,
      _scheduleKey,
      StoredValue(_codec.encode(next), version: _version),
    );
  }

  // The stored schedule; a first run's when there is none, or one of
  // another version or that does not read.
  Future<NotificationPromptSchedule> _schedule() async {
    final stored = await _store.read(namespace, _scheduleKey);
    if (stored == null || stored.version != _version) {
      return NotificationPromptSchedule.first;
    }
    try {
      return _codec.decode(stored.value);
    } on FormatException catch (error) {
      l.w('[notifications] the schedule does not read: $error');
      return NotificationPromptSchedule.first;
    }
  }
}

/// When [NotificationPrompt] asks next: not before [askAfter] (null: at
/// once), with [step] refusals in a row behind it.
@immutable
final class NotificationPromptSchedule {
  /// A schedule asking after [askAfter], [step] refusals in.
  const NotificationPromptSchedule({
    required this.askAfter,
    required this.step,
  });

  /// A first run's: ask at once.
  static const NotificationPromptSchedule first = NotificationPromptSchedule(
    askAfter: null,
    step: 0,
  );

  /// The earliest time the next ask comes; null for at once.
  final DateTime? askAfter;

  /// The refusals in a row so far.
  final int step;

  @override
  bool operator ==(Object other) =>
      other is NotificationPromptSchedule &&
      other.askAfter == askAfter &&
      other.step == step;

  @override
  int get hashCode => Object.hash(askAfter, step);

  @override
  String toString() => 'NotificationPromptSchedule($askAfter, $step)';
}

/// [NotificationPromptSchedule] ↔ the JSON object the store keeps.
///
/// ```json
/// {"askAfter": 1796083200000, "step": 2}
/// ```
///
/// `askAfter` is the time in milliseconds since the epoch (UTC), absent for
/// at once; `step` a count of at least 0. A value that is not such an object,
/// or a field of another type, throws a [FormatException] naming the field.
final class NotificationPromptScheduleCodec
    extends Codec<NotificationPromptSchedule, String> {
  /// Creates the codec.
  const NotificationPromptScheduleCodec();

  @override
  Converter<NotificationPromptSchedule, String> get encoder =>
      const _ScheduleEncoder();

  @override
  Converter<String, NotificationPromptSchedule> get decoder =>
      const _ScheduleDecoder();
}

abstract final class _Key {
  static const String askAfter = 'askAfter';
  static const String step = 'step';
}

final class _ScheduleEncoder
    extends Converter<NotificationPromptSchedule, String> {
  const _ScheduleEncoder();

  @override
  String convert(NotificationPromptSchedule input) => jsonEncode({
    if (input.askAfter case final after?)
      _Key.askAfter: after.toUtc().millisecondsSinceEpoch,
    _Key.step: input.step,
  });
}

final class _ScheduleDecoder
    extends Converter<String, NotificationPromptSchedule> {
  const _ScheduleDecoder();

  @override
  NotificationPromptSchedule convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException catch (error) {
      throw FormatException('Not JSON: ${error.message}', input);
    }
    if (json is! Map<String, Object?>) {
      throw FormatException('Expected a JSON object', input);
    }
    final askAfter = switch (json[_Key.askAfter]) {
      null => null,
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      _ => throw FormatException('"${_Key.askAfter}" is not an int', input),
    };
    final step = switch (json[_Key.step]) {
      final int step when step >= 0 => step,
      _ => throw FormatException(
        '"${_Key.step}" is not a count of at least 0',
        input,
      ),
    };
    return NotificationPromptSchedule(askAfter: askAfter, step: step);
  }
}
