import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [PresenceSourceContract] run needs to know about the server
/// behind a [PresenceSource].
final class PresenceSourceHarness {
  /// A harness over [source]. The signed-in user shares a chat with every
  /// one of [visible] and none with [stranger]; [group] is a group chat the
  /// user is in. [close], when given, releases the source after the test.
  const PresenceSourceHarness({
    required this.source,
    required this.visible,
    required this.stranger,
    required this.group,
    this.close,
  });

  /// The source under test.
  final PresenceSource source;

  /// Users the signed-in user shares a chat with; the server has a status
  /// for each.
  final Set<UserId> visible;

  /// A user the signed-in user shares no chat with.
  final UserId stranger;

  /// A group chat the user is in.
  final CachedChatId group;

  /// Releases the source after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [PresenceSource] must have, as a test suite to run
/// against an implementation.
abstract final class PresenceSourceContract {
  /// Runs the [PresenceSource] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<PresenceSourceHarness> Function() create) {
    group('PresenceSource contract', () {
      late PresenceSourceHarness harness;
      PresenceSource source() => harness.source;

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      test(
        'statuses answer the visible users and leave out a stranger',
        () async {
          final answer = await source().statuses({
            ...harness.visible,
            harness.stranger,
          });

          expect(answer.keys.toSet(), harness.visible);
        },
      );

      test('no users asked answers none', () async {
        expect(await source().statuses(const []), isEmpty);
      });

      test('a group answers its counts, online within members', () async {
        final online = await source().chatOnline(harness.group);

        expect(online.members, greaterThan(0));
        expect(online.online, lessThanOrEqualTo(online.members));
      });

      test('online and offline answer the server time', () async {
        final online = await source().setOnline(online: true);
        final offline = await source().setOnline(online: false);

        expect(offline.isBefore(online), isFalse);
      });

      test('an action and its cancel are accepted', () async {
        await source().sendAction(harness.group, SendActionKind.typing);
        await source().sendAction(harness.group, null);
      });

      test('a stopped feed hears nothing and stops twice', () async {
        var heard = 0;
        final stop = source().listen(
          onSignal: (_) => heard++,
          onLink: ({required up}) {},
        );

        stop();
        stop();
        await source().sendAction(harness.group, SendActionKind.typing);
        await Future<void>.delayed(Duration.zero);

        expect(heard, 0);
      });
    });
  }
}
