import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/src/reactions/reaction_chip_body.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show AssetProducer;

const thumb = Reaction.emoji('👍');
const heart = Reaction.emoji('❤️');
const fire = Reaction.emoji('🔥');
const custom = Reaction.custom(ContentKey.document('7'));

final reactionSet = FakeReactionSet(const [thumb, heart, fire]);

/// Who reacted, each a plain disc of a colour of its own.
Widget personDisc(
  BuildContext context,
  ReactionChipPerson person,
  double size,
) => SizedBox.square(
  key: ValueKey(person),
  dimension: size,
  child: ColoredBox(
    color: switch (person) {
      ReactionChipPerson$Me() => const Color(0xFF4FC3F7),
      ReactionChipPerson$Peer() => const Color(0xFFFFB74D),
      ReactionChipPerson$Member(:final user) => Color(
        0xFF800000 + user.value * 0x003331,
      ),
    },
  ),
);

Reactor reactor(int user, Reaction reaction, {bool mine = false}) => Reactor(
  user: UserId(user),
  reaction: reaction,
  date: DateTime.utc(2026),
  mine: mine,
);

Finder chip(Reaction reaction) => find.byKey(ReactionChips.chipKey(reaction));

/// What [reaction]'s chip paints now.
RenderReactionChipBody bodyOf(WidgetTester tester, Reaction reaction) =>
    tester.renderObject(
      find.descendant(
        of: chip(reaction),
        matching: find.byType(ReactionChipBody),
      ),
    );

/// The rolling count of [reaction]'s chip on a phone.
ChromeCounterBadge countOn(WidgetTester tester, Reaction reaction) =>
    tester.widget(
      find.descendant(
        of: chip(reaction),
        matching: find.byType(ChromeCounterBadge),
      ),
    );

/// [child] under the chrome's scopes, at the top left, at most [width] wide.
Widget reactionHost(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double width = 300,
  ChromePalette palette = const ChromePalette.light(),
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  builder: (context, child) => ChromeThemeScope(
    palette: palette,
    child: ChromeStringsScope(
      strings: ChromeStringsPresets.english,
      child: ChromeMotionScope(child: child!),
    ),
  ),
  home: Directionality(
    textDirection: direction,
    child: Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    ),
  ),
);

/// Who reacted, by their ids, on 2 January 2026 at noon.
final reactorPeople = ReactorPeople(
  nameOf: (person) => switch (person) {
    ReactionChipPerson$Me() => 'Me',
    ReactionChipPerson$Peer() => 'Peer',
    ReactionChipPerson$Member(:final user) => 'User ${user.value}',
  },
  personBuilder: personDisc,
  set: reactionSet,
  now: () => DateTime(2026, 1, 2, 12),
);

/// The person [user]'s row.
Finder reactorRow(int user) => find.text('User $user');

/// Twenty reactions, more than the picker's first rows.
final pickerReactions = [
  for (var i = 0; i < 20; i++) Reaction.emoji(String.fromCharCode(0x1F600 + i)),
];

/// The control at the end of a strip that expands.
final expandControl = find.byKey(const ValueKey('expand'));

