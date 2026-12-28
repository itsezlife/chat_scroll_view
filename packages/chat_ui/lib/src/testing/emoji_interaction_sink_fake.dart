import 'package:chat_ui/src/interaction/emoji_interaction_batcher.dart';
import 'package:content_model/content_model.dart';

/// An [EmojiInteractionSink] that keeps what it is sent.
final class EmojiInteractionSink$Fake implements EmojiInteractionSink {
  /// A chat where every unicode emoji has [effects] effects and a custom one
  /// [customEffects].
  EmojiInteractionSink$Fake({
    this.canInteract = true,
    this.effects = 3,
    this.customEffects = 0,
  });

  @override
  bool canInteract;

  /// How many effects a unicode emoji has.
  int effects;

  /// How many effects a custom emoji has.
  int customEffects;

  /// The batches sent, in order.
  final List<EmojiInteractionBatch> sent = [];

  @override
  int effectCountOf(ContentKey emoji) =>
      emoji is ContentKey$Unicode ? effects : customEffects;

  @override
  void send(EmojiInteractionBatch batch) => sent.add(batch);
}
