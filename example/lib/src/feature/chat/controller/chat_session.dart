import 'dart:ui' show FlutterView;

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart'
    show ChatOpenMissed;
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reader.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_bodies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_composer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_ear.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_files.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_media.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_messages.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_reading.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_search.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_viewport.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_session_environment.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show AttachPicker;
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:chat_ui/chat_ui.dart' show ChatHeaderController;
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/foundation.dart';
import 'package:panel_presentation/panel_presentation.dart'
    show PanelPresentationPolicy;

/// The groups of a [ChatSession], in the order they are made; they are freed
/// in the reverse of it.
///
/// The order is a contract: a group reads only the groups before it, and is
/// freed while they still live.
enum ChatSessionGroup {
  /// The bulletins and notices: everything after it tells something, and
  /// freed last they commit an Undo still showing.
  feedback,

  /// The scroll, the selection and the laid-out bodies.
  viewport,

  /// The capabilities and the protection, which is hooked into the selection.
  rights,

  /// The chat's hold on the outbox; a send follows the rights.
  messages,

  /// The saves and the file actions, for what the rights allow.
  files,

  /// The reactions: how one is chosen, their rights, the unread ones.
  reactions,

  /// The user's commands on the chat's messages, over all of the above; what
  /// comes after runs them.
  actions,

  /// The media cells' state, the link previews and the viewer, whose actions
  /// are commands.
  media,

  /// The composer and its panel, which send through the commands and look
  /// links up with the media.
  composer,

  /// What the rows are drawn with, held still while the panel covers them.
  bodies,

  /// A debug build's tools, which follow the scroll and the composer.
  debugTools,

  /// The message menu and the actions on the selection, over all of the
  /// above.
  commands,

  /// The search.
  search,

  /// The header's mode, over the search and the selection's actions.
  header,

  /// What raising the phone and the volume keys start, by what of the above is
  /// open.
  ear,

  /// The unread boundary, the page-down and the reading position: freed
  /// first, while the list and the outbox they write from still live.
  reading,
}

/// Hears a group of a [ChatSession] made (`created` true) and freed.
typedef ChatSessionWatch =
    void Function(ChatSessionGroup group, {required bool created});

