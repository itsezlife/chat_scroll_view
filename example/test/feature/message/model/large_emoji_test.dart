/// The host's facts for the emoji-only body besides the text: the user's
/// large-emoji choice, and the chat's permission and the message's media
/// that gate it.
library;

import 'package:chat_capabilities/chat_capabilities.dart'
    show Capability, DenialReason;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatEmojiPolicy;
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

const _stickersDenied = Capability.denied(DenialReason.restricted());

ChatMessage$User _message(String content, {bool hasMedia = false}) =>
    ChatMessage$User(
      id: 1,
      sender: 'alice',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      content: content,
      hasMedia: hasMedia,
    );

void main() {
  group('LargeEmojiPolicy', () {
    final emoji = _message('\u{1F44D}\u{1F680}\u{1F525}');

    test('shows the emoji of an emoji-only message when everything allows', () {
      const policy = LargeEmojiPolicy(enabled: true);

      expect(policy.emojiOnlyOf(emoji)?.items, hasLength(3));
    });

    test('keeps the markdown body for a message that is not emoji-only', () {
      const policy = LargeEmojiPolicy(enabled: true);

      expect(policy.emojiOnlyOf(_message('hello \u{1F44D}')), isNull);
    });

    test('keeps the markdown body with the setting off', () {
      const policy = LargeEmojiPolicy(enabled: false);

      expect(policy.emojiOnlyOf(emoji), isNull);
    });

    test('keeps the markdown body for a message with media or a link '
        'preview', () {
      const policy = LargeEmojiPolicy(enabled: true);

      expect(policy.emojiOnlyOf(_message('\u{1F44D}', hasMedia: true)), isNull);
    });

    test('needs the chat to allow stickers, or the user to be an admin', () {
      const closed = LargeEmojiPolicy(enabled: true, stickers: _stickersDenied);
      const admin = LargeEmojiPolicy(
        enabled: true,
        stickers: _stickersDenied,
        isAdmin: true,
      );

      expect(closed.emojiOnlyOf(emoji), isNull);
      expect(admin.emojiOnlyOf(emoji), isNotNull);
    });

    group('by platform family (04 section 4, rows 1 and 2)', () {
      const closed = LargeEmojiPolicy(enabled: true, stickers: _stickersDenied);
      final four = _message('\u{1F44D}\u{1F680}\u{1F525}\u{1F600}');

      test('Android keeps the sticker permission as a gate', () {
        expect(
          closed.emojiOnlyOf(emoji, platform: const ChatEmojiPolicy.android()),
          isNull,
        );
      });

      test('iOS and desktop do not gate on it', () {
        expect(
          closed.emojiOnlyOf(emoji, platform: const ChatEmojiPolicy.ios()),
          isNotNull,
        );
        expect(
          closed.emojiOnlyOf(emoji, platform: const ChatEmojiPolicy.desktop()),
          isNotNull,
        );
      });

      test('desktop shows at most 3 regular emoji large; the others show '
          'any number', () {
        const policy = LargeEmojiPolicy(enabled: true);

        expect(
          policy.emojiOnlyOf(emoji, platform: const ChatEmojiPolicy.desktop()),
          isNotNull,
        );
        expect(
          policy.emojiOnlyOf(four, platform: const ChatEmojiPolicy.desktop()),
          isNull,
        );
        expect(
          policy.emojiOnlyOf(four, platform: const ChatEmojiPolicy.android()),
          isNotNull,
        );
        expect(
          policy.emojiOnlyOf(four, platform: const ChatEmojiPolicy.ios()),
          isNotNull,
        );
      });

      test('the setting and media still gate every platform', () {
        const off = LargeEmojiPolicy(enabled: false);

        expect(
          off.emojiOnlyOf(emoji, platform: const ChatEmojiPolicy.desktop()),
          isNull,
        );
      });
    });

    group('the desktop cap', () {
      final six = _message('\u{1F44D}' * 6);
      const macOS = TargetPlatform.macOS;

      test('moves the boundary of the desktop family', () {
        const policy = LargeEmojiPolicy(enabled: true, desktopRegularLimit: 6);

        expect(
          policy.emojiOnlyOf(six, platform: policy.family(platform: macOS)),
          isNotNull,
        );
        expect(
          policy.emojiOnlyOf(
            _message('\u{1F44D}' * 7),
            platform: policy.family(platform: macOS),
          ),
          isNull,
        );
      });

      test('is 3 unless said otherwise', () {
        const policy = LargeEmojiPolicy(enabled: true);

        expect(
          policy.emojiOnlyOf(six, platform: policy.family(platform: macOS)),
          isNull,
        );
        expect(
          policy.emojiOnlyOf(
            _message('\u{1F44D}' * 3),
            platform: policy.family(platform: macOS),
          ),
          isNotNull,
        );
      });

      test('is ignored by the families that have no cap', () {
        const policy = LargeEmojiPolicy(enabled: true, desktopRegularLimit: 1);

        for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
          expect(
            policy.emojiOnlyOf(
              six,
              platform: policy.family(platform: platform),
            ),
            isNotNull,
            reason: '$platform',
          );
        }
      });

      test('is part of the value', () {
        expect(
          const LargeEmojiPolicy(enabled: true, desktopRegularLimit: 5),
          isNot(const LargeEmojiPolicy(enabled: true)),
        );
      });
    });

    test('a different policy is a different value', () {
      expect(
        const LargeEmojiPolicy(enabled: true),
        const LargeEmojiPolicy(enabled: true),
      );
      expect(
        const LargeEmojiPolicy(enabled: true),
        isNot(const LargeEmojiPolicy(enabled: false)),
      );
    });
  });
}
