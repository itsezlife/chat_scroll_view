import 'package:chat_scroll_view_example/src/common/theme/app_theme.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Material theme follows the brightness of the chrome palette', () {
    ColorScheme schemeOf(ChromePalette palette) =>
        AppTheme.material(palette).colorScheme;

    expect(schemeOf(AppTheme.palette).brightness, Brightness.dark);
    expect(schemeOf(const ChromePalette.light()).brightness, Brightness.light);
  });
}