/// Everything that lives for one opened chat, made at once and freed at once.
///
/// It is made complete from an [OpenedChat]: nothing in it waits for the chat
/// or is null until it is there. Its parts are grouped by what they are for,
/// each group a small object that owns what it makes; [ChatSessionGroup] is
/// the order, stated there with its reasons. Should a group fail as it is
/// made, those before it (and what the failing one had made) are freed in the
/// same order, and the failure is the caller's.
///
/// It takes nothing from the widget tree by itself: the window and the theme
/// are an environment given to it ([environment]), and what it puts in front
/// of the user goes through [ChatSurfaces].
final class ChatSession {
  /// The session of [chat], a chat of [kind] called [title], over the app's
  /// [dependencies]. [missed] is what happened in it while it opened.
  ///
  /// It starts in [environment], on [view] with [softKeyboard]; the panel
  /// appears where [presentationPolicy] says (the platform's when null), and
  /// [attachPicker] stands in for the attach sheet. What is read of the chat
  /// goes to [reader], older than the session and still there after it.
  /// Feedback goes to [bulletinSurfaces], questions and
  /// sheets to [surfaces]. [header] is the header already on the page, which
  /// outlives the session; the session makes its own without one. [watch] hears each group made and freed.
  factory ChatSession({
    required ChatDependencies dependencies,
    required OpenedChat chat,
    required ChatOpenMissed missed,
    required ChatDeliveryKind kind,
    required String title,
    required ChatSurfaces surfaces,
    required BulletinSurfaces bulletinSurfaces,
    required ChatReader reader,
    required ChatSessionEnvironment environment,
    required FlutterView view,
    SoftKeyboardPort softKeyboard = const PlatformSoftKeyboard(),
    PanelPresentationPolicy? presentationPolicy,
    AttachPicker? attachPicker,
    ChatHeaderController<ChatHeaderAction>? header,
    @visibleForTesting ChatSessionWatch? watch,
  }) {
    final ChatDependencies(:account, :stores, :assets) = dependencies;
    final ComposerDependencies(:panel, :clipboard) = dependencies.composer;
    final teardowns = TeardownStack();
    // The group's own teardown stands in the session's before the group is
    // made: one that fails halfway frees what it had made.
    T group<T>(
      ChatSessionGroup group,
      T Function(TeardownStack teardowns) make,
    ) {
      final own = teardowns.own(TeardownStack(), (own) => own.dispose());
      final made = make(own);
      teardowns.add(() => watch?.call(group, created: false));
      watch?.call(group, created: true);
      return made;
    }

    try {
      final feedback = group(
        ChatSessionGroup.feedback,
        (teardowns) => ChatSession$Feedback(
          teardowns,
          bulletinSurfaces: bulletinSurfaces,
          surfaces: surfaces,
          libraryLimits: panel.packs.library.limits,
        ),
      );
      // The calls that go up the order, each from a callback of the running
      // chat: what the user does in the viewport, whose a message in it is, an
      // item's options, and what a command run below came to.
      late final ChatSession$Commands commands;
      late final ChatSession$Messages messages;
      late final ChatSession$Composer composer;
      final viewport = group(
        ChatSessionGroup.viewport,
        (teardowns) => ChatSession$Viewport(
          teardowns,
          chatId: chat.chatId,
          clipboard: clipboard,
          scrolling: panel.emoji.scrolling,
          clock: assets.clock,
          isOwn: (messageId) => switch (chat.source.getMessage(messageId)) {
            final message? => messages.isSelf(message),
            null => false,
          },
          onInteraction: (interaction) => commands.onInteraction(interaction),
        ),
      );
      final rights = group(
        ChatSessionGroup.rights,
        (teardowns) => ChatSession$Rights(
          teardowns,
          chat: chat,
          kind: kind,
          messageLength: dependencies.messageLengthMax,
          feedback: feedback,
          selection: viewport.selection,
        ),
      );
      messages = group(
        ChatSessionGroup.messages,
        (teardowns) => ChatSession$Messages(
          teardowns,
          chat: chat,
          self: () => account.backend.session.user,
          feedback: feedback,
          rights: rights,
          surfaces: surfaces,
        ),
      );
      final files = group(
        ChatSessionGroup.files,
        (teardowns) => ChatSession$Files(
          teardowns,
          chat: chat,
          files: dependencies.files,
          feedback: feedback,
          rights: rights,
          surfaces: surfaces,
        ),
      );
      final reactions = group(
        ChatSessionGroup.reactions,
        (teardowns) => ChatSession$Reactions(
          teardowns,
          chat: chat,
          kind: kind,
          title: title,
          account: account,
          set: dependencies.reactions,
          recents: panel.recents,
          scroll: viewport.scroll,
          reader: reader,
          feedback: feedback,
          rights: rights,
          softKeyboard: softKeyboard,
          offeredAt: (id) => commands.offeredAt(id),
        ),
      );
      late final ChatSession$Media media;
      final actions = group(ChatSessionGroup.actions, (teardowns) {
        final library = teardowns.own(
          LibraryActions(
            packs: panel.packs.source,
            library: panel.packs.library,
            shown: panel.packs.libraryShown,
            canPickStickers: () => rights.host.value.sending.stickers.isAllowed,
          ),
          (library) => library.dispose(),
        );
        return teardowns.own(
          ChatActions(
            source: chat.source,
            outbox: chat.outbox,
            delivery: messages.delivery,
            rights: rights.host,
            protection: rights.protection,
            saves: files.saves,
            files: files.actions,
            selection: viewport.selection,
            scroll: viewport.scroll,
            clipboard: clipboard,
            reactions: reactions.choice,
            library: library,
            describe: panel.describe,
            isSelf: messages.isSelf,
            editPolicy: AppPlatformPolicy.current().messageEditPolicy,
            // The media are made with the actions.
            wordsOf: (id) => media.copiedWordsOf(id),
            tones: switch (dependencies.notifications) {
              NotificationsGroup$Synced(:final messageTones) => messageTones,
              NotificationsGroup$Unsynced() => null,
            },
          ),
          (actions) => actions.dispose(),
        );
      });
      Future<void> carryOut(ChatActionOutcome outcome) =>
          commands.carryOut(outcome);
      media = group(
        ChatSessionGroup.media,
        (teardowns) => ChatSession$Media(
          teardowns,
          chat: chat,
          kind: kind,
          title: title,
          library: dependencies.attach.library,
          playback: dependencies.playback,
          transcription: dependencies.transcription,
          sendOrigin: account.outbox.outbox.takeSendOrigin,
          resolveHistoryLinkPreviews: dependencies.resolveHistoryLinkPreviews,
          feedback: feedback,
          rights: rights,
          files: files,
          actions: actions,
          onOutcome: carryOut,
          surfaces: surfaces,
          openItemMenu: (context, messageId, part, rect) =>
              commands.openItemMenu(context, messageId, part, rect),
          viewerEditOf: (messageId, item) =>
              composer.viewerEditOf(messageId, item),
        ),
      );
      viewport.leaveOut(
        teardowns,
        isLine: media.sounds.isSpent,
        changes: media.sounds.openedChanges,
        source: chat.source,
      );
      // The draft's preview is drawn as the rows are, once it is asked for.
      late final ChatSession$Bodies bodies;
      composer = group(
        ChatSessionGroup.composer,
        (teardowns) => ChatSession$Composer(
          teardowns,
          chat: chat,
          title: title,
          kind: kind,
          dependencies: dependencies,
          view: view,
          softKeyboard: softKeyboard,
          presentationPolicy: presentationPolicy,
          attachPicker: attachPicker,
          feedback: feedback,
          rights: rights,
          actions: actions,
          onOutcome: carryOut,
          media: media,
          selection: viewport.selection,
          surfaces: surfaces,
          draftBubble: (context, preview) => surfaces.draftBubble(
            preview,
            bodies: bodies.host,
            sender: account.backend.session.user?.name ?? '',
            chatId: chat.chatId,
          ),
        ),
      );
      bodies = group(
        ChatSessionGroup.bodies,
        (teardowns) => ChatSession$Bodies(
          teardowns,
          chat: chat,
          kind: kind,
          dependencies: dependencies,
          feedback: feedback,
          rights: rights,
          media: media,
          reactions: reactions,
          held: composer.input.chatPlaybackHeld,
          stages: environment.stages,
          documentStyle: environment.documentStyle,
        ),
      );
      final debugTools = group(ChatSessionGroup.debugTools, (teardowns) {
        final tools = dependencies.lab.debugTools?.ofChat(
          ChatDebugSubject(
            chatId: chat.chatId,
            rights: rights.host,
            recent: messages.recent,
          ),
        );
        if (tools == null) return null;
        return teardowns.own(tools, (tools) => tools.dispose())
          ..followScroll(viewport.scroll)
          ..followInput(composer.input);
      });
      commands = group(
        ChatSessionGroup.commands,
        (teardowns) => ChatSession$Commands(
          teardowns,
          chat: chat,
          panel: panel,
          actions: actions,
          feedback: feedback,
          rights: rights,
          composer: composer,
          bodies: bodies,
          reactions: reactions,
          assets: assets,
          quickReactionSetting: stores.messages.quickReaction,
          selection: viewport.selection,
          surfaces: surfaces,
          offersLogs: debugTools?.tools.isNotEmpty ?? false,
          isGone: media.sounds.isSpent,
          isGroup: kind.chatKind != ChatKind.direct,
        ),
      );
      final search = group(
        ChatSessionGroup.search,
        (teardowns) => ChatSession$Search(
          teardowns,
          source: chat.source,
          scroll: viewport.scroll,
        ),
      );
      final headerGroup = group(
        ChatSessionGroup.header,
        (teardowns) => ChatSession$Header(
          teardowns,
          commands: commands,
          search: search,
          shown: header,
        ),
      );
      group(
        ChatSessionGroup.ear,
        (teardowns) => ChatSession$Ear(
          teardowns,
          audio: dependencies.audio,
          playback: dependencies.playback,
          isRead: reader.gate,
          media: media,
          composer: composer,
          commands: commands,
          search: search,
          header: headerGroup,
        ),
      );
      final readingGroup = group(
        ChatSessionGroup.reading,
        (teardowns) => ChatSession$Reading(
          teardowns,
          chat: chat,
          scroll: viewport.scroll,
          messages: messages,
          actions: actions,
          reader: reader,
          store: stores.centerBands,
          account: account,
          missed: missed,
        ),
      );
      final session = ChatSession._(
        teardowns: teardowns,
        chat: chat,
        feedback: feedback,
        viewport: viewport,
        rights: rights,
        messages: messages,
        files: files,
        reactions: reactions,
        actions: actions,
        media: media,
        composer: composer,
        bodies: bodies,
        debugTools: debugTools,
        commands: commands,
        search: search,
        header: headerGroup,
        reading: readingGroup,
      )..environment = environment;
      media.sounds.reveal = commands.showMessage;
      messages.tellMissed(missed.notices);
      return session;
    } on Object {
      teardowns.dispose();
      rethrow;
    }
  }