/// Opens a message menu whose strip shows [reactions], and expands it into a
/// [ReactionPicker], the message showing [onMessage]. The packs hold [custom],
/// one of them [packSize] emoji. The strip is pulled open when [byPull], else
/// its control is pressed. With a [producer] the content comes from it, and
/// the strip's slots are [ReactionStripPicture]s;
/// a search for `x` finds the
/// nineteenth of [pickerReactions] and an emoji that is no reaction.
Future<void> openReactionPicker(
  WidgetTester tester, {
  ValueChanged<ChatMessageMenuResult?>? onResult,
  ValueChanged<ReactionDenial>? onDenied,
  List<Reaction>? reactions,
  bool flat = false,
  List<ReactionCount> onMessage = const [],
  bool customAvailable = true,
  bool settle = true,
  ChatMessageMenuPresentation presentation = ChatMessageMenuPresentation.sheet,
  TextDirection direction = TextDirection.ltr,
  Size screen = const Size(400, 800),
  Rect message = const Rect.fromLTWH(40, 200, 200, 48),
  ReactionSet? set,
  ValueListenable<double>? keyboard,
  ReactionStyle style = const ReactionStyle(),
  int packSize = 1,
  bool byPull = false,
  AssetProducer? producer,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = screen;
  addTearDown(tester.view.reset);
  final assets = ContentAssetScope.withMedia(producer: producer);
  addTearDown(assets.dispose);
  final packs = FakeCollectionSource([
    FakeCollectionSpec(
      const CollectionId.set('cats'),
      metadata: const CollectionMetadata(title: 'Cats'),
      pages: FakePages([
        [
          CollectionItem.bare(custom.key),
          for (var i = 1; i < packSize; i++)
            CollectionItem.bare(ContentKey.document('cat $i')),
        ],
      ]),
    ),
  ]);
  addTearDown(packs.dispose);
  final search = FakeSearchSource({
    'x': FakePages([
      [
        CollectionItem.bare(pickerReactions[18].key),
        const CollectionItem.bare(ContentKey.unicode('🚗')),
      ],
    ]),
  });
  addTearDown(search.dispose);
  final shown = reactions ?? pickerReactions;
  final effective = MessageReactions(onMessage);
  final menu = reactionHost(
    width: screen.width,
    direction: direction,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => unawaited(
          ChatMessageMenu.show(
            context: context,
            messageRect: message,
            tapGlobal: message.centerRight,
            presentation: presentation,
            reactions: shown,
            reactionBuilder: producer == null
                ? null
                : (context, reaction, onSelect) => GestureDetector(
                    onTap: onSelect,
                    child: SizedBox.fromSize(
                      size: style.stripOf(presentation).slot,
                      child: Center(
                        child: ReactionStripPicture(
                          reaction: reaction,
                          set: set ?? FakeReactionSet(shown),
                          extent: style.stripOf(presentation).picture,
                          decoded: style
                              .pickerOf(presentation)
                              .pictureSideOn(screen),
                        ),
                      ),
                    ),
                  ),
            stripLayout: style.stripOf(presentation),
            items: const [
              ChatMessageMenuItem(id: 'e', label: 'Edit', icon: Icons.edit),
            ],
            expandBuilder: (context, slot) => GestureDetector(
              key: const ValueKey('expand'),
              behavior: HitTestBehavior.opaque,
              onTap: slot.onExpand,
              child: slot.framed(
                color: const Color(0xFF888888),
                icon: const SizedBox.square(dimension: 24),
              ),
            ),
            pickerBuilder: (context, session) => Directionality(
              textDirection: direction,
              child: ReactionStyleScope(
                style: style,
                child: ReactionPicker(
                  session: session,
                  reactions: shown,
                  set: set ?? FakeReactionSet(shown),
                  keyboard: keyboard,
                  assets: assets,
                  flat: flat,
                  packs: packs,
                  search: search,
                  chosen: effective.own.toSet(),
                  resultOf: (reaction) => ReactionTap.of(
                    effective: effective,
                    trigger: ReactionTrigger.pick,
                    reaction: reaction,
                    mode: flat
                        ? ReactionsMode.list(shown)
                        : const ReactionsMode.all(),
                    customAvailable: customAvailable,
                  ),
                  onDenied: onDenied,
                ),
              ),
            ),
          ).then((result) => onResult?.call(result)),
        ),
        child: const Text('Open'),
      ),
    ),
  );
  await tester.pumpWidget(
    producer == null ? menu : ContentAssetProvider(scope: assets, child: menu),
  );
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  if (byPull) {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ChatMessageMenuReactions)),
    );
    await gesture.moveBy(const Offset(-kTouchSlop - 1, 0));
    await gesture.moveBy(const Offset(-110, 0));
    await tester.pump();
    await gesture.up();
  } else {
    await tester.tap(expandControl);
  }
  await tester.pump();
  if (settle) await tester.pumpAndSettle();
}
