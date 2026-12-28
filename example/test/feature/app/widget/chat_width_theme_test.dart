import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ChatWidthThemes.forWidth follows Material window size classes', () {
    expect(
      identical(ChatWidthThemes.forWidth(390), ChatWidthThemes.compact),
      isTrue,
    );
    expect(
      identical(ChatWidthThemes.forWidth(700), ChatWidthThemes.medium),
      isTrue,
    );
    expect(
      identical(ChatWidthThemes.forWidth(1200), ChatWidthThemes.expanded),
      isTrue,
    );
  });
}
