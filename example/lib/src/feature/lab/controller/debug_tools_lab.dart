import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:chat_scroll_view_example/src/backend/fake/away_posts.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/backend/fake/reaction_peers.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/capabilities_switcher.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/outbox_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/panel_trace.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/save_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/network_cut.dart';
import 'package:chat_scroll_view_example/src/feature/lab/model/lab_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/capabilities_switcher_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_open_failure_hints.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_server_script_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/notifications_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/outbox_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/presence_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/reaction_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/save_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:mpx_library/mpx_library.dart';

/// The ids of the lab's debug tools, for their rows' keys.
abstract final class ChatDebugToolId {
  /// The fake server's scripts.
  static const String fakeServer = 'fake-server';

  /// The outbox's debug panel.
  static const String outbox = 'outbox';

  /// The chat rights switcher.
  static const String chatRights = 'chat-rights';

  /// The saves' debug panel.
  static const String saves = 'saves';

  /// The demo presence's drives.
  static const String presence = 'presence';

  /// The reactions' drives: the peers', the server's refusal, the chat's
  /// mode and limits.
  static const String reaction = 'reaction';

  /// The demo notifications' drives.
  static const String notifications = 'notifications';
}

/// The lab's debug tools over the app's dependencies.
///
/// Made with the lab, before most of what the tools act on: each part is
/// made on its first use, once the app runs, and kept until the app frees
/// what it made, so a kill asked for outlives the panel that asked and a
/// chat that closed.
final class DebugTools$Lab implements DebugTools {
  /// The tools over the running [app], read on their first use, and freed by
  /// [teardowns]; [networkCut] is the switch the app's network goes through.
  DebugTools$Lab({
    required LabDependencies Function() app,
    required NetworkCut networkCut,
    required TeardownStack teardowns,
  }) : _networkCut = networkCut,
       _readApp = app,
       _teardowns = teardowns;

  // The photo the save panel saves, of the app's own bundle.
  static const String _saveAsset = 'assets/media_photos/harbour.jpg';

  final LabDependencies Function() _readApp;
  final NetworkCut _networkCut;
  final TeardownStack _teardowns;

  late final LabDependencies _app = _readApp();

  /// The in-process server behind the app, where it runs over one.
  late final LabBackend backend = LabBackend(
    _app.account,
    transfers: _app.transfers,
  );

  /// The outbox panel's actions.
  late final OutboxDebugActions outboxActions = _teardowns.own(
    OutboxDebugActions(
      serverSilent: backend.silent,
      engine: switch (_app.transfers) {
        final transfers? => TransferDebugHooks.engine(
          transfers,
          cut: _networkCut,
          transport: backend.uploads,
        ),
        null => null,
      },
    ),
    (actions) => actions.dispose(),
  );

  /// The save panel's actions: a bundled photo to each destination.
  late final SaveDebugActions saveActions = _teardowns.own(
    SaveDebugActions(
      saver: _app.saver,
      demoItem: () async => SaveItem.bytes(
        (await rootBundle.load(_saveAsset)).buffer.asUint8List(),
        name: 'harbour.jpg',
        mimeType: 'image/jpeg',
        kind: SaveItemKind.photo,
      ),
    ),
    (actions) => actions.dispose(),
  );

  /// The in-process server's "send while away"; null over another server.
  late final AwayPosts? awayPosts = switch (backend.log) {
    final log? => _teardowns.own<AwayPosts>(
      AwayPosts(log),
      (away) => away.dispose(),
    ),
    null => null,
  };

  @override
  Widget openFailure(Object error) =>
      ChatOpenFailureHints(error: error, supabaseUrl: backend.supabaseUrl);

  @override
  ChatDebugTools ofChat(ChatDebugSubject subject) =>
      ChatDebugTools$Lab(this, subject);
}

/// The lab's tools of one open chat.
final class ChatDebugTools$Lab implements ChatDebugTools {
  /// The tools of the chat [subject], over the app's [lab].
  ChatDebugTools$Lab(this.lab, this.subject);

  /// The app's part of the tools.
  final DebugTools$Lab lab;

  /// The open chat.
  final ChatDebugSubject subject;

  // Kept while the chat is open: its guard and the limits it restores
  // outlive the sheet.
  late final CapabilitiesSwitcher _switcher = CapabilitiesSwitcher(
    subject.rights,
    terms: lab.backend.terms,
  );

  ReactionPeers? _$peers;

