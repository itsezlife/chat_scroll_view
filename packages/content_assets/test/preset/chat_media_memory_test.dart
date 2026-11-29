import 'dart:math' as math;
import 'dart:ui';

import 'package:content_assets/content_assets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

const _mib = 1024 * 1024;

// A phone 1080 px wide: 411 dp at 2.625.
const _dpr = 2.625;

// The cells of a chat's media messages on that phone, in logical pixels,
// and the picture each shows: a single landscape, portrait and square
// photo, an album of two squares and one of four tiles.
const _landscape = Size(1280, 960);
const _portrait = Size(960, 1280);
const _square = Size(1280, 1280);

final class _Item {
  const _Item(this.cell, this.picture);
  final Size cell;
  final Size picture;
}

final class _Message {
  const _Message(this.items, this.height);
  final List<_Item> items;
  final double height;
}

const List<_Message> _shapes = [
  _Message([_Item(Size(347, 260), _landscape)], 268),
  _Message([_Item(Size(288, 384), _portrait)], 392),
  _Message([_Item(Size(347, 347), _square)], 355),
  _Message([
    _Item(Size(164, 164), _square),
    _Item(Size(164, 164), _landscape),
  ], 172),
  _Message([
    _Item(Size(164, 108), _landscape),
    _Item(Size(164, 108), _portrait),
    _Item(Size(164, 108), _landscape),
    _Item(Size(164, 108), _square),
  ], 224),
];

// The size the engine decodes [picture] at for [spec]: fitted inside it,
// never scaled up.
Size _decoded(Size picture, AssetSpec spec) {
  final scale = math.min(
    1,
    math.min(
      spec.pixelWidth / picture.width,
      spec.pixelHeight / picture.height,
    ),
  );
  return Size(
    (picture.width * scale).roundToDouble(),
    (picture.height * scale).roundToDouble(),
  );
}

AssetPreset _cellPreset(_Item item) => ContentAssetPresets.messagePicture(
  size: item.cell,
  pictureSize: item.picture,
  devicePixelRatio: _dpr,
  fit: AssetFit.cover,
);

// The rule the cells had: the photo itself, at up to 1280 px.
AssetPreset _photoPreset(_Item item) {
  final scale = math.min(1, 1280 / item.picture.longestSide);
  return AssetPreset(
    size: item.cell,
    spec: AssetSpec(
      pixelWidth: (item.picture.width * scale).round(),
      pixelHeight: (item.picture.height * scale).round(),
    ),
    profile: const AssetProfile(fit: AssetFit.cover),
  );
}

/// A chat of [count] media messages scrolled from its start to its end and
/// back, a [step] at a time through a viewport of [extent] that keeps rows
/// built [cacheExtent] beyond each edge, as the chat's viewport does.
final class _ChatRun {
  _ChatRun({
    required this.count,
    required this.budgets,
    required this.presetOf,
  }) {
    scope = AssetCacheScope(
      producer: producer,
      budgets: budgets,
      clock: PlaybackClock(ticks: ManualPlaybackTickSource()),
    );
    producer.onProduce = (attempt) {
      final decoded = _decoded(
        _pictureOf[attempt.request]!,
        attempt.request.spec,
      );
      attempt.advance(
        AssetStage.full,
        bytes: (decoded.width * decoded.height * 4).round(),
      );
    };
  }

  final int count;
  final AssetCacheBudgets budgets;
  final AssetPreset Function(_Item item) presetOf;
  // A phone's list, its rows built 250 dp past each edge (the viewport's
  // default cache extent), scrolled 40 dp at a time.
  static const double extent = 780;
  static const double cacheExtent = 250;
  static const double step = 40;
  final producer = FakeAssetProducer();
  late final AssetCacheScope scope;
  final Map<AssetRequest, Size> _pictureOf = {};
  final Map<int, List<AssetBinding>> _built = {};
  int mostUnpinned = 0;

  _Message _message(int index) => _shapes[index % _shapes.length];

  void _layOut(double offset) {
    var top = 0.0;
    for (var index = 0; index < count; index++) {
      final message = _message(index);
      final bottom = top + message.height;
      final built =
          bottom > offset - cacheExtent && top < offset + extent + cacheExtent;
      if (built && !_built.containsKey(index)) {
        _built[index] = [
          for (final (n, item) in message.items.indexed)
            _attach(MediaKey.remote('m$index-$n'), item),
        ];
      } else if (!built) {
        for (final binding in _built.remove(index) ?? const <AssetBinding>[]) {
          binding.detach();
        }
      }
      top = bottom;
    }
    mostUnpinned = math.max(
      mostUnpinned,
      scope.usage.of(AssetTier.still).unpinnedBytes,
    );
  }

  AssetBinding _attach(MediaKey key, _Item item) {
    final preset = presetOf(item);
    _pictureOf[AssetRequest(key, preset.spec)] = item.picture;
    return scope.attach(key, preset.spec, preset.profile);
  }

