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

  /// The row of the chat [id].
  static Finder row(String id) =>
      find.byKey(ValueKey<Object>(CachedChatId(id)), skipOffstage: false);
}
