import 'package:chat_capabilities/chat_capabilities.dart' show Capability;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatStickerActivated;
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_reactions_binding.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_ui/chat_ui.dart'
    show EmojiInteractionBatch, EmojiInteractionBatcher, EmojiInteractionSink;
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/foundation.dart';
import 'package:listen/listen.dart' as listen;
import 'package:mpx_core/mpx_core.dart' show MediaStageStyle;

/// What the open chat's message bodies are drawn with: the embeds over the
/// app's asset cache, the large emoji and the stickers already played.
final class ChatSession$Bodies {
  /// The bodies of a chat of [kind], whose [facts] name documents and whose
  /// [stickers] right gates the large emoji: its media are [media]'s, its
  /// reactions [reactions]', its embeds rest
  /// while [held] is true (a popup panel over the chat), and start in [stages]
  /// and [documentStyle].
  ChatSession$Bodies(
    TeardownStack teardowns, {
    required ValueListenable<ChatFactsState> facts,
    required ChatDeliveryKind kind,
    required ChatDependencies dependencies,
    required ChatSession$Feedback feedback,
    required listen.ValueListenable<Capability> stickers,
    required MessageMediaBinding media,
    required ValueListenable<bool> held,
    required MediaStageStyle stages,
    required DocumentRowStyle documentStyle,
    MessageReactionsBinding reactions = const MessageReactionsBinding(),
  }) : _settings = dependencies.stores.messages,
       _stickers = stickers {
    // A `ValueNotifier` tells only when the policy (a value) really changed.
    final emojiPolicy = teardowns.own(
      ValueNotifier(_emojiPolicy()),
      (policy) => policy.dispose(),
    );
    void refresh() => emojiPolicy.value = _emojiPolicy();
    stickers.addListener(refresh);
    teardowns.add(() => stickers.removeListener(refresh));
    for (final setting in <Listenable>[
      _settings.largeEmoji.value,
      _settings.largeEmojiDesktopLimit.value,
    ]) {
      setting.addListener(refresh);
      teardowns.add(() => setting.removeListener(refresh));
    }
    _$stages = teardowns.own(
      ValueNotifier(stages),
      (stages) => stages.dispose(),
    );
    _$documentStyle = teardowns.own(
      ValueNotifier(documentStyle),
      (style) => style.dispose(),
    );
    final known = dependencies.composer.panel.known;
    _$interactions = teardowns.own(
      EmojiInteractionBatcher(
        _EmojiInteractionSink$NotBuilt(feedback, animatedOf: known.animatedOf),
      ),
      (interactions) => interactions.dispose(),
    );
    // The documents may come after the bodies that name them.
    final documents = teardowns.own(
      facts.map(
        (state) => state.facts.documents,
        equals: mapEquals<String, ChatDocument>,
      ),
      (documents) => documents.dispose(),
    );
    host = MessageBodyContext(
      assets: dependencies.assets,
      policy: emojiPolicy,
      describe: known.describe,
      described: known.changes,
      held: held,
      downloadContext: kind.downloadContext,
      stages: _$stages,
      documents: (id) => documents.value[id],
      documentsVersion: documents,
      documentStyle: _$documentStyle,
      stickerFor: known.animatedOf,
      media: media,
      reactions: reactions,
      plainText: dependencies.lab.tuning.plainText,
      trace: dependencies.lab.trace,
    );
  }

  // The demo chat's other fact that gates the large emoji: the user is no
  // admin of it (its stickers right is the capabilities').
  static const bool _isChatAdmin = false;

  final MessageSettingsGroup _settings;
  final listen.ValueListenable<Capability> _stickers;

  /// What the message bodies take from the chat.
  late final MessageBodyContext host;

  // How the chat's embeds draw an outline preview and its document rows are
  // set: told, as the bodies paint on a canvas with no context to resolve
  // them from.
  late final ValueNotifier<MediaStageStyle> _$stages;
  late final ValueNotifier<DocumentRowStyle> _$documentStyle;

  // Where a tap on an emoji sticker goes, on its way to the other user.
  late final EmojiInteractionBatcher _$interactions;

  // The chat's emoji decision now: the setting's two choices and the chat's
  // own facts.
  LargeEmojiPolicy _emojiPolicy() => LargeEmojiPolicy(
    enabled: _settings.largeEmoji.value.value,
    stickers: _stickers.value,
    isAdmin: _isChatAdmin,
    desktopRegularLimit: _settings.largeEmojiDesktopLimit.value.value,
  );

  /// Draws the bodies, those already in the chat too, in [stages] and
  /// [documentStyle].
  void restyle({
    required MediaStageStyle stages,
    required DocumentRowStyle documentStyle,
  }) {
    _$stages.value = stages;
    _$documentStyle.value = documentStyle;
  }

  /// Takes a sticker gesture and says whether it was a direct interaction: a
  /// tap on an emoji with an effect, which its body replays.
  bool takesInteraction(ChatStickerActivated activation) =>
      _$interactions.onActivated(activation);
}

/// Interactions no server takes yet: the chat says so for each batch in
/// place of sending it.
final class _EmojiInteractionSink$NotBuilt implements EmojiInteractionSink {
  const _EmojiInteractionSink$NotBuilt(
    this._feedback, {
    required ContentKey? Function(ContentKey emoji) animatedOf,
  }) : _animatedOf = animatedOf;

  // A real host counts the effects the animated-emoji set holds for the
  // emoji; here every emoji that moves has the same number.
  static const int _effectCount = 3;

  final ChatSession$Feedback _feedback;
  final ContentKey? Function(ContentKey emoji) _animatedOf;

  /// The chat stands for a private chat with another user.
  @override
  bool get canInteract => true;

  @override
  int effectCountOf(ContentKey emoji) => switch (_animatedOf(emoji)) {
    _? => _effectCount,
    null => 0,
  };

  @override
  void send(EmojiInteractionBatch batch) =>
      _feedback.showNotBuilt(NotBuilt.emojiEffect);
}
