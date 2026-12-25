import 'dart:developer' as dev;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageThemeData;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// How round the user wants a message bubble's corners (the "Message
/// corners" setting), kept in the host's [KeyValueStore] across launches
/// (ADR 023: the host owns persistence).
///
/// A whole number of logical pixels from [min] to [max]; the package's own
/// radius ([defaultRadius]) until the user moves it. The chat applies it as
/// its message theme's bubble radius.
///
/// Created already loaded, like the other stores: [radius] answers at once,
/// a [set] is reflected by it and notified before its future completes, and
/// the future completes when the choice is saved.
final class MessageCornerSetting {
  MessageCornerSetting._(this._storage, {required double radius})
    : _radius = ValueNotifier<double>(radius);

  /// The key-value namespace of the record, shared with the chat's other
  /// settings.
  static const String namespace = 'chat_settings';

  /// The key of the record.
  static const String key = 'message_corners';

  /// The schema version of the record; a record of another version is
  /// ignored.
  static const int version = 1;

  /// The squarest corners offered.
  static const double min = 0;

  /// The roundest corners offered.
  static const double max = 17;

  /// The radius until the user moves it: the message theme's own.
  static final double defaultRadius =
      ChatMessageThemeData.fallback.bubbleRadius;

  final KeyValueStore _storage;
  final ValueNotifier<double> _radius;

  /// The user's radius. [set] changes it.
  ValueListenable<double> get radius => _radius;

  /// Reads the radius from [storage]. A record that is missing, of another
  /// version, not a number or out of range leaves the default: a storage
  /// that cannot be reached must not change how messages look.
  static Future<MessageCornerSetting> load(KeyValueStore storage) async {
    var radius = defaultRadius;
    try {
      final stored = await storage.read(namespace, key);
      if (stored != null && stored.version == version) {
        // Out of range is the default, not a clamp: it was never a choice
        // this setting wrote.
        final parsed = double.tryParse(stored.value);
        if (parsed != null && parsed >= min && parsed <= max) radius = parsed;
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the message corner setting failed',
        name: 'chat_settings',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return MessageCornerSetting._(storage, radius: radius);
  }

  /// Remembers [radius], rounded to a whole pixel, from [min] to [max].
  /// Choosing what is already chosen changes and writes nothing.
  Future<void> set(double radius) {
    if (radius < min || radius > max) {
      throw RangeError.value(radius, 'radius', 'Not from $min to $max');
    }
    final whole = radius.roundToDouble();
    if (_radius.value == whole) return Future<void>.value();
    _radius.value = whole;
    return _storage.write(
      namespace,
      key,
      StoredValue('${whole.toInt()}', version: version),
    );
  }

  /// Releases the listeners.
  void dispose() => _radius.dispose();
}