  double get _length {
    var length = 0.0;
    for (var index = 0; index < count; index++) {
      length += _message(index).height;
    }
    return length;
  }

  /// Scrolls start → end → start.
  void run() {
    final end = math.max(0, _length - extent);
    for (var offset = 0.0; offset < end; offset += step) {
      _layOut(offset);
    }
    for (var offset = end.toDouble(); offset >= 0; offset -= step) {
      _layOut(offset);
    }
    _layOut(0);
  }

  int get items {
    var items = 0;
    for (var index = 0; index < count; index++) {
      items += _message(index).items.length;
    }
    return items;
  }

  void dispose() {
    for (final bindings in _built.values) {
      for (final binding in bindings) {
        binding.detach();
      }
    }
    scope.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a chat picture', () {
    test('decodes no smaller than its cell and at most a quarter larger on a '
        'side, for every cell shape', () {
      for (final message in _shapes) {
        for (final item in message.items) {
          final preset = _cellPreset(item);
          final decoded = _decoded(item.picture, preset.spec);
          final cell = Size(
            (item.cell.width * _dpr).ceilToDouble(),
            (item.cell.height * _dpr).ceilToDouble(),
          );
          // Covering the cell: the picture's scale reaches the larger of the
          // cell's two ratios.
          final cover = math.max(
            cell.width / item.picture.width,
            cell.height / item.picture.height,
          );
          final scale = decoded.width / item.picture.width;

          expect(
            scale,
            greaterThanOrEqualTo(cover - 1e-3),
            reason: '${item.cell} of ${item.picture}',
          );
          expect(
            scale,
            lessThanOrEqualTo(cover * 1.25 + 1e-3),
            reason: '${item.cell} of ${item.picture}',
          );
        }
      }
    });

    test('is a still filled as its cell draws it', () {
      final preset = _cellPreset(_shapes.first.items.single);

      expect(preset.profile.fit, AssetFit.cover);
      expect(preset.profile.animate, isFalse);
      expect(preset.size, const Size(347, 260));
    });
  });

  group('the chat budgets', () {
    test('take a quarter of the memory class for stills and an eighth for '
        'animations, between floors and ceilings', () {
      final phone = ContentAssetPresets.chatBudgets(appMemoryBytes: 256 * _mib);
      final large = ContentAssetPresets.chatBudgets(
        appMemoryBytes: 1024 * _mib,
      );
      final small = ContentAssetPresets.chatBudgets(appMemoryBytes: 64 * _mib);

      expect(phone.stillBytes, 64 * _mib);
      expect(phone.animatedBytes, 32 * _mib);
      expect(large.stillBytes, 128 * _mib);
      expect(large.animatedBytes, 64 * _mib);
      expect(small.stillBytes, 24 * _mib);
      expect(small.animatedBytes, 32 * _mib);
    });

    test('are fixed where the device tells nothing (the web)', () {
      expect(
        ContentAssetPresets.chatBudgets(appMemoryBytes: null),
        ContentAssetPresets.unreadChatBudgets,
      );
    });

    test('hold a device short of memory to the floors', () {
      final low = ContentAssetPresets.chatBudgets(
        appMemoryBytes: 512 * _mib,
        lowMemory: true,
      );

      expect(low, AssetCacheBudgets.defaults);
    });
  });

  group('a long chat scrolled to its end and back', () {
    test('decodes every cell once, within the scaled budget', () {
      final run = _ChatRun(
        count: 20,
        budgets: ContentAssetPresets.chatBudgets(appMemoryBytes: 256 * _mib),
        presetOf: _cellPreset,
      );
      addTearDown(run.dispose);

      run.run();

      expect(run.items, 36);
      expect(run.producer.attempts, hasLength(run.items));
      expect(run.scope.usage.of(AssetTier.still).redecodes, 0);
      expect(run.scope.usage.of(AssetTier.still).evictions, 0);
      expect(run.mostUnpinned, lessThanOrEqualTo(64 * _mib));
    });

    test('decoded its cells again with the photo decodes and the fixed '
        'budget', () {
      final run = _ChatRun(
        count: 20,
        budgets: AssetCacheBudgets.defaults,
        presetOf: _photoPreset,
      );
      addTearDown(run.dispose);

      run.run();

      expect(
        run.scope.usage.of(AssetTier.still).redecodes,
        greaterThan(run.items ~/ 2),
      );
    });

    test('longer than the budget holds, stays within it and counts what it '
        'decodes again', () {
      final run = _ChatRun(
        count: 200,
        budgets: ContentAssetPresets.chatBudgets(appMemoryBytes: 256 * _mib),
        presetOf: _cellPreset,
      );
      addTearDown(run.dispose);

      run.run();

      final still = run.scope.usage.of(AssetTier.still);
      expect(run.mostUnpinned, lessThanOrEqualTo(64 * _mib));
      expect(still.evictions, greaterThan(0));
      expect(run.producer.attempts.length, run.items + still.redecodes);
    });
  });
}
