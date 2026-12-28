import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app's chat list over account sync, as a test waits for it and finds
/// its rows.
abstract final class SyncedChatList {
  /// Waits for the account's chats: the server's answers are real time.
  static Future<void> load(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Waits until [met], in real time and frames both: what comes from the
  /// server's answers comes when they do, sooner or later as the machine is
  /// busy. Fails with [what] after a time no answer takes.
  static Future<void> until(
    WidgetTester tester,
    String what,
    bool Function() met,
  ) async {
    for (var i = 0; i < 1000; i++) {
      if (met()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    fail('Never came: $what');
  }

  /// The row of the chat [id].
  static Finder row(CachedChatId id) =>
      find.byKey(ValueKey<Object>(id), skipOffstage: false);
}
