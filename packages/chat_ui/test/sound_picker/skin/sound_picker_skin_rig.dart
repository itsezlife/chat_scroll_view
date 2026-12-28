/// A sound picker on a page of an app, for the tests of its look.
library;

import 'dart:async';

import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_style.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_surface.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_actions.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

NoticeTone toneNamed(String title, NoticeToneOrigin origin) => NoticeTone(
  id: NoticeToneId(title.toLowerCase()),
  title: title,
  origin: origin,
);

final class SoundPickerSkinRig {
  SoundPickerSkinRig(
    this.tester, {
    required this.platform,
    SoundPickerPolicy? policy,
    SoundPickerStyle? style,
    this.sounds = const NoticeSounds(),
    List<NoticeTone>? known,
  }) : style = style ?? SoundPickerStyle.of(platform),
       policy = policy ?? SoundPickerPolicy.of(platform),
       catalog = FakeToneCatalog(known: known ?? tones, rules: ToneRules.ios) {
    picker = SoundPickerController(
      scope: const SoundPickerScope.kind(ChatKind.group),
      policy: this.policy,
      catalog: catalog,
      sounds: () => sounds,
      onSave: (value) {
        saved.add(value);
        sounds = value;
      },
      onPreview: previews.add,
      clock: () => now,
    );
    actions = SoundPickerActions(
      picker: picker,
      pickFile: () {
        final pick = Completer<ToneCandidate?>();
        picks.add(pick);
        return pick.future;
      },
      onShare: shared.add,
      onNotice: notices.add,
    );
    addTearDown(picker.dispose);
    addTearDown(actions.dispose);
  }

  /// Two of the user's, one of the app's and one of the device's.
  static final List<NoticeTone> tones = [
    toneNamed('Knock', NoticeToneOrigin.account),
    toneNamed('Whistle', NoticeToneOrigin.account),
    toneNamed('Bell', NoticeToneOrigin.builtIn),
    toneNamed('Chime', NoticeToneOrigin.system),
  ];

  final WidgetTester tester;
  final SoundPlatform platform;
  final SoundPickerPolicy policy;
  final SoundPickerStyle style;
  final FakeToneCatalog catalog;
  late final SoundPickerController picker;
  late final SoundPickerActions actions;

  NoticeSounds sounds;
  Duration now = Duration.zero;
  int leaves = 0;
  final List<NoticeSounds> saved = [];
  final List<SoundPreview> previews = [];
  final List<Completer<ToneCandidate?>> picks = [];
  final List<List<NoticeTone>> shared = [];
  final List<SoundPickerNotice> notices = [];

  /// An app around [home] with what the chrome needs over its navigator.
  Future<void> pumpApp(
    Widget home, {
    Size size = const Size(360, 800),
    EdgeInsets padding = EdgeInsets.zero,
    ChromePalette palette = const ChromePalette.light(),
    TextDirection direction = TextDirection.ltr,
    ChromeStrings? strings,
    TransitionBuilder? above,
    double pixelRatio = 1,
  }) async {
    tester.view
      ..physicalSize = size * pixelRatio
      ..devicePixelRatio = pixelRatio
      ..padding = FakeViewPadding(
        top: padding.top * pixelRatio,
        bottom: padding.bottom * pixelRatio,
      );
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChromeStringsScope(
        strings: strings ?? ChromeStringsPresets.english,
        child: ChromeThemeScope.data(
          data: ChromeThemeData.fromPalette(palette),
          child: ChromeMotionScope(
            speed: ChromeMotionSpeed.normal,
            child: Builder(
              builder: (context) {
                final app = MaterialApp(
                  debugShowCheckedModeBanner: false,
                  builder: (context, child) =>
                      Directionality(textDirection: direction, child: child!),
                  home: home,
                );
                return above?.call(context, app) ?? app;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// The surface alone, filling the window.
  Future<void> pump({
    Size size = const Size(360, 800),
    EdgeInsets padding = EdgeInsets.zero,
    SoundPickerSlots slots = const SoundPickerSlots(),
    ChromePalette palette = const ChromePalette.light(),
    TextDirection direction = TextDirection.ltr,
    String? title,
    String? subtitle,
    double pixelRatio = 1,
  }) async {
    await pumpApp(
      ChromeTextRoot(
        child: Center(
          child: SoundPickerSurface(
            picker: picker,
            actions: actions,
            style: style,
            form: style.form.of(ChromeWidthClass.fromSize(size)),
            slots: slots,
            title: title,
            subtitle: subtitle,
            onLeave: () => leaves++,
          ),
        ),
      ),
      size: size,
      padding: padding,
      palette: palette,
      direction: direction,
      pixelRatio: pixelRatio,
    );
    await tester.pumpAndSettle();
  }

  Rect rectOf(String text) => tester.getRect(find.text(text));

  /// The row the words [text] are in.
  Finder row(String text) => find.byKey(
    SoundPickerSurface.rowKey(
      NoticeSound.tone(NoticeToneId(text.toLowerCase())),
    ),
  );
}
