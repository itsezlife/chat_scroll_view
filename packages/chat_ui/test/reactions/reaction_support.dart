import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeReactionSet;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
