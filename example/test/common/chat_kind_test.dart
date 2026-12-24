import 'package:chat_scroll_view_example/src/common/models/chat_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a video has a cover in the own chat and in a channel', () {
    expect(ChatKind.values.where((kind) => kind.takesCovers), [
      ChatKind.savedMessages,
      ChatKind.channel,
    ]);
  });
}
