import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_script.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';

/// The fake server's script switch (debug builds): arms one event for the
/// chat's next send, or has a peer post now, so each of the outbox's paths
/// can be seen in the chat; has the server push a change of what the user may
/// do there, or take them out of a group or channel; and sets how far the server's clock is from
/// the device's ([ChatServer$Fake.clockOffset]).
class ChatServerScriptSheet extends StatelessWidget {
  /// The switch of [chatId] on [server].
  const ChatServerScriptSheet({
    required this.server,
    required this.chatId,
    super.key,
  });

  /// The server the chat sends to.
  final ChatServer$Fake server;

  /// The chat.
  final ChatId chatId;

  /// Key of the chat chrome's button that opens the sheet.
  static const ValueKey<String> openKey = ValueKey('fake-server-scripts');

  /// Key of the button that has a peer post now.
  static const ValueKey<String> peerNowKey = ValueKey('fake-server-peer-now');

  /// Key of the button that has a peer open what the user sent to be opened
  /// once.
  static const ValueKey<String> peerOpensOnceKey = ValueKey(
    'fake-server-peer-opens-once',
  );

  /// Key of [script]'s button.
  static ValueKey<String> scriptKey(ChatServerScript script) =>
      ValueKey('fake-server-script-${script.name}');

  /// Key of the button that gives the user [rights] in the chat.
  static ValueKey<String> rightsKey(ChatServerRights rights) =>
      ValueKey('fake-server-rights-${rights.name}');

  /// Key of the button that takes the user out of the chat.
  static const ValueKey<String> removeKey = ValueKey('fake-server-remove');

  /// Key of the server clock offset choice [offset].
  static ValueKey<String> clockOffsetKey(Duration offset) =>
      ValueKey('fake-server-clock-${offset.inMinutes}');

  /// The server clock offsets the sheet offers.
  static const List<Duration> clockOffsets = [
    Duration(minutes: -5),
    Duration.zero,
    Duration(minutes: 5),
  ];

  /// Shows the sheet over [context]'s navigator ([AppSheet]).
  static Future<void> show(
    BuildContext context, {
    required ChatServer$Fake server,
    required ChatId chatId,
  }) => AppSheet.show<void>(
    context,
    builder: (_) => ChatServerScriptSheet(server: server, chatId: chatId),
  );

  String _labelOf(ChatServerScript script) => switch (script) {
    ChatServerScript.peer => 'A peer posts during the next upload',
    ChatServerScript.conflict => 'The next send conflicts',
    ChatServerScript.reject => 'The next send is rejected',
    ChatServerScript.deny => 'The next send is denied',
    ChatServerScript.reupload => 'The next send asks for its media again',
    ChatServerScript.replay => 'The next send lands at another id',
    ChatServerScript.rejectEdit => 'The next edit is refused',
    ChatServerScript.rejectDelete => 'The next delete is refused',
    ChatServerScript.rejectReaction => 'The next reaction is refused',
    ChatServerScript.holdAnswer =>
      "Hold the next send's answer ${server.answerHold.inSeconds} s",
  };

  static String _offsetLabel(Duration offset) => switch (offset.inMinutes) {
    0 => '0',
    final minutes when minutes > 0 => '+$minutes min',
    final minutes => '−${-minutes} min',
  };

  // Whether the chat is one of many members, which a user can be out of.
  bool get _isLeft => server.chats.any(
    (chat) =>
        chat.id == chatId &&
        (chat.kind == ChatDeliveryKind.group ||
            chat.kind == ChatDeliveryKind.channel),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final text = ChromeTypography.of(context).copyWith(color: colors.onSurface);
    final heading = text.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: colors.primary,
    );
    Widget button(Key key, String label, VoidCallback onPressed) => TextButton(
      key: key,
      style: TextButton.styleFrom(alignment: Alignment.centerLeft),
      onPressed: () {
        onPressed();
        Navigator.of(context).pop();
      },
      child: Text(label, style: text),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Fake server', style: heading),
          const SizedBox(height: 8),
          Text('Server clock offset', style: text),
          const SizedBox(height: 4),
          ValueListenableBuilder<Duration>(
            valueListenable: server.clockOffset,
            builder: (context, current, _) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final offset in clockOffsets)
                  ChoiceChip(
                    key: clockOffsetKey(offset),
                    label: Text(_offsetLabel(offset), style: text),
                    selected: current == offset,
                    onSelected: (_) => server.clockOffset.value = offset,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.labServerPushes, style: heading),
          for (final rights in ChatServerRights.values)
            button(
              rightsKey(rights),
              l10n.labServerRights(rights.name),
              () => server.changeRights(chatId, rights),
            ),
          if (_isLeft)
            button(
              removeKey,
              l10n.labServerRemove,
              () => server.removeFromChat(chatId),
            ),
          const SizedBox(height: 8),
          Text('Scripts', style: heading),
          for (final script in ChatServerScript.values)
            button(
              scriptKey(script),
              _labelOf(script),
              () => server.script(chatId, script),
            ),
          button(peerNowKey, 'A peer posts now', () => server.postPeer(chatId)),
          button(
            peerOpensOnceKey,
            'A peer opens what I sent to be opened once',
            () => server.peerOpensOnce(chatId),
          ),
        ],
      ),
    );
  }
}
