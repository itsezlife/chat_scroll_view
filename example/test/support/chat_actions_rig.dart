import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_file_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/message_delivery_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionFlight;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_library/testing.dart';

import 'test_account.dart';
import 'test_l10n.dart';
import 'test_outbox.dart';

/// The real [ChatActions] of one chat over in-memory parts: an outbox to an
/// in-process server, the chat's own rights and protection, a saver, a file
/// opener and a clipboard a test reads back.
///
/// It is freed at the end of the test that made it, with every part it was
/// not given.
final class ChatActionsRig {
  /// The commands of the chat [chat] whose messages [source] holds.
  ///
  /// [outbox] is the app's, over [transfers] unless given; [selection] and
  /// [clipboard] are the chat's own unless given. The chat starts with
  /// [initial] rights, every message editable unless given; [packs] are the ones that can be opened.
  ChatActionsRig(
    this.source, {
    ChatCapabilities initial = const ChatCapabilities(
      editing: EditingCapabilities.unrestricted,
    ),
    ChatSelectionController? selection,
    FakeRichClipboard? clipboard,
    AppOutbox? outbox,
    ChatSaveEntries? entries,
    List<Pack> packs = const [],
    bool shares = false,
    MessageEditPolicy editPolicy = MessageEditPolicy.android,
  }) : clipboard = clipboard ?? FakeRichClipboard(),
       packs = FakePackSource(packs) {
    this.selection = selection ?? ChatSelectionController(chatId: '$chat');
    final ownOutbox = outbox == null;
    this.outbox =
        outbox ??
        TestOutbox.over(
          transfers,
          server: ChatServer$Fake(
            seed: TestAccount.seed,
            peerDelay: Duration.zero,
          ),
        );
    bound = this.outbox.chat(chat)..bind(source);
    surfaces.register(bulletins);
    rights = ChatCapabilitiesBinding(
      chatId: chat,
      initial: initial,
      bulletins: surfaces,
      strings: () => ChatDenialStrings.of(TestL10n.en),
      hintBulletins: true,
    );
    protection = ChatProtectionBinding(
      chatId: chat,
      capabilities: rights.capabilities,
      feedback: rights.feedback,
      selection: this.selection,
      messageProtected: (id) => source.getMessage(id)?.isProtected ?? false,
      setSecure: ({required secure}) async => true,
    );
    files = ChatFileActions(
      chatId: chat,
      opener: opener,
      bulletins: surfaces,
      strings: () => ChatFileStrings.of(TestL10n.en),
      localContent: localContent,
      share: shares
          ? (path, {required name, required mimeType}) async => shared.add(name)
          : null,
    );
    saves = ChatMediaSaves(
      saver: saver,
      chatId: chat,
      entries: entries ?? ChatSaveEntries.android,
      mediaOf: (id) => source.getMessage(id)?.media ?? const [],
      allowedOf: protection.itemActionsOf,
      reportDenied: (id) => protection.reportDenied(CapabilityAction.save, id),
    );
    // A send the chat's rights refuse is told as the open chat tells it.
    final unfollow = bound.binding.followCapabilities(rights.capabilities);
    void tell(OutboxNotice notice) {
      if (notice case OutboxNotice$Denied(:final action, :final reason)) {
        rights.showDenied(action, reason);
      }
    }

    bound.addNoticeListener(tell);
    void refused(ChatSelectionInteraction interaction) {
      if (interaction case final ChatCopyRefused refusal) {
        protection.reportRefused(refusal);
      }
    }

    this.selection.addInteractionListener(refused);
    libraryShown = DeferredLibraryView(library);
    libraryActions = LibraryActions(
      packs: this.packs,
      library: library,
      shown: libraryShown,
      canPickStickers: () => rights.value.sending.stickers.isAllowed,
    );
    actions = ChatActions(
      source: source,
      outbox: bound,
      delivery: MessageDelivery$Outbox(bound),
      rights: rights,
      protection: protection,
      saves: saves,
      files: files,
      selection: this.selection,
      scroll: scroll,
      clipboard: this.clipboard,
      reactions: MessageReactionChoice(
        reactions: bound.reactions,
        flight: flight,
      ),
      library: libraryActions,
      describe: BundledPacks.describe,
      isSelf: (message) => message.isFrom(TestAccount.session.user.id),
      editPolicy: editPolicy,
    );
    addTearDown(() async {
      actions.dispose();
      flight.dispose();
      libraryActions.dispose();
      bound.removeNoticeListener(tell);
      this.selection.removeInteractionListener(refused);
      unfollow();
      libraryShown.dispose();
      saves.dispose();
      files.dispose();
      protection.dispose();
      rights.dispose();
      if (selection == null) this.selection.dispose();
      scroll.dispose();
      bulletins.dispose();
      library.dispose();
      this.packs.dispose();
      if (ownOutbox) await this.outbox.dispose();
    });
  }

  /// The chat.
  static const ChatId chat = ChatId('chat-1');

  /// The commands.
  late final ChatActions actions;

  /// The commands on the user's packs and lists, of [actions].
  late final LibraryActions libraryActions;

  /// The messages; the test's own to free.
  final ChatDataSource source;

  /// The outbox's jobs.
  final FakeOutboxTransfers transfers = FakeOutboxTransfers();

  /// The app's outbox, and the chat's part of it.
  late final AppOutbox outbox;

  /// The chat's binding to [outbox].
  late final OutboxChat bound;

  /// The chat's rights; [ChatCapabilitiesBinding.set] changes them live.
  late final ChatCapabilitiesBinding rights;

  /// What protection takes from the chat.
  late final ChatProtectionBinding protection;

  /// The chat's saves, through [saver].
  late final ChatMediaSaves saves;

  /// The files' own actions, through [opener].
  late final ChatFileActions files;

  /// The list's selection.
  late final ChatSelectionController selection;

  /// The list's scroll; no list is attached unless the test shows one.
  final ChatScrollController scroll = ChatScrollController();

  /// The reactions' way to their chips.
  final ReactionFlight flight = ReactionFlight(
    set: const AppReactionSet(animatedOf: AnimatedEmojiPack.stickerFor),
  );

  /// Where a denial shows.
  final BulletinController bulletins = BulletinController();

  /// The app's surfaces, [bulletins] the lowest.
  final BulletinSurfaces surfaces = BulletinSurfaces();

  /// What was copied.
  final FakeRichClipboard clipboard;

  /// What was saved.
  final FakeMediaSaver saver = FakeMediaSaver();

  /// What was opened and shown in its folder.
  final FakeFileOpener opener = FakeFileOpener();

  /// The names of the files shared.
  final List<String> shared = [];

  /// Where the device holds each file.
  final FakeTrackedTransfers localContent = FakeTrackedTransfers();

  /// The packs there are.
  final FakePackSource packs;

  /// The user's lists, and the panel's view of them.
  final FakeContentLibrary library = FakeContentLibrary(
    limits: const LibraryLimits(favouriteStickers: 5, savedGifs: 200),
  );

  /// The panel's view of [library].
  late final DeferredLibraryView libraryShown;

  /// Every outcome [hear] was given, in order.
  final List<ChatActionOutcome> outcomes = [];

  /// Hears an outcome, where a widget under test wants a listener.
  Future<void> hear(ChatActionOutcome outcome) async => outcomes.add(outcome);

  /// The denial shown last; null for none.
  String? get denial => bulletins.current.value?.bulletin.message;
}
