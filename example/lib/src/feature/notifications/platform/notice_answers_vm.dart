import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show DartPluginRegistrant, IsolateNameServer;

import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:l/l.dart';
import 'package:path_provider/path_provider.dart';

/// The user's answers on the platform's notifications, from the plugin to
/// the notifications model, wherever the system hands them over.
///
/// | Answered | Way in |
/// | --- | --- |
/// | on the app's isolate (a tap, a swipe, an action with the app shown) | [received], at once |
/// | on the plugin's background isolate, the app running | [$noticeResponseInBackground] sends it to this isolate's port ([open]) |
/// | on the background isolate, the app not running | the same function keeps it in a file, which the next run reads ([readKept]) |
/// | the tap that launched the app | [received], with the plugin's launch details |
///
/// An answer nobody listens for yet waits for the first listener.
final class NoticeAnswers {
  ReceivePort? _$port;
  final List<void Function(NoticeResponse response)> _$listeners = [];
  final List<NoticeResponse> _$early = [];

  /// The action a reply is.
  static const String replyAction = 'reply';

  /// The action a mark-as-read is.
  static const String readAction = 'read';

  /// The name the app's isolate takes answers under.
  static const String portName = 'notice_responses';

  /// The file an answer waits in when the app was not running.
  static const String pendingFile = 'notice_responses.jsonl';

  static const _NoticeAnswerCodec _codec = _NoticeAnswerCodec();

  /// Takes the answers other isolates hand over from now on.
  void open() {
    final port = _$port = ReceivePort();
    // A name a killed isolate left behind would refuse the new port.
    IsolateNameServer.removePortNameMapping(portName);
    IsolateNameServer.registerPortWithName(port.sendPort, portName);
    port.listen((message) {
      if (message case final String line) _receive(line);
    });
  }

  /// Reads the answers kept while the app was not running, once.
  Future<void> readKept() async {
    final file = await _pendingFile();
    if (file == null || !file.existsSync()) return;
    final lines = await file.readAsLines();
    await file.delete();
    lines.forEach(_receive);
  }

  /// [response] came on this isolate.
  void received(NotificationResponse response) {
    if (responseOf(response) case final answer?) _deliver(answer);
  }

  /// Hands every answer to [onResponse], those that waited first; the
  /// returned function stops it.
  void Function() listen(void Function(NoticeResponse response) onResponse) {
    _$listeners.add(onResponse);
    final early = List.of(_$early);
    _$early.clear();
    early.forEach(onResponse);
    return () => _$listeners.remove(onResponse);
  }

  /// Stops taking answers.
  void dispose() {
    IsolateNameServer.removePortNameMapping(portName);
    _$port?.close();
    _$listeners.clear();
  }

  // An answer handed over by the background isolate, or read from the
  // file it kept.
  void _receive(String line) {
    try {
      received(_codec.decode(line));
    } on Object catch (error, stackTrace) {
      l.w('A notification answer did not read: $error', stackTrace);
    }
  }

  void _deliver(NoticeResponse response) {
    if (_$listeners.isEmpty) {
      _$early.add(response);
      return;
    }
    for (final listener in List.of(_$listeners)) {
      listener(response);
    }
  }

  /// [response] as the model reads it; null for one that is not a chat's
  /// (the summary).
  static NoticeResponse? responseOf(NotificationResponse response) {
    final payload = NoticePayload.decode(response.payload);
    if (payload == null) return null;
    // Windows names the action in its arguments, the others beside them.
    final action = payload.action ?? response.actionId;
    final input = response.input ?? response.data[replyAction];
    return switch ((response.notificationResponseType, action)) {
      (NotificationResponseType.notificationDismissed, _) =>
        NoticeResponse.swiped(payload.chat, upTo: payload.messageId),
      (_, replyAction) => switch (input) {
        final String text when text.trim().isNotEmpty => NoticeResponse.replied(
          payload.chat,
          text: text.trim(),
          toMessage: payload.messageId,
        ),
        _ => null,
      },
      (_, readAction) => NoticeResponse.markedRead(
        payload.chat,
        maxId: payload.messageId,
      ),
      _ => NoticeResponse.opened(payload.chat, messageId: payload.messageId),
    };
  }