  ChatSession._({
    required TeardownStack teardowns,
    required this.chat,
    required this.feedback,
    required this.viewport,
    required this.rights,
    required this.messages,
    required this.files,
    required this.reactions,
    required this.actions,
    required this.media,
    required this.composer,
    required this.bodies,
    required this.debugTools,
    required this.commands,
    required this.search,
    required this.header,
    required this.reading,
  }) : _teardowns = teardowns;

  final TeardownStack _teardowns;

  /// The chat as it opened.
  final OpenedChat chat;

  /// See [ChatSessionGroup.feedback].
  final ChatSession$Feedback feedback;

  /// See [ChatSessionGroup.viewport].
  final ChatSession$Viewport viewport;

  /// See [ChatSessionGroup.rights].
  final ChatSession$Rights rights;

  /// See [ChatSessionGroup.messages].
  final ChatSession$Messages messages;

  /// See [ChatSessionGroup.files].
  final ChatSession$Files files;

  /// See [ChatSessionGroup.reactions].
  final ChatSession$Reactions reactions;

  /// See [ChatSessionGroup.actions].
  final ChatActions actions;

  /// See [ChatSessionGroup.media].
  final ChatSession$Media media;

  /// See [ChatSessionGroup.composer].
  final ChatSession$Composer composer;

