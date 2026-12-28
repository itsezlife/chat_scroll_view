import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [ContentOpenedReportContract] run needs to know about the server
/// behind a [ContentOpenedReport].
final class ContentOpenedReportHarness {
  /// A harness over [report] and its server: [delivered] answers the ids of
  /// a chat the server got, once everything the report could send was sent;
  /// [link] takes the server away and back. [close], when given, releases
  /// the report after the test.
  const ContentOpenedReportHarness({
    required this.report,
    required this.delivered,
    required this.link,
    this.close,
  });

  /// The report under test.
  final ContentOpenedReport report;

  /// The ids the server got of a chat.
  final FutureOr<Set<int>> Function(CachedChatId chat) delivered;

  /// Brings the server up or takes it down.
  final FutureOr<void> Function({required bool up}) link;

  /// Releases the report after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [ContentOpenedReport] must have, as a test suite to
/// run against an implementation.
abstract final class ContentOpenedReportContract {
  /// Runs the [ContentOpenedReport] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<ContentOpenedReportHarness> Function() create) {
    group('ContentOpenedReport contract', () {
      late ContentOpenedReportHarness harness;
      const a = CachedChatId('chat.a');
      const b = CachedChatId('chat.b');

      setUp(() async => harness = await create());
      tearDown(() async => harness.close?.call());

      test('brings the ids to the server, each in its chat', () async {
        await harness.report.opened(a, const {1, 2});
        await harness.report.opened(b, const {2});

        expect(await harness.delivered(a), {1, 2});
        expect(await harness.delivered(b), {2});
      });

      test('an id told twice changes nothing', () async {
        await harness.report.opened(a, const {1});
        await harness.report.opened(a, const {1, 3});

        expect(await harness.delivered(a), {1, 3});
      });

      test('keeps what it is told offline and sends it later', () async {
        await harness.link(up: false);
        await harness.report.opened(a, const {1});
        await harness.report.opened(a, const {2});
        expect(await harness.delivered(a), isEmpty);

        await harness.link(up: true);

        expect(await harness.delivered(a), {1, 2});
      });
    });
  }
}
