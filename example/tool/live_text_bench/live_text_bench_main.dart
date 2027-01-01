/// The live text bench: the field of a recording that is written down, played
/// by a script at a real recogniser's pace, for a look beside a recording of
/// another client.
///
/// `flutter run -t tool/live_text_bench/live_text_bench_main.dart`; the row at
/// the top picks the platform, the colours and the state. With
/// `--dart-define=LIVE_TEXT_CAPTURE=<plan>` it plays its plan by itself, one
/// sixth as fast, and writes each sixtieth of a second as a picture into its
/// temporary folder, whose path it prints. A plan is
/// `<platform>-<light|dark>-<state>`, several parted by commas.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart' show ChromeStringsPresets;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import 'live_text_script.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LiveTextBench());
}

/// What the recogniser does in a scene.
enum LiveTextScene {
  /// Words are said for a quarter of a minute, then the recording is paused.
  speech,

  /// Its model arrives first.
  download,

  /// Its model waits to be asked for.
  missing,

  /// It gives up.
  failure,

  /// The last words of a take are waited for.
  lastWords,
}

/// The bench.
class LiveTextBench extends StatefulWidget {
  /// Creates it.
  const LiveTextBench({super.key});

  @override
  State<LiveTextBench> createState() => _LiveTextBenchState();
}

class _LiveTextBenchState extends State<LiveTextBench> {
  static const String _plan = String.fromEnvironment('LIVE_TEXT_CAPTURE');

