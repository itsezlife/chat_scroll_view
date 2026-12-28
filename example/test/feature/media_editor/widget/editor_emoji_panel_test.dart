/// The chat's emoji panel for a text in the media editor: the way between it
/// and the keyboard, and what it types.
///
/// On a desktop: the popup over the button.
///
/// **Seam:** `MediaEditor` with the app's skin and [EditorTextEmoji] over the
/// app's test dependencies, a fake soft keyboard and the view's insets.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_text_emoji.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/app_editor_skin.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_emoji_panel.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_emoji_popup.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_surfaces_screen.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/testing.dart';
import 'package:panel_pages/panel_pages.dart' show EmojiPage;
import 'package:panel_shell/panel_shell.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const double _keyboardHeight = 300;
const double _safe = 34;

final class _Rig {
  _Rig._(this.tester, this.dependencies, {required this.isDesktop});

  final WidgetTester tester;
  final Dependencies dependencies;
  final bool isDesktop;
  final SoftKeyboardPort$Fake keyboard = SoftKeyboardPort$Fake();
  late final EditorTextEmoji panel = isDesktop
      ? EditorEmojiPopup(dependencies.panel)
      : EditorEmojiPanel(dependencies.panel, keyboard: keyboard);
  late final EditorContent content = EditorContent(
    dependencies: dependencies.editor,
    surfaces: EditorSurfaces$Screen(dependencies.editor),
    intake: FakeFileIntake(),
  );
  late final EditSurfaceController surface;

