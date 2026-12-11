import 'dart:developer' as dev;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// The user's one swipe action for the chat list ("Swipe left in chat
/// list"), kept on the device in the host's [KeyValueStore] across launches
/// (one choice for every account on the device; ADR 023: the host owns
/// persistence).
///
/// Null until the user picks one: the list then takes its platform's
/// default (`ChatListSwipePolicy.defaultAction`), which follows whether the
/// account has folders. Created already loaded: [action] answers at once, a
/// [set] is reflected by it before its future completes, and the future
/// completes when the choice is saved.
final class SwipeActionSetting {
  SwipeActionSetting._(this._storage, {required ChatSwipeAction? action})
    : _action = ValueNotifier<ChatSwipeAction?>(action);

  /// The key-value namespace of the record, shared with the chat list's
  /// other settings.
  static const String namespace = 'chat_list_settings';

  /// The key of the record.
  static const String key = 'swipe_action';

  /// The schema version of the record; a record of another version is
  /// ignored.
  static const int version = 1;

  final KeyValueStore _storage;
  final ValueNotifier<ChatSwipeAction?> _action;

  /// The user's action; null for the platform's default. [set] changes it.
  ValueListenable<ChatSwipeAction?> get action => _action;

  /// Reads the choice from [storage]. A record that is missing, of another
  /// version or naming no action leaves the default: a storage that cannot
  /// be reached must not change how rows swipe.
  static Future<SwipeActionSetting> load(KeyValueStore storage) async {
    ChatSwipeAction? action;
    try {
      final stored = await storage.read(namespace, key);
      if (stored != null && stored.version == version) {
        action = ChatSwipeAction.values.asNameMap()[stored.value];
      }
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the swipe action setting failed',
        name: 'chat_list_settings',
        error: error,
        stackTrace: stackTrace,
      );
    }
    return SwipeActionSetting._(storage, action: action);
  }

  /// Remembers [action] as the user's choice. Choosing what is already
  /// chosen changes and writes nothing.
  Future<void> set(ChatSwipeAction action) {
    if (_action.value == action) return Future<void>.value();
    _action.value = action;
    return _storage.write(
      namespace,
      key,
      StoredValue(action.name, version: version),
    );
  }

  /// Releases the listeners.
  void dispose() => _action.dispose();
}