  static Future<File?> _pendingFile() async {
    try {
      final directory = await getApplicationSupportDirectory();
      return File('${directory.path}/$pendingFile');
    } on Object catch (error) {
      l.w('No folder for the notification answers: $error');
      return null;
    }
  }
}

/// An action answered without the app's UI, on an isolate of its own: the
/// answer goes to the app's isolate when it runs, else into a file the
/// next run reads.
///
/// What holds it to this shape:
///
/// - The system starts the isolate through a callback handle the plugin
///   stored, so it is a top-level function marked as an entry point:
///   neither a closure nor a member the compiler may drop.
/// - The isolate shares nothing with the app's: no container, no strings, no
///   open database. What it knows is in the notification's own payload.
/// - Only a plain value crosses, so the answer goes as one JSON line, the
///   same through the port and in the file.
/// - It does not send or read by itself: the outbox and the account's cache
///   have one writer, the app's isolate.
/// - Its plugins are registered here, and only for the file's folder.
@pragma('vm:entry-point')
Future<void> $noticeResponseInBackground(NotificationResponse response) async {
  final line = NoticeAnswers._codec.encode(response);
  if (IsolateNameServer.lookupPortByName(NoticeAnswers.portName)
      case final port?) {
    port.send(line);
    return;
  }
  DartPluginRegistrant.ensureInitialized();
  final file = await NoticeAnswers._pendingFile();
  await file?.writeAsString('$line\n', mode: FileMode.append, flush: true);
}

/// What a notification carries to its answers: its chat and newest message,
/// and on Windows the action (its arguments are all an action carries).
@immutable
final class NoticePayload {
  /// The payload of [chat]'s notification up to [messageId].
  const NoticePayload(this.chat, this.messageId, {this.action});

  /// [source] read; null for a payload of another kind (the summary's).
  static NoticePayload? decode(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final json = jsonDecode(source);
      return switch (json) {
        {'c': final String chat, 'm': final int id} => NoticePayload(
          ChatId(chat),
          id,
          action: switch (json) {
            {'a': final String action} => action,
            _ => null,
          },
        ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  /// The chat.
  final CachedChatId chat;

  /// The newest message the notification showed.
  final int messageId;

  /// The action, where the platform carries it here.
  final String? action;

  /// `{"c": chat, "m": id}`, with `"a"` when there is an action.
  String encode() =>
      jsonEncode({'c': chat.value, 'm': messageId, 'a': ?action});
}

/// A [NotificationResponse] across isolates and runs ↔ one JSON line.
///
/// ```json
/// {"type": "selectedNotificationAction", "action": "read", "input": null, "payload": "{…}"}
/// ```
///
/// A line that is not such an object, or names a type the plugin does not
/// have, throws a [FormatException].
final class _NoticeAnswerCodec extends Codec<NotificationResponse, String> {
  const _NoticeAnswerCodec();

  @override
  Converter<NotificationResponse, String> get encoder =>
      const _NoticeAnswerEncoder().fuse(json.encoder);

  @override
  Converter<String, NotificationResponse> get decoder =>
      json.decoder.fuse(const _NoticeAnswerDecoder());
}

final class _NoticeAnswerEncoder
    extends Converter<NotificationResponse, Object?> {
  const _NoticeAnswerEncoder();

  @override
  Map<String, Object?> convert(NotificationResponse input) => {
    'type': input.notificationResponseType.name,
    'action': input.actionId,
    'input': input.input,
    'payload': input.payload,
  };
}

final class _NoticeAnswerDecoder
    extends Converter<Object?, NotificationResponse> {
  const _NoticeAnswerDecoder();

  @override
  NotificationResponse convert(Object? input) {
    // The answer holds what the user typed: never quoted in the error.
    final fields = switch (input) {
      final Map<String, Object?> fields => fields,
      _ => throw const FormatException('Expected a JSON object'),
    };
    return NotificationResponse(
      notificationResponseType: switch (fields['type']) {
        final String name =>
          NotificationResponseType.values.asNameMap()[name] ??
              (throw FormatException('Unknown answer type "$name"')),
        _ => NotificationResponseType.selectedNotificationAction,
      },
      actionId: _text(fields['action']),
      input: _text(fields['input']),
      payload: _text(fields['payload']),
    );
  }

  static String? _text(Object? value) => value is String ? value : null;
}
