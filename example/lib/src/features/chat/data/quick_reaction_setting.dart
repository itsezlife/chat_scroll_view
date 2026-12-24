import 'dart:developer' as dev;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionChipPolicy, ReactionChipPolicy$Mobile;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What a double press on a message does.
enum DoublePressAction {
  /// Sets the quick reaction, or takes it off.
  react,

  /// Answers the message.
  reply,

  /// Nothing: a press opens the menu at once.
  nothing;

  /// What it does until the user chooses: a phone reacts, a desktop and the
  /// web reply, whatever its window.
  static DoublePressAction get byPlatform =>
      switch (ReactionChipPolicy.forPlatform(
        compactWidth: false,
        touch: false,
        isWeb: false,
      )) {
        ReactionChipPolicy$Mobile() when !kIsWeb => react,
        _ => reply,
      };
}

/// The user's quick reaction on this device: which one it is, what a double
/// press does, and whether a message under the pointer shows its control.
/// Kept in the host's [KeyValueStore] across launches, one choice for every
/// account (ADR 023: the host owns persistence).
///
/// Created already loaded: the values answer at once, a change is reflected
/// before its future completes, and the future completes when it is saved.
final class QuickReactionSetting {
  QuickReactionSetting._(
    this._storage, {
    required DoublePressAction? action,
    required Reaction? reaction,
    required bool control,
  }) : _action = ValueNotifier(action ?? DoublePressAction.byPlatform),
       _reaction = ValueNotifier(reaction),
       _control = ValueNotifier(control);

  /// The key-value namespace of the records.
  static const String namespace = 'message_quick_reaction';

  /// The key of [action]'s record.
  static const String actionKey = 'double_press';

  /// The key of [reaction]'s record.
  static const String reactionKey = 'reaction';

  /// The key of [control]'s record.
  static const String controlKey = 'pointer_control';

  /// The schema version of the records; one of another version is ignored.
  static const int version = 1;

  final KeyValueStore _storage;
  final ValueNotifier<DoublePressAction> _action;
  final ValueNotifier<Reaction?> _reaction;
  final ValueNotifier<bool> _control;

  /// What a double press does.
  ValueListenable<DoublePressAction> get action => _action;

  /// The quick reaction; null for the first one a chat offers.
  ValueListenable<Reaction?> get reaction => _reaction;

  /// Whether a message under the pointer shows the quick reaction's control.
  ValueListenable<bool> get control => _control;

  /// Reads the choices from [storage]. A record that is missing, of another
  /// version or damaged leaves its default.
  static Future<QuickReactionSetting> load(KeyValueStore storage) async {
    Future<String?> read(String key) async {
      try {
        final stored = await storage.read(namespace, key);
        return stored?.version == version ? stored?.value : null;
      } on Object catch (error, stackTrace) {
        dev.log(
          'Reading the quick reaction setting failed',
          name: namespace,
          error: error,
          stackTrace: stackTrace,
        );
        return null;
      }
    }

    final (action, reaction, control) = await (
      read(actionKey),
      read(reactionKey),
      read(controlKey),
    ).wait;
    return QuickReactionSetting._(
      storage,
      action: DoublePressAction.values.asNameMap()[action],
      reaction: switch (ContentKey.tryParse(reaction)) {
        final key? => Reaction.ofKey(key),
        null => null,
      },
      control: control != 'false',
    );
  }

  /// Makes a double press do [action].
  Future<void> setAction(DoublePressAction action) =>
      _set(_action, action, actionKey, action.name);

  /// Makes [reaction] the quick reaction.
  Future<void> setReaction(Reaction reaction) =>
      _set(_reaction, reaction, reactionKey, reaction.key.encoded);

  /// Shows the pointer's control when [shown].
  Future<void> setControl({required bool shown}) =>
      _set(_control, shown, controlKey, '$shown');

  // Choosing what is already chosen writes nothing.
  Future<void> _set<T>(ValueNotifier<T> to, T value, String key, String text) {
    if (to.value == value) return Future.value();
    to.value = value;
    return _storage.write(namespace, key, StoredValue(text, version: version));
  }

  /// Releases the listeners.
  void dispose() {
    _action.dispose();
    _reaction.dispose();
    _control.dispose();
  }
}
