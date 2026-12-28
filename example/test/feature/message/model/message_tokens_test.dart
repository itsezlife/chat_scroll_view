import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a palette gets the tokens of its brightness', () {
    expect(
      MessageTokens.fromPalette(const ChromePalette.light()),
      MessageTokens.light,
    );
    expect(
      MessageTokens.fromPalette(const ChromePalette.highContrastDark()),
      MessageTokens.dark,
    );
  });

  test('lerp ends at its two values and blends between them', () {
    const a = MessageTokens.light;
    final b = MessageTokens.dark.copyWith(
      senderGap: 7,
      incoming: MessageTokens.dark.incoming.copyWith(
        fill: const Color(0xFF000000),
      ),
    );

    expect(MessageTokens.lerp(a, b, 0), a);
    expect(MessageTokens.lerp(a, b, 1), b);
    final mid = MessageTokens.lerp(a, b, 0.5);
    expect(mid.senderGap, 5);
    expect(mid.incoming.fill.r, closeTo(0.5, 1e-6));
  });

  test('the time of a bubble is its text, fainter', () {
    const tokens = MessageTokens.dark;

    expect(tokens.incoming.meta, tokens.incoming.text.withValues(alpha: 0.55));
    expect(tokens.outgoing.meta, tokens.outgoing.text.withValues(alpha: 0.78));
  });

  test('a copy with one value changed is a different value', () {
    const tokens = MessageTokens.dark;

    expect(tokens.copyWith(), tokens);
    expect(tokens.copyWith(metaGap: 9), isNot(tokens));
    expect(tokens.copyWith(senders: const [Color(0xFF000000)]), isNot(tokens));
  });
}
