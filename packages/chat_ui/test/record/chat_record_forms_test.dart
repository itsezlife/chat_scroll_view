/// Which look the record control takes in which window.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  test('V-08: every window of the web, by its width and by what points in '
      'it, has the web\'s look and never the desktop\'s', () {
    final forms = ChatRecordForms.of(SoundPlatform.web);
    for (final width in RecordWidthClass.values) {
      for (final input in RecordInputClass.values) {
        final style = forms.styleFor(input: input, width: width);
        expect(style, ChatRecordStyle.web, reason: '$width $input');
        expect(style, isNot(ChatRecordStyle.desktop));
        expect(
          ChatRecordPolicy.web.gesture.rulesFor(input, width),
          isA<RecordPressRules$Click>(),
          reason: '$width $input',
        );
      }
    }
  });

  test('V-08: another platform has one look, however wide its window is', () {
    for (final platform in SoundPlatform.values) {
      for (final width in RecordWidthClass.values) {
        for (final input in RecordInputClass.values) {
          expect(
            ChatRecordForms.of(platform).styleFor(input: input, width: width),
            ChatRecordStyle.of(platform),
          );
        }
      }
    }
  });

  test('a host gives each window a look of its own', () {
    const touch = ChatRecordStyle();
    const forms = ChatRecordForms(
      touch: touch,
      mouse: ChatRecordStyle.web,
      narrowTouch: ChatRecordStyle.ios,
      narrowMouse: ChatRecordStyle.android,
    );
    for (final (input, width, style) in const [
      (RecordInputClass.touch, RecordWidthClass.wide, touch),
      (RecordInputClass.touch, RecordWidthClass.narrow, ChatRecordStyle.ios),
      (RecordInputClass.mouse, RecordWidthClass.wide, ChatRecordStyle.web),
      (
        RecordInputClass.mouse,
        RecordWidthClass.narrow,
        ChatRecordStyle.android,
      ),
    ]) {
      expect(forms.styleFor(input: input, width: width), style);
    }
    const only = ChatRecordForms.all(ChatRecordStyle.ios);
    expect(only, const ChatRecordForms.all(ChatRecordStyle.ios));
    expect(only.copyWith(narrowMouse: touch), isNot(only));
    expect(
      only
          .copyWith(narrowMouse: touch)
          .styleFor(
            input: RecordInputClass.mouse,
            width: RecordWidthClass.narrow,
          ),
      touch,
    );
  });
}