  // The peers' reactions in this chat, made on first use; null without the
  // in-process update log. Kept while the chat is open: they play on under
  // the closed sheet.
  ReactionPeers? get _peers => switch (lab.backend.log) {
    final log? => _$peers ??= ReactionPeers(
      log: log,
      chatId: subject.chatId,
      recent: subject.recent,
      reactions: const AppReactionSet().order,
    ),
    null => null,
  };

  PanelTrace? _$trace;

  @override
  List<DebugTool> get tools {
    final app = lab._app;
    if (!app.config.lab.debugTools) return const [];
    final chatId = subject.chatId;
    final backend = lab.backend;
    final log = backend.log;
    return [
      if (backend.server case final server?)
        DebugTool(
          id: ChatDebugToolId.fakeServer,
          icon: Icons.dns_outlined,
          title: 'Fake server',
          description:
              "Script the server's next answer in this chat: a peer's "
              'message, a conflict, a reject or denial, a failed edit or '
              'delete.',
          open: (context) => ChatServerScriptSheet.show(
            context,
            server: server,
            chatId: chatId,
          ),
        ),
      DebugTool(
        id: ChatDebugToolId.outbox,
        icon: Icons.outbox_outlined,
        title: 'Outbox',
        description:
            "The chat's outgoing messages, their jobs and logs; fail or "
            'slow the upload transport.',
        open: (context) => AppNavigator.push(
          context,
          OutboxDebugPanel.route(
            outbox: app.account.outbox,
            chatId: chatId,
            actions: lab.outboxActions,
            server: backend.server,
            journal: app.journal,
            transport: backend.uploads,
            uploadServer: app.config.uploadServer,
            accountSync: switch (app.account) {
              Account$Synced(:final sync) => sync,
              Account$Unsynced() => null,
            },
            away: lab.awayPosts,
          ),
        ),
      ),
      if (backend.presence case final presence?)
        DebugTool(
          id: ChatDebugToolId.presence,
          icon: Icons.person_pin_circle_outlined,
          title: 'Presence',
          description:
              'Peers type, upload, choose stickers, come online and leave; '
              "the user's own heartbeat and actions as the server heard them.",
          open: (context) => PresenceDebugSheet.show(
            context,
            presence: presence,
            chatId: chatId,
          ),
        ),
      DebugTool(
        id: ChatDebugToolId.reaction,
        icon: Icons.favorite_border,
        title: 'Reactions',
        description:
            'Peers react to the last messages, by hand or on their own; '
            'the server refuses your next reaction; what the chat allows.',
        open: (context) => ReactionDebugSheet.show(
          context,
          rights: subject.rights,
          order: const AppReactionSet().order,
          peers: _peers,
          onRefuseNext: switch (backend.server) {
            final server? => () => server.script(
              chatId,
              ChatServerScript.rejectReaction,
            ),
            null => null,
          },
        ),
      ),
      DebugTool(
        id: ChatDebugToolId.chatRights,
        icon: Icons.admin_panel_settings_outlined,
        title: 'Chat rights',
        description:
            'Switch what you may do here: member, read only, banned, '
            'slow mode.',
        open: (context) =>
            CapabilitiesSwitcherSheet.show(context, switcher: _switcher),
      ),
      if ((app.notifications, log, backend.server) case (
        NotificationsGroup$Synced(messages: final notifications),
        final log?,
        final server?,
      ))
        DebugTool(
          id: ChatDebugToolId.notifications,
          icon: Icons.notifications_none_outlined,
          title: 'Notifications',
          description:
              'A peer writes in 5 s, a read or delete on another device, a '
              'mute elsewhere, a mention in a muted chat, a simulated push; '
              'the notices on show.',
          open: (context) => NotificationsDebugSheet.show(
            context,
            notifications: notifications,
            log: log,
            server: server,
            chatId: chatId,
          ),
        ),
      DebugTool(
        id: ChatDebugToolId.saves,
        icon: Icons.save_alt_outlined,
        title: 'Saves',
        description:
            'Saves to the device: their jobs, permission and failures.',
        open: (context) => AppNavigator.push(
          context,
          SaveDebugPanel.route(actions: lab.saveActions),
        ),
      ),
    ];
  }

  @override
  Future<void> show(BuildContext context) =>
      ChatDebugSheet.show(context, tools: tools);

  @override
  void followScroll(ChatScrollController controller) =>
      ScrollLab.watch(controller);

  @override
  void followInput(ComposerSession input) {
    if (!lab._app.config.lab.panelTrace) return;
    _$trace?.dispose();
    _$trace = PanelTrace(input);
  }

  @override
  void dispose() {
    _$peers?.dispose();
    _$peers = null;
    _$trace?.dispose();
    _$trace = null;
  }
}
