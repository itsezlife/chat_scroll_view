import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/widget/listen_value_builder.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialization_environment.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/data/initialize_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glyph_atlas/glyph_atlas.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_shell/panel_shell.dart';

/// The panel on a bare scaffold: no chat, no composer, no backend.
///
/// It composes what the chat screen composes (`EmojiPanelPage`, the keyboard
/// replacement presentation over the shell) and nothing else, so the bare
/// scenarios measure the panel and the chat scenarios measure what the chat
/// adds around it.
final class PanelHarness {
  PanelHarness._(
    this.dependencies,
    this.presentation,
    this._shell,
    this._keyboard,
    this._ime,
    this._window,
    this._frames,
  );

  /// The dependencies the panel draws on; created and disposed with the harness.
  final Dependencies dependencies;

  /// Opens and closes the panel.
  final PanelPresentationController presentation;

  final PanelShellController _shell;
  final KeyboardReplacementStrategy _keyboard;
  final ImeInput _ime;
  final ValueNotifier<PanelWindow> _window;
  final SchedulerBakeFrameSource _frames;

  /// The height the bare panel opens at: a stored keyboard height, as a device
  /// that has shown its keyboard once has.
  static const double panelHeight = 380;

  /// Mounts the panel. [glyphCache] and [glyphArtVersion] give the emoji atlas
  /// a persistent cache; without a cache it bakes in memory, and without an
  /// art version the probe's fingerprint is the cache's.
  static Future<PanelHarness> start(
    WidgetTester tester, {
    GlyphCacheStore? glyphCache,
    GlyphArtVersionSource? glyphArtVersion,
  }) async {
    final dependencies = await $initializeDependencies(
      // The platform's parts, everything in memory, and the process left as
      // the test binding set it up.
      environment: InitializationEnvironment(
        // The build's defines, so a suite measures the arm it was built as.
        config: AppConfig.fromEnvironment(),
        ownsProcess: false,
        cacheDirectory: null,
        glyphCache: () => (cache: glyphCache, artVersion: glyphArtVersion),
        keyValueStore: FakeKeyValueStore(),
      ),
    );
    await dependencies.panel.keyboardHeights.record(
      PanelOrientation.portrait,
      panelHeight,
    );
    final view = tester.view;
    final size = view.physicalSize / view.devicePixelRatio;
    final window = ValueNotifier<PanelWindow>(
      PanelWindow(width: size.width, height: size.height),
    );
    final ime = ImeInput();
    final frames = SchedulerBakeFrameSource(view: view);
    final keyboard = KeyboardReplacementStrategy(
      ime: ime,
      heights: dependencies.panel.keyboardHeights,
      window: window,
    );
    late final PanelPresentationController presentation;
    final shell = PanelShellController(
      pages: [
        EmojiPanelPage.of(
          content: dependencies.panel.emoji,
          frames: frames,
          deferChrome: () =>
              presentation.state.value.kind is KeyboardReplacement &&
              !keyboard.keyboardIsUp,
        ),
      ],
      preferences: dependencies.panel.emoji.preferences,
    );
    presentation = PanelPresentationController(
      shell: shell,
      policy: const PanelPresentationPolicy$Mobile(),
      strategies: [keyboard],
      window: window.value,
    );
    // The same view for every build: the strategy keeps the shell mounted.
    final panel = RepaintBoundary(
      child: PanelPresentationView(controller: presentation),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
        ),
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ListenValueBuilder<PanelOccupancy>(
              listenable: presentation.occupancy,
              builder: (context, occupancy) =>
                  SizedBox(height: occupancy.bottom, child: panel),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return PanelHarness._(
      dependencies,
      presentation,
      shell,
      keyboard,
      ime,
      window,
      frames,
    );
  }

  /// Opens the panel, as a tap on its button would.
  void open() => presentation.show();

  /// Unmounts the panel, then frees what the harness made, in the reverse of
  /// the order it made it (the dependencies last).
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    presentation.dispose();
    _keyboard.dispose();
    _shell.dispose();
    _window.dispose();
    _ime.dispose();
    _frames.dispose();
    dependencies.dispose();
  }
}
