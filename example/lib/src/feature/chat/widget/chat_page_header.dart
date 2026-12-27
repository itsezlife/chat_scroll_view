import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_header_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_header_action.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_presence_subtitle.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_ui/chat_ui.dart'
    show ChatHeaderController, SoundPickerScope;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// The header of a chat's page: what the app knows of the chat by its id,
/// with or without the chat itself.
///
/// The page shows it from its first frame and the open chat keeps it: the
/// chat adds its [searchField]'s search, its [debugTools] and the selection.
class ChatPageHeader extends StatefulWidget {
  /// The header of the chat [chatId], a chat of [kind].
  const ChatPageHeader({
    required this.dependencies,
    required this.chatId,
    required this.kind,
    required this.title,
    required this.facts,
    required this.controller,
    required this.commands,
    required this.previewing,
    required this.backInChat,
    this.searchField,
    this.debugTools,
    this.selectionCapHits,
    super.key,
  });

  /// The app's long-lived dependencies.
  final ChatDependencies dependencies;

  /// The chat.
  final ChatId chatId;

  /// The class of the conversation.
  final ChatDeliveryKind kind;

  /// The chat's name; the app's word for a chat when null.
  final String? title;

  /// What the server says of the chat: its members are counted.
  final ValueListenable<ChatFactsState> facts;

  /// The header's mode and the guard on its buttons.
  final ChatHeaderController<ChatHeaderAction> controller;

  /// What its buttons do.
  final ChatHeaderCommands commands;

  /// Whether the chat is shown as a preview.
  final bool previewing;

  /// Whether the back shows; see [ChatHeader.backInChat].
  final bool backInChat;

  /// The search field; no search button when null.
  final Widget? searchField;

  /// The open chat's debug tools; null without any.
  final ChatDebugTools? debugTools;

  /// See [ChatHeader.selectionCapHits].
  final ValueListenable<int>? selectionCapHits;

  @override
  State<ChatPageHeader> createState() => _ChatPageHeaderState();
}

class _ChatPageHeaderState extends State<ChatPageHeader> {
  String get _title => widget.title ?? context.l10n.chatFallbackTitle;

  // The subtitle counts the members, which the server may say later.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.facts,
    builder: (context, _) {
      final status = widget.dependencies.account.connection.status;
      return widget.previewing
          ? ChatHeader.preview(
              title: _title,
              subtitle: _headerSubtitle,
              subtitleLine: _presenceSubtitle(),
              status: status,
              chat: widget.chatId,
            )
          : ChatHeader(
              controller: widget.controller,
              title: _title,
              subtitle: _headerSubtitle,
              subtitleLine: _presenceSubtitle(),
              status: status,
              chat: widget.chatId,
              commands: widget.commands,
              backInChat: widget.backInChat,
              searchField: widget.searchField,
              menu: _headerMenu(),
              selectionCapHits: widget.selectionCapHits,
            );
    },
  );

  /// What the header says under the chat's name while online, where the
  /// account's presence says nothing: a line of its [ChatDeliveryKind]; none
  /// for a group or channel whose server counts no members.
  String? get _headerSubtitle {
    final l10n = context.l10n;
    final count = widget.facts.value.facts.memberCount;
    return switch ((widget.kind, count)) {
      (ChatDeliveryKind.privateChat, _) => l10n.presenceLastSeenRecently,
      (ChatDeliveryKind.group, final count?) => l10n.presenceMembers(count),
      (ChatDeliveryKind.channel, final count?) => l10n.chatSubscribers(count),
      _ => null,
    };
  }

  /// The header's subtitle over the account's presence: a send action, the
  /// peer's status, the group's members online; null without presence.
  Widget? _presenceSubtitle() {
    final account = widget.dependencies.account;
    if (account is! Account$Synced) return null;
    final presence = account.presence;
    if (presence == null) return null;
    final chat = widget.chatId;
    return ChatPresenceSubtitle(
      presence: presence.presence,
      chat: chat,
      kind: widget.kind.chatKind,
      peer: presence.peerOf(chat),
      saved: widget.kind == ChatDeliveryKind.savedMessages,
      // A direct chat whose peer is not known yet says nothing rather
      // than a guess.
      fallback: switch (widget.kind) {
        ChatDeliveryKind.privateChat => null,
        _ => _headerSubtitle,
      },
      connection: account.connection.status,
      motion: AppPlatformPolicy.current().statusLineMotion,
    );
  }

  /// The rows of the header's more-options menu.
  List<ChromeMenuEntry> _headerMenu() {
    final dependencies = widget.dependencies;
    return [
      if (widget.debugTools case final debug? when debug.tools.isNotEmpty)
        ChromeMenuEntry.action(
          id: 'debug',
          icon: const Icon(Icons.bug_report_outlined),
          label: context.l10n.pageDebugTools,
          onSelected: () => unawaited(debug.show(context)),
        ),
      // The notes to oneself notify of nothing.
      if (dependencies.notifications case NotificationsGroup$Synced(
        :final soundPickers,
      ) when widget.kind != ChatDeliveryKind.savedMessages)
        ChromeMenuEntry.action(
          id: 'sound',
          icon: const ChromeIcon(ChromeIconId.unmute),
          label: context.l10n.soundPickerTitle,
          onSelected: () => unawaited(
            soundPickers.open(
              context,
              SoundPickerScope.chat(widget.chatId, widget.kind.chatKind),
              name: _title,
            ),
          ),
        ),
      ChromeMenuEntry.action(
        id: 'settings',
        icon: const ChromeIcon(ChromeIconId.settings),
        label: context.l10n.pageSettings,
        onSelected: () => unawaited(
          AppNavigator.push(
            context,
            SettingsPage.routeOf(
              SettingsGroups(
                messages: dependencies.stores.messages,
                lastSeen: dependencies.account.lastSeen,
                data: DataSettingsGroup(journal: dependencies.journal),
                clipboard: dependencies.composer.clipboard,
                pictures: PicturesSettingsGroup(
                  pictures: dependencies.pictures,
                  name: dependencies.account.backend.session.user?.name ?? '',
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}
