import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:chat_scroll_view_example/src/backend/fake/away_posts.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart'
    show AppBackend;
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/capabilities_switcher.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/outbox_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/panel_trace.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/save_debug_actions.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/capabilities_switcher_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/chat_open_failure_hints.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/demo_server_script_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/notifications_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/outbox_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/presence_debug_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/lab/widget/save_debug_panel.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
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

  /// A peer's reaction to the user's message (the demo's unread reactions).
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
  /// The tools over [dependencies], freed by [teardowns]. [networkCut] and [serverSilent] are the
  /// in-process server's switches, read on the first use of the outbox
  /// panel.
  DebugTools$Lab({
    required Dependencies dependencies,
    required TeardownStack teardowns,
    required NetworkCut Function() networkCut,
    required ValueNotifier<bool> Function() serverSilent,
  }) : _dependencies = dependencies,
       _teardowns = teardowns,
       _networkCut = networkCut,
       _serverSilent = serverSilent;

  // The photo the save panel saves, of the app's own bundle.
  static const String _saveAsset = 'assets/media_photos/harbour.jpg';

  final Dependencies _dependencies;
  final TeardownStack _teardowns;
  final NetworkCut Function() _networkCut;
  final ValueNotifier<bool> Function() _serverSilent;

  /// The in-process server behind the app, where it runs over one.
  late final LabBackend backend = LabBackend(_dependencies);

  /// The outbox panel's actions.
  late final OutboxDebugActions outboxActions = _teardowns.own(
    OutboxDebugActions(
      serverSilent: _serverSilent(),
      engine: switch (_dependencies.transfers) {
        final transfers? => TransferDebugHooks.engine(
          transfers,
          cut: _networkCut(),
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
      saver: _dependencies.saver,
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
    subject.rights(),
  );

  PanelTrace? _$trace;

  @override
  List<DebugTool> get tools {
    final dependencies = lab._dependencies;
    if (!dependencies.config.lab.debugTools) return const [];
    final chatId = subject.chatId;
    final backend = lab.backend;
    final log = backend.log;
    return [
      if (subject.hasOutbox()) ...[
        if (backend.server case final server?)
          DebugTool(
            id: ChatDebugToolId.fakeServer,
            icon: Icons.dns_outlined,
            title: 'Fake server',
            description:
                "Script the server's next answer in this chat: a peer's "
                'message, a conflict, a reject or denial, a failed edit or '
                'delete.',
            open: (context) => DemoServerScriptSheet.show(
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
              outbox: dependencies.outbox,
              chatId: chatId,
              actions: lab.outboxActions,
              server: backend.server,
              journal: dependencies.journal,
              transport: backend.uploads,
              uploadServer: dependencies.config.uploadServer,
              accountSync: dependencies.accountSync,
              away: lab.awayPosts,
            ),
          ),
        ),
      ],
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
      if (log != null)
        DebugTool(
          id: ChatDebugToolId.reaction,
          icon: Icons.favorite_border,
          title: 'React to my last message',
          description:
              "A peer reacts to your message: the chat's row in the list "
              'shows the reaction heart until the chat is opened again.',
          open: (_) async => log.addUnreadReaction(chatId),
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
      if ((dependencies.notifications, log, backend.server) case (
        final notifications?,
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
  Widget openFailure(Object error) {
    final config = lab._dependencies.config;
    return ChatOpenFailureHints(
      error: error,
      supabaseUrl: switch (config.backend) {
        AppBackend.supabase => config.supabaseUrl,
        AppBackend.fake => null,
      },
    );
  }

  @override
  void followScroll(ChatScrollController controller) =>
      ScrollLab.watch(controller);

  @override
  void followInput(ChatInputSet input) {
    if (!lab._dependencies.config.lab.panelTrace) return;
    _$trace?.dispose();
    _$trace = PanelTrace(input);
  }

  @override
  void dispose() {
    _$trace?.dispose();
    _$trace = null;
  }
}
