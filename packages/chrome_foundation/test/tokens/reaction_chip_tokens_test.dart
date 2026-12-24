import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final palette in const [ChromePalette.light(), ChromePalette.dark()]) {
    test('a chosen chip differs from the others in each place, and its count '
        'from its fill (${palette.brightness.name})', () {
      final ReactionChipTokens(:incoming, :outgoing, :outside) =
          ReactionChipTokens.fromPalette(palette);

      for (final colors in [incoming, outgoing, outside]) {
        expect(colors.chosenFill, isNot(colors.fill));
        expect(colors.chosenText, isNot(colors.chosenFill));
        expect(colors.text, isNot(colors.fill));
      }
    });
  }
}
