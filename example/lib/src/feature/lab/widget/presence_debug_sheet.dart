import 'package:chat_scroll_view_example/src/backend/fake/presence_source_fake.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';

/// The demo presence's drives (debug): the chat's peers act, come online
/// and leave, the feed is lost and back; and what the demo server heard of
/// the user (heartbeats, send actions, how the peers see them).
class PresenceDebugSheet extends StatelessWidget {
  /// The drives of [chatId] on [presence].
  const PresenceDebugSheet({
    required this.presence,
    required this.chatId,
    super.key,
  });

  /// The demo server's presence.
  final PresenceSource$Fake presence;

  /// The open chat.
  final ChatId chatId;

  /// Key of the button that has the chat's peers do [kind].
  static ValueKey<String> actKey(SendActionKind kind) =>
      ValueKey('presence-act-${kind.value}');

  /// Key of the button that has [count] group members type at once.
  static ValueKey<String> typersKey(int count) =>
      ValueKey('presence-typers-$count');

  /// Key of the button that stops every peer of the chat.
  static const ValueKey<String> stopKey = ValueKey('presence-stop');

  /// Key of the button that has a peer type, then post.
  static const ValueKey<String> typeThenPostKey = ValueKey(
    'presence-type-then-post',
  );

  /// Key of the status choice [name] (`online`, `offline`, `yesterday`,
  /// `month`).
  static ValueKey<String> statusKey(String name) =>
      ValueKey('presence-status-$name');

  /// Key of the feed switch.
  static const ValueKey<String> feedKey = ValueKey('presence-feed');

  /// Key of the line that says how the peers see the user.
  static const ValueKey<String> seenKey = ValueKey('presence-seen');

  /// Shows the sheet over [context]'s navigator ([AppSheet]).
  static Future<void> show(
    BuildContext context, {
    required PresenceSource$Fake presence,
    required ChatId chatId,
  }) => AppSheet.show<void>(
    context,
    builder: (_) => PresenceDebugSheet(presence: presence, chatId: chatId),
  );

  static const Map<SendActionKind, String> _acts = {
    SendActionKind.typing: 'Types',
    SendActionKind.recordingVoice: 'Records a voice message',
    SendActionKind.recordingRound: 'Records a video message',
    SendActionKind.uploadingPhoto: 'Sends a photo',
    SendActionKind.uploadingFile: 'Sends a file',
    SendActionKind.choosingSticker: 'Chooses a sticker',
  };

  /// [status] in a few words.
  static String describe(UserStatus? status) => switch (status) {
    null => 'unknown',
    UserStatus$Online(:final until) => 'online until ${_time(until)}',
    UserStatus$Offline(:final lastSeen) => 'last seen ${_time(lastSeen)}',
    UserStatus$Recently() => 'last seen recently',
    UserStatus$WithinWeek() => 'last seen within a week',
    UserStatus$WithinMonth() => 'last seen within a month',
    UserStatus$LongAgo() => 'last seen a long time ago',
  };

  static String _time(DateTime at) {
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.month}/${local.day} ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = ChromeTypography.of(context).copyWith(color: colors.onSurface);
    final small = text.copyWith(fontSize: 12);
    final heading = text.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: colors.primary,
    );
    final peers = presence.peersOf(chatId);
    Widget button(Key key, String label, VoidCallback? onPressed) =>
        OutlinedButton(
          key: key,
          onPressed: onPressed,
          child: Text(label, style: text),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Presence', style: heading),
          const SizedBox(height: 8),
          if (peers.isEmpty)
            Text('Nobody acts in this chat.', style: small)
          else ...[
            Text(
              'Peers: ${[for (final peer in peers) peer.name].join(', ')}',
              style: small,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(key: kind, value: label) in _acts.entries)
                  button(
                    actKey(kind),
                    label,
                    () => presence.peersAct(chatId, kind),
                  ),
                if (peers.length > 1) ...[
                  button(
                    typersKey(2),
                    'Two type',
                    () => presence.peersAct(
                      chatId,
                      SendActionKind.typing,
                      count: 2,
                    ),
                  ),
                  button(
                    typersKey(3),
                    'Three type',
                    () => presence.peersAct(
                      chatId,
                      SendActionKind.typing,
                      count: 3,
                    ),
                  ),
                ],
                button(stopKey, 'Stop', () => presence.peersStop(chatId)),
                button(
                  typeThenPostKey,
                  'Types, then posts',
                  () => presence.typeThenPost(
                    chatId,
                    'Typed before it was posted',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('${peers.first.name} is', style: heading),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                button(
                  statusKey('online'),
                  'Online',
                  () => presence.peerOnline(peers.first.user),
                ),
                button(
                  statusKey('offline'),
                  'Offline now',
                  () => presence.peerOffline(peers.first.user),
                ),
                button(
                  statusKey('yesterday'),
                  'Seen yesterday',
                  () => presence.peerOffline(
                    peers.first.user,
                    ago: const Duration(days: 1),
                  ),
                ),
                button(
                  statusKey('month'),
                  'Seen a month ago',
                  () => presence.peerOffline(
                    peers.first.user,
                    ago: const Duration(days: 30),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text('The feed', style: heading),
          StatefulBuilder(
            builder: (context, setState) => SwitchListTile(
              key: feedKey,
              contentPadding: EdgeInsets.zero,
              title: Text('Lose the presence feed', style: text),
              subtitle: Text(
                'As a socket dead in the background: nothing arrives; back, '
                'the statuses are asked again',
                style: small,
              ),
              value: !presence.feedUp,
              onChanged: (lose) => setState(
                () => lose ? presence.loseFeed() : presence.restoreFeed(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('You, as the server heard you', style: heading),
          const SizedBox(height: 4),
          ValueListenableBuilder<int>(
            valueListenable: presence.ownRevision,
            builder: (context, _, _) {
              final sent = presence.sentActions;
              final recent = [
                for (final action in sent.reversed.take(5))
                  action.kind?.value ?? 'cancel',
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status: ${describe(presence.ownStatus.value)}',
                    style: small,
                  ),
                  Text(
                    key: seenKey,
                    'Peers see you: ${describe(presence.seenByPeers)}',
                    style: small,
                  ),
                  Text('Heartbeats: ${presence.heartbeats}', style: small),
                  Text(
                    'Send actions: ${sent.length}'
                    '${recent.isEmpty ? '' : ' (last: ${recent.join(', ')})'}',
                    style: small,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
