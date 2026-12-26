/// What stands where in a header panel stack, as a table: the order (rule
/// 5) and who stands in for whom (rule 6), per platform.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _K = HeaderPanelKind;

HeaderPanelRow _row(HeaderPanelKind kind, [Object? id]) => HeaderPanelRow(
  id: id ?? kind.name,
  kind: kind,
  builder: (_) => const SizedBox(),
);

List<String> _shown(HeaderPanelPolicy policy, List<HeaderPanelKind> kinds) => [
  for (final row in policy.arrange([for (final kind in kinds) _row(kind)]))
    row.kind.name,
];

void main() {
  const chat = {
    'Android': HeaderPanelPolicy.androidChat,
    'iOS': HeaderPanelPolicy.iOSChat,
    'desktop': HeaderPanelPolicy.desktop,
    'web': HeaderPanelPolicy.webApp,
  };

  group('rule 5, the order', () {
    test('of what plays and the pinned message: under it on Android, over it '
        'elsewhere', () {
      for (final MapEntry(key: name, value: policy) in chat.entries) {
        for (final playing in [_K.playing, _K.listening]) {
          expect(
            _shown(policy, [_K.pinned, playing]),
            _shown(policy, [playing, _K.pinned]),
            reason: 'the order given does not matter',
          );
          expect(
            _shown(policy, [playing, _K.pinned]),
            name == 'Android'
                ? ['pinned', playing.name]
                : [playing.name, 'pinned'],
            reason: name,
          );
        }
      }
    });

    final table = <String, (HeaderPanelPolicy, List<HeaderPanelKind>)>{
      'a chat on Android': (
        HeaderPanelPolicy.androidChat,
        [
          _K.pinned,
          _K.report,
          _K.requests,
          _K.restartTopic,
          _K.playing,
          _K.liveLocation,
          _K.bots,
          _K.hint,
          _K.translate,
        ],
      ),
      'a list on Android': (
        HeaderPanelPolicy.androidList,
        [_K.tabs, _K.notice, _K.playing, _K.liveLocation],
      ),
      'a chat on iOS': (
        HeaderPanelPolicy.iOSChat,
        [
          _K.topics,
          _K.playing,
          _K.liveLocation,
          _K.groupCall,
          _K.ad,
          _K.pinned,
          _K.fee,
          _K.translate,
        ],
      ),
      'a list on iOS': (
        HeaderPanelPolicy.iOSList,
        [_K.tabs, _K.notice, _K.playing, _K.liveLocation],
      ),
      'a desktop window': (
        HeaderPanelPolicy.desktop,
        [_K.call, _K.export, _K.playing, _K.groupCall, _K.requests, _K.pinned],
      ),
      'the web': (HeaderPanelPolicy.webApp, [_K.call, _K.playing, _K.pinned]),
    };
    for (final MapEntry(key: name, value: (policy, order)) in table.entries) {
      test('of $name', () {
        expect(_shown(policy, order.reversed.toList()), [
          for (final kind in order) kind.name,
        ]);
      });
    }

    test('is the host\'s: a kind of its own goes where it says, and one '
        'nobody placed goes last', () {
      const storage = HeaderPanelKind('storage');
      final kinds = [storage, _K.playing, _K.pinned];
      expect(_shown(HeaderPanelPolicy.androidChat, kinds), [
        'pinned',
        'playing',
        'storage',
      ]);
      expect(
        _shown(
          HeaderPanelPolicy.androidChat.withKind(storage, below: _K.pinned),
          kinds,
        ),
        ['pinned', 'storage', 'playing'],
      );
      expect(
        _shown(
          HeaderPanelPolicy.iOSChat.withKind(_K.pinned, above: _K.topics),
          [_K.playing, _K.pinned],
        ),
        ['pinned', 'playing'],
      );
    });

    test('of two rows of one kind is the one they are given in', () {
      final shown = HeaderPanelPolicy.iOSChat.arrange([
        _row(_K.ad, 'b'),
        _row(_K.ad, 'a'),
        _row(_K.playing),
      ]);
      expect(shown.map((row) => row.id), ['playing', 'b', 'a']);
    });
  });

  group('rule 6, who stands in for whom', () {
    // V-id: what is live together, what shows on Android.
    final table = <String, (List<HeaderPanelKind>, List<String>)>{
      'V-1 a call over something playing': ([_K.playing, _K.call], ['call']),
      'V-2 a call over something listened to': (
        [_K.listening, _K.call],
        ['call'],
      ),
      'V-3 something listened to over the group call': (
        [_K.groupCall, _K.listening],
        ['listening'],
      ),
      'V-4 something listened to over an import': (
        [_K.importing, _K.listening],
        ['listening'],
      ),
      'V-5 the group call over something only playing': (
        [_K.playing, _K.groupCall],
        ['groupCall'],
      ),
      'V-6 an import over the group call and something only playing': (
        [_K.playing, _K.groupCall, _K.importing],
        ['importing'],
      ),
      'V-7 a call over all of them': (
        [_K.playing, _K.groupCall, _K.importing, _K.listening, _K.call],
        ['call'],
      ),
      'V-8 the pinned message and the locations stay': (
        [_K.pinned, _K.playing, _K.call, _K.liveLocation],
        ['pinned', 'call', 'liveLocation'],
      ),
    };
    for (final MapEntry(key: name, value: (kinds, android)) in table.entries) {
      test('$name: one place on Android, a row each elsewhere', () {
        expect(_shown(HeaderPanelPolicy.androidChat, kinds), android);
        for (final other in ['iOS', 'desktop', 'web']) {
          expect(_shown(chat[other]!, kinds), hasLength(kinds.length));
        }
      });
    }

    test('is apart from the order: a place stands where its first kind '
        'does', () {
      const policy = HeaderPanelPolicy(
        order: [_K.playing, _K.pinned, _K.call],
        places: [
          [_K.call, _K.playing],
        ],
        motion: HeaderPanelMotion.android,
      );
      expect(_shown(policy, [_K.pinned, _K.call, _K.playing]), [
        'call',
        'pinned',
      ]);
    });
  });

  test('the presets by platform; the web is the web on any of them', () {
    for (final platform in TargetPlatform.values) {
      final (chat, list, motion) = switch (platform) {
        TargetPlatform.android || TargetPlatform.fuchsia => (
          HeaderPanelPolicy.androidChat,
          HeaderPanelPolicy.androidList,
          HeaderPanelMotion.android,
        ),
        TargetPlatform.iOS => (
          HeaderPanelPolicy.iOSChat,
          HeaderPanelPolicy.iOSList,
          HeaderPanelMotion.iOS,
        ),
        _ => (
          HeaderPanelPolicy.desktop,
          HeaderPanelPolicy.desktop,
          HeaderPanelMotion.desktop,
        ),
      };
      expect(HeaderPanelPolicy.chat(platform, web: false), chat);
      expect(HeaderPanelPolicy.list(platform, web: false), list);
      expect(HeaderPanelMotion.forPlatform(platform, web: false), motion);
      expect(chat.motion, motion);
      expect(list.motion, motion);
      expect(
        HeaderPanelPolicy.chat(platform, web: true),
        HeaderPanelPolicy.webApp,
      );
      expect(
        HeaderPanelMotion.forPlatform(platform, web: true),
        HeaderPanelMotion.web,
      );
    }
  });

  test('rule 8, the clocks', () {
    expect(
      [
        for (final motion in [
          HeaderPanelMotion.android,
          HeaderPanelMotion.iOS,
          HeaderPanelMotion.desktop,
          HeaderPanelMotion.web,
        ])
          motion.change.duration.inMilliseconds,
      ],
      [420, 400, 150, 250],
    );
  });
}
