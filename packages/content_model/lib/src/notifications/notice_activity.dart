import 'package:meta/meta.dart';

/// What the app's own audio is busy with, as far as a notice's sound cares.
///
/// The host reads it from whatever owns the app's sound and gives it to
/// `MessageNotifications` as this plain value; the model knows no player and
/// no recorder.
@immutable
final class NoticeActivity {
  /// The microphone records when [isRecording], a call goes on when
  /// [isInCall].
  const NoticeActivity({this.isRecording = false, this.isInCall = false});

  /// Nothing that a notice's sound would be in the way of.
  static const NoticeActivity idle = NoticeActivity();

  /// Whether the app records: a voice message, a round video, a dictation.
  final bool isRecording;

  /// Whether the user is in a call of the app's.
  final bool isInCall;

  @override
  bool operator ==(Object other) =>
      other is NoticeActivity &&
      other.isRecording == isRecording &&
      other.isInCall == isInCall;

  @override
  int get hashCode => Object.hash(isRecording, isInCall);

  @override
  String toString() =>
      'NoticeActivity(isRecording: $isRecording, isInCall: $isInCall)';
}
