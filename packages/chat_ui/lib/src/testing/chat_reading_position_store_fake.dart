import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatCenterBand;
import 'package:chat_ui/src/open/chat_reading_position.dart';

/// A [ChatReadingPositionStore] in memory: what each chat has [saved], and
/// every write asked of it.
final class ChatReadingPositionStore$Fake implements ChatReadingPositionStore {
  /// The band saved for each chat; a removed one is absent.
  final Map<String, ChatCenterBand> saved = {};

  /// Every write, in order, a failed one included.
  final List<({String chatKey, ChatCenterBand? centerBand})> writes = [];

  /// What the next writes throw, while set.
  Exception? failure;

  @override
  Future<void> write(String chatKey, ChatCenterBand? centerBand) async {
    writes.add((chatKey: chatKey, centerBand: centerBand));
    if (failure case final failure?) throw failure;
    if (centerBand == null) {
      saved.remove(chatKey);
    } else {
      saved[chatKey] = centerBand;
    }
  }
}
