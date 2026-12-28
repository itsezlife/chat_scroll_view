import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hiding an item changes its spoiler alone', () {
    final item = MediaItemFixtures.round(lifetime: MediaLifetime.once);
    final hidden = MessageEditItem.hiding(item, spoiler: true);
    expect(hidden.spoiler, isTrue);
    expect(hidden.lifetime, MediaLifetime.once);
    expect(MessageEditItem.hiding(hidden, spoiler: item.spoiler), item);
  });
}
