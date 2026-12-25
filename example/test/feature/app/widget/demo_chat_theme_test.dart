import 'package:chat_scroll_view_example/src/feature/app/widget/demo_chat_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DemoChatThemes.forWidth follows Material window size classes', () {
    expect(
      identical(DemoChatThemes.forWidth(390), DemoChatThemes.compact),
      isTrue,
    );
    expect(
      identical(DemoChatThemes.forWidth(700), DemoChatThemes.medium),
      isTrue,
    );
    expect(
      identical(DemoChatThemes.forWidth(1200), DemoChatThemes.expanded),
      isTrue,
    );
  });
}
