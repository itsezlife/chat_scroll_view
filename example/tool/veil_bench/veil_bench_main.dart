/// The veil bench: what the cover of hidden media costs, scenario by scenario
/// and arm by arm, driven by itself.
///
/// Run it with `run_phone.sh`. The plan comes as the initial route, so one
/// build runs any of them:
/// `/veil?scenarios=rest,flight&arms=shipped,none&rounds=2`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/feature/app/controller/frame_rate_boost.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart' show FakeViewOnceDevice;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart' show ChromeStringsPresets;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeContentOpenedReport;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeSoundArbiter;
import 'package:mpx_player/testing.dart' show FakePlayerBackend;

import 'frame_log.dart';
import 'gallery_scene.dart';
import 'round_scene.dart';
import 'veil_arms.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FrameRateBoost.install();
  // A run that threw measured something else than it says.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    _VeilBenchState._say({'event': 'failed'});
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    debugPrint('$error\n$stack');
    _VeilBenchState._say({'event': 'failed'});
    return true;
  };
  final route = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  const defined = String.fromEnvironment('VEIL_PLAN');
  runApp(
    VeilBench(
      plan: VeilPlan.parse(Uri.parse(defined.isEmpty ? route : defined)),
    ),
  );
}

/// What is measured.
enum VeilScenario {
  /// Six hidden pictures stand on screen; every frame is drawn.
  rest,

  /// The same with nothing else asking for frames: how many it asks for.
  idle,

  /// A one-time photo leaves its row and comes back, again and again; only
  /// the frames of its ways count.
  flight,

  /// Albums with hidden pictures scroll by.
  scroll,

  /// The attach gallery's grid with ten hidden picks on screen; every frame is
  /// drawn.
  grid,

  /// The same with nothing else asking for frames.
  gridIdle,

  /// A grid with every third picture hidden scrolls by.
  gridScroll,

  /// A grid with nothing hidden scrolls by: what a cell pays for the veil it
  /// may get.
  gridBare,

  /// The camera of a round video changes, again and again: only the frames with
  /// the cover up count.
  round,

  /// The preview of ten picks, all hidden; every frame is drawn.
  preview,
}

/// Which scenarios run with which arms, how often.
final class VeilPlan {
  const VeilPlan({
    required this.scenarios,
    required this.arms,
    required this.rounds,
    required this.seconds,
  });

  factory VeilPlan.parse(Uri uri) {
    final asked = uri.queryParameters;
    List<T> read<T extends Enum>(String key, List<T> all, List<T> usual) =>
        switch (asked[key]) {
          final names? => [for (final it in names.split(',')) all.byName(it)],
          null => usual,
        };
    return VeilPlan(
      scenarios: read('scenarios', VeilScenario.values, VeilScenario.values),
      arms: read('arms', VeilArm.values, [VeilArm.former, VeilArm.shipped]),
      rounds: int.parse(asked['rounds'] ?? '2'),
      seconds: int.parse(asked['seconds'] ?? '5'),
    );
  }

  final List<VeilScenario> scenarios;
  final List<VeilArm> arms;
  final int rounds;
  final int seconds;
}

class VeilBench extends StatefulWidget {
  const VeilBench({required this.plan, super.key});

  final VeilPlan plan;

  @override
  State<VeilBench> createState() => _VeilBenchState();
}

