import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:flutter_test/flutter_test.dart';

/// The quick reaction's settings as the app loads them, for a test's store.
abstract final class TestQuickReaction {
  /// The settings [store] holds, freed as the test ends.
  static Future<QuickReactionSetting> load(KeyValueStore store) async {
    final setting = QuickReactionSetting(
      action: await QuickReactionSetting.actionSetting.load(store),
      reaction: await QuickReactionSetting.reactionSetting.load(store),
      control: await QuickReactionSetting.controlSetting.load(store),
    );
    addTearDown(() {
      setting.action.dispose();
      setting.reaction.dispose();
      setting.control.dispose();
    });
    return setting;
  }
}
