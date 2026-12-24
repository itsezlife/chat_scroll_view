import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/widgets/example_sheet.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/chat_capabilities_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_reaction_peers.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';

/// Which reactions a chat allows, as the reactions' debug sheet switches
/// them.
enum ReactionsModeChoice {
  /// Every reaction of the set.
  all('All'),

  /// The first three of the set.
  short('3 of them'),

  /// The first twenty of the set.
  long('20 of them'),

  /// No reactions.
  none('None');

  const ReactionsModeChoice(this.label);

  /// The choice's label.
  final String label;

  /// The mode, its list taken from [order].
  ReactionsMode modeOf(List<Reaction> order) => switch (this) {
    all => const ReactionsMode.all(),
    short => ReactionsMode.list(order.take(3).toList()),
    long => ReactionsMode.list(order.take(20).toList()),
    none => const ReactionsMode.none(),
  };
}

/// The reactions' drives (debug): the chat's peers react, by hand or on
/// their own; the server refuses the user's next reaction; the chat's mode,
/// the user's limit and the custom reactions.
class ReactionDebugSheet extends StatelessWidget {
  /// The drives of the chat of [rights].
  const ReactionDebugSheet({
    required this.rights,
    required this.order,
    required this.onRefuseNext,
    this.peers,
    super.key,
  });

  /// The chat's capabilities.
  final ChatCapabilitiesHost rights;

  /// The reactions of the set, in order: the lists the modes allow are cut
  /// from it.
  final List<Reaction> order;

  /// The chat's peers; null where no demo server has any.
  final DemoReactionPeers? peers;

  /// Has the server refuse the user's next reaction.
  final VoidCallback? onRefuseNext;

  /// Key of "a peer reacts to my last message".
  static const ValueKey<String> ownKey = ValueKey('reactions-own');

  /// Key of "peers react to an older message of mine".
  static const ValueKey<String> olderKey = ValueKey('reactions-older');

  /// Key of "fill the last message".
  static const ValueKey<String> fillKey = ValueKey('reactions-fill');

  /// Key of the switch of the peers' own play.
  static const ValueKey<String> playKey = ValueKey('reactions-play');

  /// Key of "refuse the next reaction".
  static const ValueKey<String> refuseKey = ValueKey('reactions-refuse');

  /// The switch of the user's right to react.
  static const ValueKey<String> rightKey = ValueKey('reactions-right');

  /// Key of the custom reactions switch.
  static const ValueKey<String> customKey = ValueKey('reactions-custom');

  /// Key of the switch of the user's limit, 1 or [ownLimit].
  static const ValueKey<String> ownLimitKey = ValueKey('reactions-own-limit');

  /// Key of the mode choice [choice].
  static ValueKey<String> modeKey(ReactionsModeChoice choice) =>
      ValueKey('reactions-mode-${choice.name}');

  /// The raised limit of the user's reactions on one message.
  static const int ownLimit = 3;

  /// Shows the sheet over [context]'s navigator ([ExampleSheet]).
  static Future<void> show(
    BuildContext context, {
    required ChatCapabilitiesHost rights,
    required List<Reaction> order,
    required VoidCallback? onRefuseNext,
    DemoReactionPeers? peers,
  }) => ExampleSheet.show<void>(
    context,
    builder: (_) => ReactionDebugSheet(
      rights: rights,
      order: order,
      peers: peers,
      onRefuseNext: onRefuseNext,
    ),
  );

  void _update(ReactionCapabilities reactions) =>
      rights.update((value) => value.copyWith(reactions: reactions));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      ValueListenableBridge(rights.capabilities),
      peers?.running,
    ]),
    builder: (context, _) => _content(context, rights.value.reactions),
  );

  Widget _content(BuildContext context, ReactionCapabilities reactions) {
    final colors = Theme.of(context).colorScheme;
    final text = ChromeTypography.of(context).copyWith(color: colors.onSurface);
    final heading = text.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: colors.primary,
    );
    Widget button(Key key, String label, VoidCallback onPressed) =>
        OutlinedButton(
          key: key,
          onPressed: onPressed,
          child: Text(label, style: text),
        );
    Widget toggle(
      Key key,
      String label, {
      required bool value,
      required ValueChanged<bool> onChanged,
    }) => SwitchListTile(
      key: key,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: text),
      value: value,
      onChanged: onChanged,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Reactions', style: heading),
          const SizedBox(height: 8),
          if (peers case final peers?) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                button(
                  ownKey,
                  'A peer reacts to my last message',
                  peers.reactToOwn,
                ),
                button(
                  olderKey,
                  'Peers react to an older message of mine',
                  peers.reactToOlder,
                ),
                button(
                  fillKey,
                  'Fill the last message',
                  () => peers.fill(reactions.distinctReactionsMax),
                ),
                if (onRefuseNext case final refuse?)
                  button(refuseKey, 'Refuse my next reaction', refuse),
              ],
            ),
            toggle(
              playKey,
              'Peers react on their own',
              value: peers.running.value,
              onChanged: (on) => on ? peers.start() : peers.stop(),
            ),
            const SizedBox(height: 8),
          ],
          Text('The chat allows', style: heading),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final choice in ReactionsModeChoice.values)
                ChoiceChip(
                  key: modeKey(choice),
                  label: Text(choice.label, style: text),
                  selected: choice.modeOf(order) == reactions.reactionsMode,
                  onSelected: (_) => _update(
                    reactions.copyWith(reactionsMode: choice.modeOf(order)),
                  ),
                ),
            ],
          ),
          toggle(
            rightKey,
            'I may react',
            value: reactions.canReact.isAllowed,
            onChanged: (on) => _update(
              reactions.copyWith(
                canReact: on
                    ? const Capability.allowed()
                    : const Capability.denied(
                        DenialReason.reaction(ReactionDenial.notAllowed),
                      ),
              ),
            ),
          ),
          toggle(
            customKey,
            'Custom reactions',
            value: reactions.customReactions.isAllowed,
            onChanged: (on) => _update(
              reactions.copyWith(
                customReactions: on
                    ? const Capability.allowed()
                    : const Capability.denied(
                        DenialReason.reaction(ReactionDenial.customUnavailable),
                      ),
              ),
            ),
          ),
          toggle(
            ownLimitKey,
            'Up to $ownLimit of my reactions on a message',
            value: reactions.ownReactionsMax == ownLimit,
            onChanged: (on) => _update(
              reactions.copyWith(
                ownReactionsMax: on ? ownLimit : ReactionLimits.defaultOwn,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