  SoundPlatform _platform = SoundPlatform.android;
  bool _isDark = false;
  LiveTextScene _scene = LiveTextScene.speech;
  int _run = 0;
  final GlobalKey _page = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (_plan.isNotEmpty) unawaited(_capture());
  }

  Future<void> _capture() async {
    timeDilation = 6;
    final root = Directory('${Directory.systemTemp.path}/live_text_bench');
    if (root.existsSync()) root.deleteSync(recursive: true);
    for (final name in _plan.split(',')) {
      final [platform, colours, scene] = name.split('-');
      setState(() {
        _platform = SoundPlatform.values.byName(platform);
        _isDark = colours == 'dark';
        _scene = LiveTextScene.values.byName(scene);
        _run++;
      });
      final folder = Directory('${root.path}/$name')
        ..createSync(recursive: true);
      final length = _scene == LiveTextScene.speech
          ? LiveTextScript.length + const Duration(seconds: 3)
          : const Duration(seconds: 6);
      const step = Duration(microseconds: 16667);
      Duration? began;
      var next = Duration.zero;
      while (next < length) {
        final now = await _frame();
        began ??= now;
        if (now - began < next) {
          continue;
        }
        final boundary =
            _page.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = boundary.toImageSync(pixelRatio: 2);
        final at = ((now - began).inMicroseconds / 1000).round();
        next = now - began + step;
        // One at a time: pictures waiting to be written fill the memory.
        await _write(image, File('${folder.path}/${_padded(at)}.png'));
      }
      debugPrint('live text bench: $name in ${folder.path}');
    }
    await Future<void>.delayed(const Duration(seconds: 5));
    debugPrint('live text bench: done');
  }

  /// The next frame is drawn; its time, which is the one the motion has.
  static Future<Duration> _frame() {
    final drawn = Completer<Duration>();
    WidgetsBinding.instance
      ..addPostFrameCallback(drawn.complete)
      ..scheduleFrame();
    return drawn.future;
  }

  static String _padded(int at) => at.toString().padLeft(5, '0');

  static Future<void> _write(ui.Image image, File file) async {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    final palette = _isDark
        ? const ChromePalette.dark()
        : const ChromePalette.light();
    return ChromeStringsScope(
      strings: ChromeStringsPresets.english,
      child: ChromeThemeScope.data(
        data: ChromeThemeData.fromPalette(palette),
        child: ChromeMotionScope(
          child: ChromeInputClassScope(
            child: WidgetsApp(
              color: palette.surface,
              debugShowCheckedModeBanner: false,
              pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
                settings: settings,
                pageBuilder: (context, _, _) => builder(context),
              ),
              home: Overlay.wrap(
                child: ChromeTextRoot(
                  child: ColoredBox(
                    color: palette.surfaceRaised,
                    child: Column(
                      children: [
                        if (_plan.isEmpty) _choices(),
                        Expanded(
                          child: Center(
                            child: SizedBox(
                              width: 400,
                              height: 420,
                              child: RepaintBoundary(
                                key: _page,
                                child: Overlay(
                                  key: ValueKey((
                                    _run,
                                    _platform,
                                    _isDark,
                                    _scene,
                                  )),
                                  initialEntries: [
                                    OverlayEntry(
                                      builder: (context) => _Scene(
                                        platform: _platform,
                                        scene: _scene,
                                        palette: palette,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choices() => Builder(
    builder: (context) {
      final style = ChromeTypography.of(context).copyWith(fontSize: 14);
      Widget choice(String name, VoidCallback onTap, {bool isOn = false}) =>
          ChromeInk(
            color: style.color!.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(onTap),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                name,
                style: isOn
                    ? style.copyWith(fontWeight: FontWeight.w700)
                    : style,
              ),
            ),
          );
      return Padding(
        padding: const EdgeInsets.only(top: 32),
        child: Wrap(
          children: [
            for (final it in SoundPlatform.values)
              choice(it.name, () => _platform = it, isOn: it == _platform),
            choice('dark', () => _isDark = !_isDark, isOn: _isDark),
            for (final it in LiveTextScene.values)
              choice(it.name, () => _scene = it, isOn: it == _scene),
            choice('again', () => _run++),
          ],
        ),
      );
    },
  );
}

/// One scene over a composer with nothing else in it.
class _Scene extends StatefulWidget {
  const _Scene({
    required this.platform,
    required this.scene,
    required this.palette,
  });

  final SoundPlatform platform;
  final LiveTextScene scene;
  final ChromePalette palette;

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> with TickerProviderStateMixin {
  late final ChatRecordDesk _desk = ChatRecordDesk(
    onTake: (ownerKey, take) async => true,
  );
  late final FakeRecordSession _session = FakeRecordSession(
    rules: _desk.rules,
    sender: _desk,
    speechPolicy: RecordSpeechPolicy.of(widget.platform),
    speech: RecordSpeech(
      recogniser: FakeRecordRecogniser(),
      sink: FakeRecordTextSink(),
      accessFor: (_) => RecordSpeechAccess.besideVoice,
      languagesFor: (_) => const [
        SpokenLanguage('en'),
        SpokenLanguage('de'),
        SpokenLanguage('ru'),
      ],
    ),
  );
  late final ChatRecordController _record = ChatRecordController(
    session: _session,
    desk: _desk,
    ownerKey: 'chat',
    policy: ChatRecordPolicy.of(widget.platform),
    confirm: (question) async => true,
    onSpeechSettings: () => debugPrint('live text bench: the settings'),
    clock: () => _now,
  );
  late final ChatRecordSkin _skin = ChatRecordSkin(
    record: _record,
    vsync: this,
    style: ChatRecordStyle.android,
  );
  late final Ticker _ticker = createTicker(_onTick);

  // The time of the frames, which a capture slows down.
  Duration _now = Duration.zero;
  late final List<LiveTextStep> _steps = _stepsOf(widget.scene);

  @override
  void initState() {
    super.initState();
    unawaited(_ticker.start());
  }

  @override
  void dispose() {
    _ticker.dispose();
    _skin.dispose();
    _record.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final passed = elapsed - _now;
    _now = elapsed;
    if (_record.value.isRecording) {
      final beat = elapsed.inMicroseconds / 1e6;
      _session.record(
        passed,
        level: (math.sin(beat * 7) * math.sin(beat * 2.3)).abs(),
      );
    }
    while (_steps.isNotEmpty && _steps.first.at <= elapsed) {
      _steps.removeAt(0).does(_session);
    }
  }

  static const Duration _start = Duration(milliseconds: 500);

  List<LiveTextStep> _stepsOf(LiveTextScene scene) {
    LiveTextStep stage(int milliseconds, LiveSpeechStage stage) => (
      at: Duration(milliseconds: milliseconds),
      does: (session) =>
          session.tellSpeech((speech) => speech.copyWith(stage: stage)),
    );
    final start = (
      at: _start,
      does: (FakeRecordSession _) => _record.activate(),
    );
    LiveTextStep pause(Duration at) =>
        (at: at, does: (_) => _record.tap(RecordButton.pause));
    return [
      start,
      ...switch (scene) {
        LiveTextScene.speech => [
          for (final step in LiveTextScript.steps)
            (at: step.at + _start, does: step.does),
          pause(_start + LiveTextScript.length),
        ],
        LiveTextScene.download => [
          for (var i = 0; i <= 30; i++)
            stage(
              600 + i * 100,
              LiveSpeechStage.downloading(
                SpeechDownload(received: i * 1000000, total: 30000000),
              ),
            ),
          stage(3700, const LiveSpeechStage.loading()),
          stage(4200, const LiveSpeechStage.listening()),
        ],
        LiveTextScene.missing => [
          stage(600, const LiveSpeechStage.needsModel(SpokenLanguage('de'))),
        ],
        LiveTextScene.failure => [
          stage(
            2000,
            const LiveSpeechStage.failed(SpeechFailure.unavailable()),
          ),
        ],
        LiveTextScene.lastWords => [
          (
            at: const Duration(milliseconds: 600),
            does: (session) => session.holdsWords = true,
          ),
          for (final step in LiveTextScript.steps)
            if (step.at < const Duration(seconds: 2))
              (at: step.at + _start, does: step.does),
          pause(const Duration(seconds: 3)),
          (
            at: const Duration(milliseconds: 4200),
            does: (_) => _record.sendText(),
          ),
        ],
      },
    ];
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: widget.palette.brightness == Brightness.dark
            ? const [Color(0xFF16202C), Color(0xFF232B3E)]
            : const [Color(0xFFD5E6C8), Color(0xFF9CC7C4)],
      ),
    ),
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: Row(
          children: [
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: _skin.panel,
                builder: (context, panel, _) => switch (panel) {
                  ChatRecordPanel.recording => ChatRecordRow(skin: _skin),
                  ChatRecordPanel.preview => ChatRecordPreview(skin: _skin),
                  _ => const SizedBox(height: 44),
                },
              ),
            ),
            ChatRecordButton(
              skin: _skin,
              child: ChatRecordPressArea(
                controller: _record,
                child: const SizedBox.square(dimension: 44),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
