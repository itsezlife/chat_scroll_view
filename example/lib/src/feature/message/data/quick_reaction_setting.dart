import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ReactionChipPolicy, ReactionChipPolicy$Mobile;
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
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
/// One choice for every account.
@immutable
final class QuickReactionSetting {
  /// The settings, as their declarations here load them.
  const QuickReactionSetting({
    required this.action,
    required this.reaction,
    required this.control,
  });

  /// The key-value namespace of the records.
  static const String namespace = 'message_quick_reaction';

  /// What a double press does; until the user chooses, by the platform.
  static SettingDeclaration<DoublePressAction> get actionSetting =>
      SettingDeclaration(
        namespace: namespace,
        key: 'double_press',
        codec: const EnumNameCodec(DoublePressAction.values),
        fallback: DoublePressAction.byPlatform,
      );

  /// The quick reaction.
  static const SettingDeclaration<Reaction?> reactionSetting =
      SettingDeclaration(
        namespace: namespace,
        key: 'reaction',
        codec: ReactionCodec(),
        fallback: null,
      );

  /// Whether a message under the pointer shows the quick reaction's control.
  static const SettingDeclaration<bool> controlSetting = SettingDeclaration(
    namespace: namespace,
    key: 'pointer_control',
    codec: FlagCodec(on: 'true', off: 'false'),
    fallback: true,
  );

  /// What a double press does.
  final StoredSetting<DoublePressAction> action;

  /// The quick reaction as it was chosen; null for the first one a chat
  /// offers. [chosenOf] is the one to act on.
  final StoredSetting<Reaction?> reaction;

  /// Whether a message under the pointer shows the quick reaction's control.
  final StoredSetting<bool> control;

  /// The user's choice where there are [available] reactions; null for none
  /// made, and for an emoji that is no longer among them.
  ///
  /// The record is left as it is: the choice counts again once the server
  /// has the reaction back. With none available there is nothing to check
  /// it by (no answer yet, or a server that names none), and it stands.
  Reaction? chosenOf(AvailableReactions available) =>
      switch (reaction.value.value) {
        Reaction$Emoji() && final chosen
            when !available.isEmpty && !available.contains(chosen) =>
          null,
        final chosen => chosen,
      };
}

/// A reaction ↔ its content key's text.
///
/// Decoding a text that is no key throws a [FormatException].
final class ReactionCodec extends Codec<Reaction, String> {
  /// The codec.
  const ReactionCodec();

  @override
  Converter<Reaction, String> get encoder => const _ReactionEncoder();

  @override
  Converter<String, Reaction> get decoder => const _ReactionDecoder();
}

final class _ReactionEncoder extends Converter<Reaction, String> {
  const _ReactionEncoder();

  @override
  String convert(Reaction input) => input.key.encoded;
}

final class _ReactionDecoder extends Converter<String, Reaction> {
  const _ReactionDecoder();

  @override
  Reaction convert(String input) => Reaction.ofKey(ContentKey.parse(input));
}
