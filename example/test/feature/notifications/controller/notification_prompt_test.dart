import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/platform/notification_access_vm.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart';

void main() {
  late FakeTransferEnvelope envelope;
  late FakeKeyValueStore store;
  late DateTime now;
  late List<NotificationAccess> explained;
  late bool explainAnswer;

  setUp(() {
    envelope = FakeTransferEnvelope();
    store = FakeKeyValueStore();
    now = DateTime.utc(2026, 11, 29, 12);
    explained = [];
    explainAnswer = false;
  });

  NotificationPrompt prompt({bool explainsRefusals = true}) =>
      NotificationPrompt(
        access: NotificationAccessPort$Envelope(envelope),
        store: store,
        explainsRefusals: explainsRefusals,
        now: () => now,
      );

  Future<bool> explain(NotificationAccess access) async {
    explained.add(access);
    return explainAnswer;
  }

  test('granted or not required asks nothing', () async {
    for (final access in [
      TransferNotificationAccess.granted,
      TransferNotificationAccess.notRequired,
    ]) {
      envelope.access = access;
      expect((await prompt().run(explain: explain)).name, access.name);
    }
    expect(envelope.prompts, 0);
    expect(explained, isEmpty);
  });

  test('the first run asks the system, and a grant ends it', () async {
    envelope.access = TransferNotificationAccess.askable;

    expect(await prompt().run(explain: explain), NotificationAccess.granted);
    expect(envelope.prompts, 1);
    expect(explained, isEmpty);
  });

  test('runs once per prompt, however often the screen asks', () async {
    envelope.access = TransferNotificationAccess.askable;
    final once = prompt();

    await Future.wait([once.run(explain: explain), once.run(explain: explain)]);
    await once.run(explain: explain);

    expect(envelope.prompts, 1);
  });

  test(
    'a refusal explains; dismissed, it waits a day, then 3, 7 and 30',
    () async {
      envelope
        ..access = TransferNotificationAccess.askable
        ..answerToRequest = TransferNotificationAccess.askable;

      await prompt().run(explain: explain);
      expect(explained, [NotificationAccess.askable]);
      expect(envelope.prompts, 1);

      for (final days in [1, 3, 7, 30, 30]) {
        final refused = now;
        // A launch a minute too soon asks nothing.
        now = refused.add(Duration(days: days) - const Duration(minutes: 1));
        await prompt().run(explain: explain);
        final prompts = envelope.prompts;
        now = refused.add(Duration(days: days));
        await prompt().run(explain: explain);
        expect(envelope.prompts, prompts + 1, reason: 'asked after $days days');
      }
      expect(explained, hasLength(6));
    },
  );

  test('an explanation that could not show starts no wait: the next launch '
      'asks', () async {
    envelope
      ..access = TransferNotificationAccess.askable
      ..answerToRequest = TransferNotificationAccess.askable;

    final access = await prompt().run(explain: (_) async => null);
    expect(access, NotificationAccess.askable);
    expect(await store.read(NotificationPrompt.namespace, 'schedule'), isNull);

    await prompt().run(explain: explain);
    expect(explained, [NotificationAccess.askable]);
  });

  test('the explanation\'s continue asks the system again', () async {
    envelope
      ..access = TransferNotificationAccess.askable
      ..answerToRequest = TransferNotificationAccess.askable;

    final access = await prompt().run(
      explain: (access) async {
        explained.add(access);
        // The user allows it the second time.
        envelope.answerToRequest = TransferNotificationAccess.granted;
        return true;
      },
    );

    expect(envelope.prompts, 2);
    expect(access, NotificationAccess.granted);
    expect(await store.read(NotificationPrompt.namespace, 'schedule'), isNull);
  });

  test('refused for good, it explains and opens the settings', () async {
    envelope.access = TransferNotificationAccess.blocked;
    explainAnswer = true;

    await prompt().run(explain: explain);

    expect(envelope.prompts, 0);
    expect(explained, [NotificationAccess.blocked]);
    expect(envelope.settingsOpened, 1);
  });

  test('where the system asks once, a refusal explains nothing', () async {
    envelope
      ..access = TransferNotificationAccess.askable
      ..answerToRequest = TransferNotificationAccess.blocked;

    final access = await prompt(explainsRefusals: false).run(explain: explain);

    expect(access, NotificationAccess.blocked);
    expect(envelope.prompts, 1);
    expect(explained, isEmpty);
    expect(envelope.settingsOpened, 0);
  });

  test('a schedule the store cannot read asks as on a first run', () async {
    await store.write(
      NotificationPrompt.namespace,
      'schedule',
      const StoredValue('{"askAfter": "soon"}', version: 1),
    );
    envelope.access = TransferNotificationAccess.askable;

    await prompt().run(explain: explain);

    expect(envelope.prompts, 1);
  });

  group('NotificationPromptScheduleCodec', () {
    const codec = NotificationPromptScheduleCodec();

    test('round-trips', () {
      final schedule = NotificationPromptSchedule(
        askAfter: DateTime.utc(2026, 12, 2),
        step: 2,
      );
      expect(codec.decode(codec.encode(schedule)), schedule);
    });

    test('a schedule kept on devices decodes, and is written the same', () {
      const kept = '{"askAfter":1796117400000,"step":2}';

      final schedule = codec.decode(kept);

      expect(schedule.askAfter, DateTime.utc(2026, 12, 1, 9, 30));
      expect(schedule.step, 2);
      expect(codec.encode(schedule), kept);
      expect(() => codec.decode('nope'), throwsFormatException);
      expect(() => codec.decode('[]'), throwsFormatException);
    });

    test('names the field it cannot read', () {
      expect(
        () => codec.decode('{"askAfter": 1, "step": "two"}'),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('step'),
          ),
        ),
      );
    });
  });
}
