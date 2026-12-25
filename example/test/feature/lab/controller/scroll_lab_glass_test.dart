/// The lab's `glass` switch: off, every glass of the app paints flat, so an
/// A/B run measures what the glass capture costs.
///
/// **Seam:** the switch named over `lab.SET`, and the glass policy the app's
/// scopes hand to chrome below them.
library;

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

Future<Dependencies> _services(WidgetTester tester) async {
  final dependencies = (await tester.runAsync(
    () => createTestDependencies(
      config: const AppConfig(lab: LabConfig(scrollLab: true)),
    ),
  ))!;
  addTearDown(dependencies.dispose);
  return dependencies;
}

void main() {
  test('lab.SET names the glass switch "glass"', () {
    expect(ScrollLab.switchNamed('glass'), same(ScrollLab.glass));
  });

  test('lab.SET names the refraction switch "liquid"', () {
    expect(ScrollLab.switchNamed('liquid'), same(ScrollLab.liquid));
    expect(ScrollLab.liquid.value, isFalse);
  });

  testWidgets('liquid on lets the app glass refract', (tester) async {
    addTearDown(() => ScrollLab.liquid.value = false);
    final dependencies = await _services(tester);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    expect(GlassQualityScope.maybeOf(context)!.quality, GlassQuality.frosted);

    ScrollLab.liquid.value = true;
    await tester.pump();

    expect(
      GlassQualityScope.maybeOf(context)!.quality,
      GlassQuality.fullLiquid,
    );
  });

  testWidgets('glass off puts the app glass in lite mode', (tester) async {
    addTearDown(() => ScrollLab.glass.value = true);
    final dependencies = await _services(tester);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    expect(GlassQualityScope.maybeOf(context)!.liteMode, isFalse);

    ScrollLab.glass.value = false;
    await tester.pump();

    expect(GlassQualityScope.maybeOf(context)!.liteMode, isTrue);
  });
}