  /// See [ChatSessionGroup.bodies].
  final ChatSession$Bodies bodies;

  /// See [ChatSessionGroup.debugTools]; null in a build without them.
  final ChatDebugTools? debugTools;

  /// See [ChatSessionGroup.commands].
  final ChatSession$Commands commands;

  /// See [ChatSessionGroup.search].
  final ChatSession$Search search;

  /// See [ChatSessionGroup.header].
  final ChatSession$Header header;

  /// See [ChatSessionGroup.reading].
  final ChatSession$Reading reading;

  ChatSessionEnvironment? _$environment;

  /// What the chat takes from where it is shown, given again each time the
  /// window, the theme or the preview changes.
  ChatSessionEnvironment get environment => _$environment!;

  set environment(ChatSessionEnvironment next) {
    final wasPreviewing = _$environment?.previewing ?? false;
    _$environment = next;
    bodies.restyle(stages: next.stages, documentStyle: next.documentStyle);
    // The particle colour follows the hidden text; the engine takes no other.
    viewport.spoilers.animate = next.spoilersMove;
    reactions.safeBottom = next.safeBottom;
    // A preview is a card below the status bar with nothing to type into:
    // its header is not under the status bar and the viewport keeps no
    // room for a composer.
    final previewing = next.previewing;
    final input = composer.input
      ..updateEnvironment(
        size: next.size,
        safeTop: previewing ? 0 : next.safeTop,
        safeBottom: next.safeBottom,
      )
      ..applyTheme(next.composer);
    input.insets
      ..setHeaderBar(GlassHeaderMetrics.barHeight)
      ..setComposerShown(shown: !previewing);
    if (previewing != wasPreviewing) {
      viewport.setSelectable(selectable: !previewing);
    }
  }

  /// The app's language changed: what was worded ahead is worded again.
  void reword() {
    if (viewport.selection.isSelectionMode) commands.selectionActions.reword();
  }

  /// Writes what the chat still holds (the reading position, the unsent
  /// text): the app hides, and may not come back.
  void flush() {
    reading.flushPosition();
    composer.input.flushDraft();
  }

  /// The chat closed: frees every group, in the reverse of
  /// [ChatSessionGroup]'s order. Idempotent.
  void dispose() => _teardowns.dispose();
}
