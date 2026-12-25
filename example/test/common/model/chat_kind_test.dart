import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a video has a cover in the own chat and in a channel', () {
    expect(ChatDeliveryKind.values.where((kind) => kind.takesCovers), [
      ChatDeliveryKind.savedMessages,
      ChatDeliveryKind.channel,
    ]);
  });
}
