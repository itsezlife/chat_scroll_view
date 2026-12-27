import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the light palette takes the reference day colours', () {
    final tokens = ChatListTokens.fromPalette(const ChromePalette.light());
    expect(tokens, ChatListTokens.android);
    expect(tokens.badge, const Color(0xFF229AF0));
    expect(tokens.badgeMuted, const Color(0xFFBEC3C7));
    expect(tokens.draft, const Color(0xFFDD4B39));
  });

  test('other palettes derive from their roles', () {
    const dark = ChromePalette.dark();
    final tokens = ChatListTokens.fromPalette(dark);
    expect(tokens.background, dark.surface);
    expect(tokens.title, dark.onSurface);
    expect(tokens.badge, dark.accent);
    expect(tokens.draft, dark.destructive);
  });

  test('presence: the action blue and the green dot in a background ring', () {
    final day = ChatListTokens.android;
    expect(day.activity, const Color(0xFF298ACF));
    expect(day.onlineDot, const Color(0xFF4BCB1C));
    expect(day.onlineRing, day.background);

    const dark = ChromePalette.dark();
    final night = ChatListTokens.fromPalette(dark);
    expect(night.activity, dark.accent);
    expect(night.onlineDot, const Color(0xFF4BCB1C));
    expect(night.onlineRing, dark.surface);

    final ringed = day.copyWith(onlineRing: const Color(0xFF010203));
    expect(ringed.onlineRing, const Color(0xFF010203));
    expect(ringed, isNot(day));
  });

  test('the archive: hidden blue avatar, the pull grey then blue', () {
    final day = ChatListTokens.android;
    expect(day.archiveAvatarHidden, const Color(0xFF229AF0));
    expect(day.archivePull, const Color(0xFFC6C9CC));
    expect(day.archivePullArmed, const Color(0xFF229AF0));

    const dark = ChromePalette.dark();
    final night = ChatListTokens.fromPalette(dark);
    expect(night.archivePullArmed, dark.accent);
    expect(
      night.archivePull,
      Color.alphaBlend(
        dark.iconIdle.withValues(alpha: dark.iconIdle.a * 0.3),
        dark.surface,
      ),
    );
    // The band covers the row it reveals: opaque on every palette.
    for (final palette in const [
      ChromePalette.dark(),
      ChromePalette.highContrastLight(),
      ChromePalette.highContrastDark(),
    ]) {
      expect(ChatListTokens.fromPalette(palette).archivePull.a, 1);
    }
    expect(day.copyWith(archivePull: const Color(0xFF010203)), isNot(day));
    expect(
      ChatListTokens.lerp(day, night, 1).archivePullArmed,
      night.archivePullArmed,
    );
  });

  test('the reaction mark: red, the muted badges grey in a muted chat', () {
    final day = ChatListTokens.android;
    expect(day.reaction, const Color(0xFFEB5E5E));
    expect(day.reactionMuted, day.badgeMuted);

    final night = ChatListTokens.fromPalette(const ChromePalette.dark());
    expect(night.reaction, const Color(0xFFEB5E5E));
    expect(night.reactionMuted, night.badgeMuted);

    final red = day.copyWith(reaction: const Color(0xFF010203));
    expect(red.reaction, const Color(0xFF010203));
    expect(red, isNot(day));
    expect(
      ChatListTokens.lerp(day, red, 0.5).reaction,
      Color.lerp(day.reaction, red.reaction, 0.5),
    );
  });

  test('swipe: the day fills under a swiped row, derived at night', () {
    final day = ChatListTokens.android;
    expect(day.swipe, const Color(0xFF229AF0));
    expect(day.swipeReveal, const Color(0xFF9FAAB3));
    expect(day.swipeDelete, const Color(0xFFE56555));
    expect(day.onSwipe, const Color(0xFFFFFFFF));

    const dark = ChromePalette.dark();
    final night = ChatListTokens.fromPalette(dark);
    expect(night.swipe, dark.accent);
    expect(night.swipeDelete, dark.destructive);
    expect(night.swipeReveal, const Color(0xFF9FAAB3));
    expect(night.onSwipe, const Color(0xFFFFFFFF));
    expect(day.copyWith(swipe: night.swipe), isNot(day));
  });

  test('an id picks the same gradient pair every time', () {
    final tokens = ChatListTokens.android;
    expect(tokens.avatarOf(0), (
      const Color(0xFFFF845E),
      const Color(0xFFD45246),
    ));
    expect(tokens.avatarOf(7), tokens.avatarOf(0));
    expect(tokens.avatarOf(-3), tokens.avatarOf(3));
  });

  test('the gradients must pair up', () {
    expect(
      () => ChatListTokens.android.copyWith(avatarBottoms: const []),
      throwsArgumentError,
    );
  });

  test('copyWith replaces only the named fields; lerp meets both ends', () {
    final base = ChatListTokens.android;
    final next = base.copyWith(badge: const Color(0xFF010203));
    expect(next.badge, const Color(0xFF010203));
    expect(next.title, base.title);
    expect(next, isNot(base));
    expect(next.copyWith(badge: base.badge), base);

    final dark = ChatListTokens.fromPalette(const ChromePalette.dark());
    expect(ChatListTokens.lerp(base, dark, 0), base);
    expect(ChatListTokens.lerp(base, dark, 1), dark);
  });

  testWidgets('the theme scope supplies the group from its palette', (
    tester,
  ) async {
    late ChatListTokens seen;
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.light(),
        child: Builder(
          builder: (context) {
            seen = ChromeThemeScope.chatListOf(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(seen, ChatListTokens.android);
  });

  test('the folder tabs: the line is the shown title\'s colour unless given; '
      'in the dark the digits are cut out in the list\'s colour', () {
    expect(ChatListTokens.android.tabLine, ChatListTokens.android.tabActive);
    const line = Color(0xFF123456);
    final own = ChatListTokens.android.copyWith(tabLine: line);
    expect(own.tabLine, line);
    expect(own == ChatListTokens.android, isFalse);
    const dark = ChromePalette.dark();
    final night = ChatListTokens.fromPalette(dark);
    expect(night.onTabCounter, dark.surface);
    expect(ChatListTokens.lerp(own, night, 1), night);
  });
}
