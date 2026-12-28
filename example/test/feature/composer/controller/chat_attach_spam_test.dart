/// The attach button spammed opens one sheet.
///
/// **Seam:** [ChatAttach.open] over [TestComposer]'s groups under the app's
/// chrome.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackBinding;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/attach_surfaces_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/attach_underlay_fake.dart';
import '../../../support/chat_actions_fake.dart';
import '../../../support/test_composer.dart';
import '../../../support/test_l10n.dart';

void main() {
  testWidgets('the attach button tapped again while its sheet opens or is '
      'open opens nothing more', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    // The platform streams the app listens to here: the device's signals
    // and the media library's changes (the Gallery page's).
    for (final name in [
      'dev.mpx.device_signals',
      'dev.mpx.library',
      'dev.mpx.library/events',
    ]) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    // Where the native reader is built, the Gallery's players are made
    // (once per process) and talk to a platform player that is not here;
    // that, and only that, is not this test's failure.
    final reported = FlutterError.onError;
    FlutterError.onError = (details) {
      final exception = details.exception;
      final absent =
          details.library == 'mpx_player' ||
          (exception is MissingPluginException &&
              '$exception'.contains('dev.mpx.'));
      if (!absent) reported?.call(details);
    };
    addTearDown(() => FlutterError.onError = reported);
    final dependencies = (await tester.runAsync(TestComposer.open))!;
    addTearDown(dependencies.dispose);
    final bulletins = BulletinController(
      policy: const BulletinPolicy.android(),
    );
    addTearDown(bulletins.dispose);
    final composer = ComposerController();
    addTearDown(composer.dispose);
    addTearDown(ChatPreImeBackBinding.debugReset);
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext home;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    final attach = ChatAttach(
      dependencies: dependencies.attach,
      surfaces: AttachSurfaces$Screen(dependencies.editor),
      drops: () => null,
      composer: composer,
      l10n: () => TestL10n.en,
      bulletins: BulletinSurfaces()..register(bulletins),
      actions: ChatActions$Fake(),
      underlay: AttachUnderlay$Fake(),
    );
    final opens = [for (var i = 0; i < 4; i++) attach.open(home)];
    // The open's own async steps run in real time: wait for the sheet,
    // however long a loaded run takes, then let it settle.
    for (
      var i = 0;
      i < 100 && find.byType(AttachSheet).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(AttachSheet), findsOneWidget);
    attach.open(home).ignore();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AttachSheet), findsOneWidget);

    await tester.binding.handlePopRoute();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (final open in opens) {
      await open;
    }
  });
}
