import 'package:attach_model/attach_model.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaItemAction;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// The commands of a chat where everything is allowed: a command does nothing
/// but write its name and its message to [heard].
///
/// For a surface whose own behaviour is under test. What a command does is
/// the real one's, which `ChatActionsRig` builds.
base class ChatActions$Fake extends Fake implements ChatActions {
  /// Commands of a chat whose messages [editable] answers for (every one may
  /// be edited unless given) and whose selection offers [selectionSave].
  ChatActions$Fake({
    MessageDelivery? delivery,
    bool Function(int messageId)? editable,
    this.selectionSave,
  }) : delivery = delivery ?? MessageDelivery$Settled(),
       _editable = editable;

  final bool Function(int messageId)? _editable;

  @override
  bool canSaveTone(int messageId) => false;

  @override
  bool hasOpenWords(int messageId) => false;

  /// The save entry offered over a selection; null for none.
  final ChatSaveEntry? Function(Iterable<int> messageIds)? selectionSave;

  /// The commands run, in order: the name, the message and, for one item of
  /// it, the item.
  final List<String> heard = [];

  ChatActionOutcome _hear(
    String command, [
    ChatActionOutcome outcome = const ChatActionOutcome.quiet(),
  ]) {
    heard.add(command);
    return outcome;
  }

  @override
  final MessageDelivery delivery;

  @override
  WriteAccess get writeAccess => const WriteAccess.canWrite();

  @override
  ProtectionFlags protectionOf(Iterable<int> messageIds) =>
      ProtectionFlags.none;

  @override
  bool canCopy(Iterable<int> messageIds) => true;

  @override
  bool canEdit(int messageId) => _editable?.call(messageId) ?? true;

  @override
  Set<MediaItemAction> itemActionsOf(int messageId, MediaItem item) =>
      MediaItemAction.allowedItemActions(
        item,
        protection: const ChatProtection(),
        messageProtected: false,
      );

  @override
  bool get canShareFiles => false;

  @override
  bool canReveal(MediaItem item) => false;

  @override
  ChatSaveEntry? saveEntryOf(
    int messageId,
    List<MediaItem> targets, {
    Object? part,
  }) => null;

  @override
  ChatSaveEntry? selectionSaveEntryOf(Iterable<int> messageIds) =>
      selectionSave?.call(messageIds);

  @override
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message) async =>
      _hear('send ${message.body}');

  @override
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) async => _hear('send planned ${sends.length}');

  @override
  ChatActionOutcome beginEdit(int messageId, {MediaItem? item}) =>
      _hear('edit $messageId${item == null ? '' : ' ${item.id}'}');

  @override
  ChatActionOutcome editSelected() => _hear('edit selected');

  @override
  ChatActionOutcome delete(Iterable<int> ids) =>
      _hear('delete ${ids.join(' ')}');

  @override
  ChatActionOutcome deleteItem(int messageId, MediaItem item) =>
      _hear('delete $messageId ${item.id}');

  @override
  ChatActionOutcome deleteSelected() => _hear('delete selected');

  @override
  ChatActionOutcome copySelected() => _hear('copy selected');

  @override
  Future<ChatActionOutcome> copyMessages(
    List<int> ids, {
    bool endsSelection = false,
  }) async => _hear('copy ${ids.join(' ')}');

  @override
  ChatActionOutcome selectText() => _hear('select text');

  @override
  ChatActionOutcome forward(Iterable<int> ids) =>
      _hear('forward ${ids.join(' ')}');

  @override
  ChatActionOutcome reply(int messageId) => _hear(
    'reply $messageId',
    const ChatActionOutcome.notBuilt(NotBuilt.reply),
  );

  @override
  ChatActionOutcome react(
    int messageId,
    Reaction reaction, {
    ReactionTrigger trigger = ReactionTrigger.pick,
    Rect? origin,
    PickSource source = PickSource.collection,
  }) => _hear('react $messageId ${reaction.key.encoded}');

  @override
  ChatActionOutcome saveSelected(ChatSaveEntry entry) => _hear('save selected');

  @override
  late final LibraryActions library = LibraryActions$Fake(_hear);
}

/// The commands on the user's packs, told to the chat's as its own are.
base class LibraryActions$Fake extends Fake implements LibraryActions {
  /// Commands that tell the argument their name and answer its outcome.
  LibraryActions$Fake(this._hear);

  final ChatActionOutcome Function(String command, [ChatActionOutcome outcome])
  _hear;

  @override
  ChatActionOutcome openEmojiPacks(List<PackId> packs) =>
      _hear('open emoji packs', ChatActionOutcome.opensEmojiPacks(packs));
}

/// The delivery of a chat whose every message the server has.
final class MessageDelivery$Settled extends Fake implements MessageDelivery {
  /// Creates the delivery.
  MessageDelivery$Settled();

  @override
  Listenable get changes => const _Never();

  @override
  DeliveryGlyph? glyphOf(int messageId) => null;

  @override
  bool isSending(int messageId) => false;

  @override
  bool isFailed(int messageId) => false;

  @override
  bool isEditPending(int messageId) => false;
}

final class _Never implements Listenable {
  const _Never();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