  static Future<_Rig> open(
    WidgetTester tester, {
    bool isDesktop = false,
  }) async {
    final safe = isDesktop ? 0.0 : _safe;
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('dev.mpx.device_signals');
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    TestL10n.speakRussian(tester);
    tester.view
      ..physicalSize = isDesktop ? const Size(1000, 760) : const Size(390, 780)
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(bottom: safe)
      ..viewPadding = FakeViewPadding(bottom: safe);
    addTearDown(tester.view.reset);
    final root = Directory.systemTemp.createTempSync('editor_emoji_');
    addTearDown(() => root.deleteSync(recursive: true));
    final photo = '${root.path}/photo.png';
    final dependencies = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFF3366CC), BlendMode.src);
      final image = await recorder.endRecording().toImage(80, 60);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File(photo).writeAsBytesSync(bytes!.buffer.asUint8List());
      return createTestDependencies();
    }))!;
    addTearDown(dependencies.dispose);
    final rig = _Rig._(tester, dependencies, isDesktop: isDesktop);
    addTearDown(rig.keyboard.dispose);
    addTearDown(rig.content.dispose);
    addTearDown(rig.panel.dispose);

    late BuildContext home;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Builder(
          builder: (context) {
            home = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    unawaited(
      MediaEditor.open(
        home,
        item: EditItem.photo(EditSource.file(photo)),
        scenario: EditScenario.attach,
        files: EditFiles.directory('${root.path}/edits'),
        encoder: FakePixelEncoder(),
        slots: EditSlots(textPanel: rig.panel),
        entityPicture: rig.content.picture,
        policy: isDesktop ? null : (_) => EditPolicy.$Android,
        skin: AppEditorSkin.of(home),
      ),
    );
    await rig.until(() => find.byType(EditSurface).evaluate().isNotEmpty);
    rig.surface = tester
        .widget<EditSurface>(find.byType(EditSurface))
        .controller;
    await rig.until(
      () => rig.surface.session.value is EditSessionState$Editing,
    );
    await rig.rest();
    rig.surface.enter(EditTool.text);
    await rig.rest();
    return rig;
  }

  EntitiesController get entities => surface.session.entities;

  EditEntity$Text get text => entities.selected! as EditEntity$Text;

  Future<void> until(bool Function() condition) async {
    for (var i = 0; !condition(); i++) {
      if (i > 500) fail('It never came.');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> rest([int turns = 60]) async {
    var left = turns;
    await until(() => left-- <= 0);
  }

  Finder button(String label) => find
      .byWidgetPredicate(
        (widget) => widget is EditorPress && widget.label == label,
      )
      .hitTestable();

  Finder get anyButton => find.byWidgetPredicate(
    (widget) =>
        widget is EditorPress &&
        (widget.label == 'Эмодзи' || widget.label == 'Клавиатура'),
  );

  PanelShellController get shell => switch (panel) {
    EditorEmojiPanel(:final shell?) => shell,
    EditorEmojiPopup(:final shell?) => shell,
    _ => throw StateError('It never opened.'),
  };

  /// Where the editor's controls stand.
  double get controls => tester.getRect(anyButton.hitTestable()).bottom;

  void inset(double height, {bool moving = false}) {
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    keyboard.move(height, animating: moving);
  }

  Future<void> keyboardUp() async {
    entities.addText();
    inset(_keyboardHeight);
    keyboard.restingHeight = _keyboardHeight;
    await rest();
  }

  /// The keyboard moves from [from] to [to]; the controls stay at [place].
  Future<void> moves(double from, double to, {required double place}) async {
    for (var i = 1; i <= 12; i++) {
      final height = from + (to - from) * i / 12;
      inset(height, moving: i < 12);
      await tester.pump(const Duration(milliseconds: 16));
      expect(controls, closeTo(place, 0.5), reason: 'keyboard at $height');
    }
    keyboard
      ..restingHeight = to
      ..stopMoving();
  }

  Future<void> tapButton(String label) => tester.tap(button(label));

  PanelPageHost get host =>
      tester.widget<EmojiPage>(find.byType(EmojiPage)).host;

  /// Closes everything and lets the glyph pages expire.
  Future<void> finish() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }
}

void main() {
  final animated = AnimatedEmojiPack.descriptors.first.key;

  testWidgets("from the keyboard to the chat's emoji and back nothing jumps", (
    tester,
  ) async {
    final rig = await _Rig.open(tester);
    await rig.keyboardUp();
    final place = rig.controls;
    expect(place, lessThanOrEqualTo(780 - _keyboardHeight));

    await rig.tapButton('Эмодзи');
    await tester.pump();
    await tester.pump();
    expect(rig.keyboard.hideCount, 1);
    expect(rig.entities.wantsKeyboard.value, isFalse);
    await rig.moves(_keyboardHeight, 0, place: place);
    await rig.rest();
    expect(rig.controls, closeTo(place, 0.5));
    expect(rig.panel.isOpen.value, isTrue);
    expect(tester.testTextInput.isVisible, isFalse);
    expectChromeText(tester, within: find.byType(PanelShell));

    await rig.tapButton('Клавиатура');
    await tester.pump();
    expect(rig.entities.wantsKeyboard.value, isTrue);
    expect(rig.panel.isOpen.value, isFalse);
    await rig.moves(0, _keyboardHeight, place: place);
    await rig.rest();
    expect(rig.controls, closeTo(place, 0.5));
    expect(rig.panel.extent.value, 0);
    expect(rig.entities.value.phase, isA<EntitiesPhase$Editing>());
    await rig.finish();
  });

  testWidgets('an emoji of the pack goes in by its key, another as it is '
      'typed; the delete key takes one away', (tester) async {
    final rig = await _Rig.open(tester);
    await rig.keyboardUp();
    await rig.tapButton('Эмодзи');
    await rig.rest();

    rig.host
      ..pick(animated, kind: SemanticKind.customEmoji)
      ..pick(const ContentKey.unicode('😀'), kind: SemanticKind.unicodeEmoji)
      ..pick(animated, kind: SemanticKind.customEmoji);
    await rig.rest();
    final sequence = AnimatedEmojiPack.of(animated)!.sequence;
    expect(rig.text.text, '$sequence😀$sequence');
    expect(
      [for (final picture in rig.text.pictures) picture.content],
      [for (var i = 0; i < 2; i++) HostContentKey(animated.encoded)],
    );

    for (var i = 0; i < 2; i++) {
      rig.shell.invokeAction(EmojiPanelPage.id, PageAction.backspaceId);
    }
    await rig.rest(5);
    expect(rig.text.text, sequence);
    expect(tester.takeException(), isNull);
    await rig.finish();
  });

  testWidgets('back closes the panel with nothing in its place, then the '
      'edit; a tap on the text brings the keyboard', (tester) async {
    final rig = await _Rig.open(tester);
    await rig.keyboardUp();
    await rig.tapButton('Эмодзи');
    await tester.pump();
    rig.inset(0);
    rig.keyboard.restingHeight = 0;
    await rig.rest();

    expect(rig.surface.back(), isTrue);
    await rig.rest();
    expect(rig.panel.isOpen.value, isFalse);
    expect(rig.panel.extent.value, 0);
    expect(rig.entities.wantsKeyboard.value, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(rig.entities.value.phase, isA<EntitiesPhase$Editing>());

    await tester.tap(find.byType(EditableText).hitTestable());
    await rig.rest(5);
    expect(rig.entities.wantsKeyboard.value, isTrue);
    await rig.finish();
  });

  testWidgets("the panel's own search takes the keyboard and gives it up "
      'with the panel; the edit goes on', (tester) async {
    final rig = await _Rig.open(tester);
    await rig.keyboardUp();
    await rig.tapButton('Эмодзи');
    await tester.pump();
    rig.inset(0);
    rig.keyboard.restingHeight = 0;
    await rig.rest();

    rig.shell.openSearch();
    await rig.rest(5);
    rig.inset(_keyboardHeight);
    rig.keyboard.restingHeight = _keyboardHeight;
    await rig.rest();
    expect(rig.panel.isOpen.value, isTrue);
    expect(rig.entities.value.phase, isA<EntitiesPhase$Editing>());
    final hidden = rig.keyboard.hideCount;

    expect(rig.surface.back(), isTrue);
    expect(rig.keyboard.hideCount, hidden + 1);
    rig.inset(0);
    await rig.rest();
    expect(rig.panel.isOpen.value, isFalse);
    expect(rig.entities.wantsKeyboard.value, isFalse);
    expect(rig.entities.value.phase, isA<EntitiesPhase$Editing>());
    expect(tester.testTextInput.isVisible, isFalse);
    await rig.finish();
  });

  testWidgets('a burst of taps on the button leaves one state, and typing '
      'done takes the panel away', (tester) async {
    final rig = await _Rig.open(tester);
    await rig.keyboardUp();
    final center = tester.getCenter(rig.button('Эмодзи'));
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(center);
    }
    await rig.rest();
    expect(rig.panel.isOpen.value, isTrue);
    expect(rig.entities.wantsKeyboard.value, isFalse);

    rig.entities
      ..editText('ab')
      ..commitEdit();
    await rig.rest();
    expect(rig.panel.isOpen.value, isFalse);
    expect(rig.entities.value.part!.entities, hasLength(1));
    expect(tester.takeException(), isNull);
    await rig.finish();
  });

  group("over a desktop's button", () {
    Future<_Rig> typing(WidgetTester tester) async {
      final rig = await _Rig.open(tester, isDesktop: true);
      rig.entities.addText();
      await rig.rest();
      return rig;
    }

    testWidgets('it is what the platform has', (tester) async {
      final dependencies = (await tester.runAsync(createTestDependencies))!;
      addTearDown(dependencies.dispose);
      final emoji = EditorSurfaces$Screen(dependencies.editor).textEmoji();
      addTearDown(emoji.dispose);
      expect(emoji, isA<EditorEmojiPopup>());
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('it floats, takes nothing of the surface, and what is typed '
        'and picked goes into the text', (tester) async {
      final rig = await typing(tester);
      final button = tester.getRect(rig.button('Эмодзи'));
      await rig.tapButton('Эмодзи');
      await rig.rest();

      final popup = tester.getRect(find.byType(PanelShell));
      expect(rig.panel.isOpen.value, isTrue);
      expect(rig.panel.extent.value, 0);
      expect(tester.getRect(rig.button('Эмодзи')), button);
      expect(popup.center.dx, closeTo(button.center.dx, 1));
      expect(popup.bottom, lessThanOrEqualTo(button.top));
      expect(popup.width, lessThan(400));
      expectChromeText(tester, within: find.byType(PanelShell));

      rig.host
        ..pick(animated, kind: SemanticKind.customEmoji)
        ..pick(const ContentKey.unicode('😀'), kind: SemanticKind.unicodeEmoji);
      await rig.rest(5);
      final sequence = AnimatedEmojiPack.of(animated)!.sequence;
      expect(rig.text.text, '$sequence😀');
      expect(rig.panel.isOpen.value, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(rig.entities.value.phase, isA<EntitiesPhase$Editing>());
      await rig.finish();
    }, variant: TargetPlatformVariant.desktop());

    testWidgets(
      'its button closes it again, a press beside it too',
      (tester) async {
        final rig = await typing(tester);
        for (final at in [
          tester.getCenter(rig.button('Эмодзи')),
          const Offset(20, 20),
        ]) {
          await rig.tapButton('Эмодзи');
          await rig.rest();
          expect(rig.panel.isOpen.value, isTrue);
          await tester.tapAt(at, kind: PointerDeviceKind.mouse);
          await rig.rest();
          expect(rig.panel.isOpen.value, isFalse);
        }
        expect(tester.takeException(), isNull);
        await rig.finish();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets('Escape goes out of the search, then of the popup; the text '
        'has the keys again', (tester) async {
      final rig = await typing(tester);
      await rig.tapButton('Эмодзи');
      await rig.rest();
      rig.shell.openSearch();
      await rig.rest();
      expect(rig.entities.wantsKeyboard.value, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await rig.rest();
      expect(rig.shell.search.value.isOpen, isFalse);
      expect(rig.panel.isOpen.value, isTrue);
      expect(rig.entities.wantsKeyboard.value, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await rig.rest();
      expect(rig.panel.isOpen.value, isFalse);
      expect(rig.entities.value.phase, isA<EntitiesPhase$Editing>());
      final field = tester.state<EditableTextState>(
        find.descendant(
          of: find.byType(EditSurface),
          matching: find.byType(EditableText),
        ),
      );
      expect(field.widget.focusNode.hasFocus, isTrue);
      await rig.finish();
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });
}
