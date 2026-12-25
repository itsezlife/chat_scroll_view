/// The platform family the demo host arranges its own chrome for, and what
/// each family chooses.
///
/// **Seam:** [AppPlatformPolicy] directly; pure.
library;

import 'package:chat_capabilities/chat_capabilities.dart'
    show MessageEditPolicy;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_look.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_shell/panel_shell.dart';

void main() {
  test('each platform edits sent messages by its own preset', () {
    expect(
      [
        const AppPlatformPolicy.android().messageEditPolicy,
        const AppPlatformPolicy.iOS().messageEditPolicy,
        const AppPlatformPolicy.desktop().messageEditPolicy,
        const AppPlatformPolicy.web().messageEditPolicy,
      ],
      [
        MessageEditPolicy.android,
        MessageEditPolicy.ios,
        MessageEditPolicy.desktop,
        MessageEditPolicy.web,
      ],
    );
  });

  group('the family', () {
    test('is mobile on Android and iOS, a desktop on every other system', () {
      expect(
        AppPlatformPolicy.forPlatform(TargetPlatform.android, isWeb: false),
        const AppPlatformPolicy.android(),
      );
      expect(
        AppPlatformPolicy.forPlatform(TargetPlatform.iOS, isWeb: false),
        const AppPlatformPolicy.iOS(),
      );
      for (final platform in [
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.fuchsia,
      ]) {
        expect(
          AppPlatformPolicy.forPlatform(platform, isWeb: false),
          const AppPlatformPolicy.desktop(),
          reason: '$platform',
        );
      }
    });

    test('is the web in a browser, whatever the system', () {
      for (final platform in TargetPlatform.values) {
        expect(
          AppPlatformPolicy.forPlatform(platform, isWeb: true),
          const AppPlatformPolicy.web(),
          reason: '$platform',
        );
      }
    });

    test('of the running app follows a platform override', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(
        AppPlatformPolicy.current(),
        kIsWeb
            ? const AppPlatformPolicy.web()
            : const AppPlatformPolicy.desktop(),
      );
    });
  });

  test('a phone: a bottom sheet, every edit said, removals behind Undo', () {
    for (final policy in const [
      AppPlatformPolicy.android(),
      AppPlatformPolicy.iOS(),
    ]) {
      expect(policy.bulletinTokens, isNull);
      expect(policy.packSheetArrangement, PanelArrangement.touch);
      expect(policy.asksInBoxes, isFalse);
      expect(policy.confirmsPackRemovals, isFalse);
      expect(policy.saysLibraryEdits, isTrue);
      expect(policy.saysListReplacements, isTrue);
    }
    expect(const AppPlatformPolicy.android().inkKind, ChromeInkKind.ripple);
    expect(const AppPlatformPolicy.iOS().inkKind, ChromeInkKind.highlight);
  });

  test('a desktop app: a box that asks before a removal, no edit said', () {
    const policy = AppPlatformPolicy.desktop();
    expect(policy.bulletinTokens, BulletinTokens.desktop);
    expect(policy.packSheetArrangement, PanelArrangement.pointer);
    expect(policy.asksInBoxes, isTrue);
    expect(policy.confirmsPackRemovals, isTrue);
    expect(policy.saysLibraryEdits, isFalse);
    expect(policy.saysListReplacements, isFalse);
    expect(policy.inkKind, ChromeInkKind.pointer);
  });

  test('a browser: a box that removes at once, a full list said', () {
    const policy = AppPlatformPolicy.web();
    expect(policy.bulletinTokens, BulletinTokens.desktop);
    expect(policy.packSheetArrangement, PanelArrangement.pointer);
    expect(policy.asksInBoxes, isTrue);
    expect(policy.confirmsPackRemovals, isFalse);
    expect(policy.saysLibraryEdits, isFalse);
    expect(policy.saysListReplacements, isTrue);
    expect(policy.inkKind, ChromeInkKind.pointer);
  });

  group('the message menu', () {
    test('takes the Android chrome on both phones, the pointer menu\'s '
        'elsewhere; a host may give an iPhone another', () {
      expect(
        const AppPlatformPolicy.android().messageMenuLook,
        MessageMenuLook.android,
      );
      expect(
        const AppPlatformPolicy.iOS().messageMenuLook,
        MessageMenuLook.android,
      );
      expect(
        const AppPlatformPolicy$Mobile.iOS(
          messageMenuLook: MessageMenuLook.package,
        ).messageMenuLook,
        MessageMenuLook.package,
      );
      expect(
        const AppPlatformPolicy.desktop().messageMenuLook,
        MessageMenuLook.desktop,
      );
      expect(
        const AppPlatformPolicy.web().messageMenuLook,
        MessageMenuLook.desktop,
      );
    });

    test('an iPhone\'s sheet takes the Android chrome', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final chrome = MessageMenuChrome(
        look: AppPlatformPolicy.current().messageMenuLook,
        presentation: ChatMessageMenuPresentation.sheet,
      );
      expect(chrome.isAndroidSheet, isTrue);
      expect(chrome.itemBuilder, isNotNull);
    });

    const touch = ChatSelectionPolicy.mobile();
    const mouse = ChatSelectionPolicy.desktop();

    test('follows the selection policy in an app', () {
      for (final policy in const [
        AppPlatformPolicy.android(),
        AppPlatformPolicy.iOS(),
        AppPlatformPolicy.desktop(),
      ]) {
        expect(
          policy.messageMenuPresentationFor(touch),
          ChatMessageMenuPresentation.sheet,
          reason: '$policy',
        );
        expect(
          policy.messageMenuPresentationFor(mouse),
          ChatMessageMenuPresentation.popup,
          reason: '$policy',
        );
      }
    });

    test('is a popup at the press in a browser, touched or not', () {
      const policy = AppPlatformPolicy.web();
      expect(
        policy.messageMenuPresentationFor(touch),
        ChatMessageMenuPresentation.popup,
      );
      expect(
        policy.messageMenuPresentationFor(mouse),
        ChatMessageMenuPresentation.popup,
      );
    });
  });
}