class _VeilBenchState extends State<VeilBench>
    with SingleTickerProviderStateMixin {
  static final List<BundledPhoto> _photos = [
    BundledPhotos.harbour,
    BundledPhotos.cliff,
    BundledPhotos.meadow,
    BundledPhotos.dunes,
    BundledPhotos.lagoon,
    BundledPhotos.skyline,
  ];

  late final ContentAssetScope _assets = ContentAssetScope.withMedia(
    producer: _pipeline,
    budgets: ContentAssetPresets.unreadChatBudgets,
  );
  late final AssetPipeline _pipeline = AssetPipeline(
    fetcher: _BundleFetcher({
      for (final photo in _photos)
        photo.descriptor.mediaDescriptor!.key: photo.assetPath,
    }),
    decoders: DecoderRegistry()
      ..register(MediaKind.still, const ImageCodecDecoder()),
  );
  final MessageMediaState _state = MessageMediaState();
  final FrameLog _log = FrameLog();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _row = GlobalKey();
  GlobalKey<RoundSceneState> _scene = GlobalKey();
  final GlobalKey<NavigatorState> _navigator = GlobalKey();

  // Asks for every frame, so that what costs nothing still has frames to
  // count.
  late final Ticker _driver = createTicker((_) {
    if (_scroll.hasClients && _scrolls) {
      final far = _scroll.position.maxScrollExtent;
      final way = _clock.elapsedMicroseconds / 1e6 * 600 / math.max(far, 1) % 2;
      _scroll.jumpTo(far * (way > 1 ? 2 - way : way));
    }
  });
  final Stopwatch _clock = Stopwatch()..start();
  bool _scrolls = false;

  VeilScenario _scenario = VeilScenario.rest;
  VeilArm _arm = VeilArm.none;

  @override
  void initState() {
    super.initState();
    for (final photo in _photos) {
      _pipeline.know(photo.descriptor.mediaDescriptor!);
    }
    unawaited(_run());
  }

  @override
  void dispose() {
    _driver.dispose();
    super.dispose();
  }

  // Frames of an app that is not in front say nothing, and the phone is
  // somebody's then: the bench ends for good.
  // A desktop's window draws on beside the one in use.
  static bool get _isAway => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.resumed => false,
    AppLifecycleState.inactive =>
      defaultTargetPlatform == TargetPlatform.android,
    _ => true,
  };

  Future<void> _run() async {
    final plan = widget.plan;
    _say({'event': 'started', 'arms': plan.arms.length});
    await _wait(2500);
    for (final scenario in plan.scenarios) {
      for (var round = 0; round < plan.rounds; round++) {
        // Arms alternate, so that a phone that warms up warms for all.
        for (final arm in plan.arms) {
          if (_isAway) return _say({'event': 'away'});
          await _measure(scenario, arm, round);
        }
      }
    }
    _say({'event': 'done'});
  }

  Future<void> _measure(VeilScenario scenario, VeilArm arm, int round) async {
    if (scenario == VeilScenario.round) await RoundSceneState.openCamera();
    _scene = GlobalKey();
    setState(() {
      _scenario = scenario;
      _arm = arm;
    });
    await _wait(900);
    _log.begin();
    switch (scenario) {
      case VeilScenario.idle || VeilScenario.gridIdle:
        _log.counting = true;
        await _wait(widget.plan.seconds * 1000);
      case VeilScenario.rest ||
          VeilScenario.scroll ||
          VeilScenario.grid ||
          VeilScenario.gridScroll ||
          VeilScenario.gridBare ||
          VeilScenario.preview:
        _scrolls = switch (scenario) {
          VeilScenario.scroll ||
          VeilScenario.gridScroll ||
          VeilScenario.gridBare => true,
          _ => false,
        };
        unawaited(_driver.start());
        await _wait(300);
        _log.counting = true;
        await _wait(widget.plan.seconds * 1000);
        _log.counting = false;
        _scrolls = false;
        _driver.stop();
      case VeilScenario.round:
        final scene = _scene.currentState!;
        await scene.begin();
        _say({'look': await scene.look(), 'as': arm.name});
        unawaited(_driver.start());
        for (var i = 0; i < widget.plan.seconds * 2; i++) {
          _log.counting = true;
          await scene.change(opening: const Duration(milliseconds: 450));
          _log.counting = false;
          await _wait(500);
        }
        _driver.stop();
      case VeilScenario.flight:
        unawaited(_driver.start());
        // The first opening decodes the picture at the viewer's size.
        await _fly(counts: false);
        for (var i = 0; i < widget.plan.seconds * 2; i++) {
          await _fly(counts: true);
        }
        _driver.stop();
    }
    if (_isAway) return;
    final summary = await _log.end();
    // In lines of their own: the log cuts a line at a kilobyte.
    for (final late in _log.late) {
      _say({'late': late, 'of': scenario.name, 'arm': arm.name});
    }
    _say({'images': _log.images, 'during': scenario.name, 'by': arm.name});
    _say({
      'scenario': scenario.name,
      'arm': arm.name,
      'round': round,
      ...summary,
    });
  }

  Future<void> _fly({required bool counts}) async {
    final once = ViewOnceController(
      backend: FakePlayerBackend(),
      arbiter: FakeSoundArbiter(),
      policy: ViewOncePolicy.android,
      opened: ContentOpened(
        policy: ContentOpenedPolicy.android,
        mark: (_, _, _) async {},
        report: FakeContentOpenedReport(),
      ),
      onSpent: (_) {},
      device: FakeViewOnceDevice(),
    );
    final item = _once;
    final cell = _onceLayout.cells.single.rect;
    Rect? origin() {
      final box = _row.currentContext?.findRenderObject();
      return box is RenderBox && box.attached
          ? cell.shift(box.localToGlobal(Offset.zero))
          : null;
    }

    _log.counting = counts;
    // As an app does while a route covers the chat.
    _assets.clock.setPaused(PlaybackPauseLayer.overlayShown, paused: true);
    unawaited(
      ViewOncePictureSurface.open(
        _row.currentContext!,
        once: once,
        request: ViewOnceRequest(
          entry: ChatPlaybackEntry(
            chat: const CachedChatId('1:veil'),
            messageId: 1,
            item: item,
            isIncoming: false,
          ),
          peerName: 'Ada',
        ),
        style: ViewOnceStyle.android,
        tap: MediaViewerRequest(
          messageId: 1,
          items: [item.id],
          index: 0,
          originRect: origin()!,
          rectOf: (_) => origin(),
        ),
        chat: ChatMediaViewerContext(
          chatId: 'veil',
          state: _state,
          entriesOf: (id) => [
            ChatMediaEntry(
              messageId: id,
              item: item,
              sender: 'Ada',
              date: DateTime(2026),
            ),
          ],
        ),
        row: _parts,
      ),
    );
    await _wait(420);
    _log.counting = false;
    await _wait(280);
    _log.counting = counts;
    _assets.clock.setPaused(PlaybackPauseLayer.overlayShown, paused: false);
    once.close();
    await _wait(420);
    _log.counting = false;
    await _wait(280);
    once.dispose();
  }

  ViewOncePictureRow? _parts() {
    final rest = MediaPictureRest.of(_onceView().dataOf(_once.id));
    return rest == null
        ? null
        : ViewOncePictureRow(
            size: rest.size,
            veil: rest.veil,
            control: rest.control,
            corner: rest.corner,
          );
  }

  static Future<void> _wait(int milliseconds) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  // The runner reads these lines from the log.
  static void _say(Map<String, Object?> line) =>
      // ignore: avoid_print
      print('VEILBENCH ${json.encode(line)}');

  // --- What is on screen ---

  MessageMediaPolicy get _policy {
    const base = MessageMediaPolicy.android();
    return base.copyWith(chrome: base.chrome.copyWith(spoiler: _arm.cover));
  }

  MediaItem _photo(int index, String at, {bool spoiler = false}) => MediaItem(
    id: MediaItemId('$at.$index'),
    kind: MediaItemKind.photo,
    descriptor: _photos[index % _photos.length].descriptor,
    spoiler: spoiler,
  );

  late final MediaItem _once = MediaItem(
    id: const MediaItemId('once.0'),
    kind: MediaItemKind.photo,
    descriptor: BundledPhotos.harbour.descriptor,
    lifetime: MediaLifetime.once,
  );

  MediaLayout _layoutOf(List<MediaItem> items) => _policy.layout(
    MediaLayoutInput(
      text: MediaLayoutText(
        style: const TextStyle(),
        scaler: TextScaler.noScaling,
        strings: ChromeStringsPresets.english.media,
      ),
      items: items,
      availableWidth: MediaQuery.sizeOf(_navigator.currentContext!).width - 60,
      displaySize: MediaQuery.sizeOf(_navigator.currentContext!),
    ),
  );

  MediaLayout get _onceLayout => _layoutOf([_once]);

  MessageMediaView _onceView() => MessageMediaView(
    key: _row,
    layout: _onceLayout,
    items: [_once],
    policy: _policy,
  );

  Widget _album(String at, {required int hidden, int count = 4}) {
    final items = [
      for (var i = 0; i < count; i++)
        _photo(i + at.length, at, spoiler: i < hidden),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 52, 4),
      child: MessageMediaView(
        layout: _layoutOf(items),
        items: items,
        policy: _policy,
      ),
    );
  }

  Widget _page() => KeyedSubtree(
    key: ValueKey((_scenario, _arm)),
    child: switch (_scenario) {
      VeilScenario.rest || VeilScenario.idle => ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _album('a', hidden: 1, count: 1),
          _album('bb', hidden: 5, count: 5),
        ],
      ),
      VeilScenario.flight => ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _album('ccc', hidden: 0, count: 3),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 52, 4),
            child: _onceView(),
          ),
        ],
      ),
      VeilScenario.scroll => ListView.builder(
        controller: _scroll,
        itemCount: 40,
        itemBuilder: (_, index) =>
            _album('d' * (index % 6) + '$index', hidden: 2),
      ),
      VeilScenario.grid ||
      VeilScenario.gridIdle => GalleryScene(arm: _arm, hidden: 10),
      VeilScenario.preview => GalleryScene(
        arm: _arm,
        hidden: 10,
        isPreview: true,
      ),
      VeilScenario.gridScroll => GalleryScene(
        arm: _arm,
        hidden: 99,
        stride: 3,
        controller: _scroll,
      ),
      VeilScenario.round => RoundScene(key: _scene, arm: _arm),
      VeilScenario.gridBare => GalleryScene(
        arm: _arm,
        hidden: 0,
        controller: _scroll,
      ),
    },
  );

  @override
  Widget build(BuildContext context) => ChromeStringsScope(
    strings: ChromeStringsPresets.english,
    child: ChromeThemeScope(
      palette: const ChromePalette.light(),
      child: ContentAssetProvider(
        scope: _assets,
        child: AssetCacheProvider(
          scope: _assets.media,
          child: MessageMediaStateScope(
            state: _state,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              navigatorKey: _navigator,
              // One page, whatever route the app was started with: the platform's
              // own start route would put a second one over it.
              onGenerateInitialRoutes: (_) => [
                PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => ColoredBox(
                    color: const Color(0xFFDCE6EE),
                    child: ListenableBuilder(
                      listenable: _shown,
                      builder: (_, _) =>
                          SafeArea(child: Builder(builder: (_) => _page())),
                    ),
                  ),
                ),
              ],
              onGenerateRoute: (_) => null,
            ),
          ),
        ),
      ),
    ),
  );

  // The page rebuilds with its scenario, not with every frame of the driver.
  final ValueNotifier<(VeilScenario, VeilArm)> _shown = ValueNotifier((
    VeilScenario.rest,
    VeilArm.none,
  ));

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _shown.value = (_scenario, _arm);
  }
}

final class _BundleFetcher implements ContentFetcher {
  const _BundleFetcher(this._assets);

  final Map<MediaKey, String> _assets;

  @override
  Future<FetchedContent> fetch(FetchRequest request) async {
    final key = request.descriptor.key;
    final photos = [..._assets.values];
    final asset = switch (GalleryScene.pictureOf(key, photos.length)) {
      final index? => photos[index],
      null => _assets[key],
    };
    if (asset == null) {
      throw const FetchFailure.permanent('No such picture in the bundle.');
    }
    final bytes = await rootBundle.load(asset);
    return FetchedBytes(bytes.buffer.asUint8List());
  }

  @override
  bool needsDownload(MediaKey key) => false;
}
