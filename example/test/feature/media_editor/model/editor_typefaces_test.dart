import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_typefaces.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show TypefaceKey;
import 'package:mpx_editor/mpx_editor.dart';

void main() {
  test('the choice is the editor\'s own, in its order', () {
    expect(EditorTypefaces.all.all.keys, EntityTypefaces.system.all.keys);
  });

  test('every platform keeps its other rules', () {
    for (final platform in EditPlatform.values) {
      final preset = EditPolicy.forEnvironment(
        EditEnvironment(
          platform: platform,
          width: EditWidthClass.narrow,
          input: EditInputClass.touch,
        ),
      );
      final entities = EditorTypefaces.apply(preset).session.entities;
      expect(
        entities,
        EntitiesPolicy.forEnvironment(
          preset.environment,
        ).copyWith(typefaces: EditorTypefaces.all),
        reason: platform.name,
      );
    }
  });

  testWidgets('the handwriting has Russian letters', (tester) async {
    final font = await tester.runAsync(
      () => rootBundle.load('assets/fonts/caveat/Caveat.ttf'),
    );
    await tester.runAsync(
      () => (FontLoader(
        EditorTypefaces.handFamily,
      )..addFont(Future.value(font))).load(),
    );
    final hand = EditorTypefaces.all.of(const TypefaceKey('hand'));
    double widthOf(String letter) {
      final painter = TextPainter(
        text: TextSpan(
          text: letter,
          style: TextStyle(
            fontFamily: hand.families.single,
            fontWeight: hand.weight,
            fontSize: 100,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // A letter the font lacks is drawn by the test's own font, a square of
    // the text's size.
    expect(widthOf('中'), 100);
    const letters = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюяАЯәғқңөұүһіўєї';
    for (final letter in letters.split('')) {
      expect(widthOf(letter), isNot(100), reason: letter);
    }
  });
}
