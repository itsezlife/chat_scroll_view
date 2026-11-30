/// A keyboard reading too tall for its window is not a keyboard: the slot
/// neither remembers it nor opens the panel at it, and says where the height
/// it opened at came from.
library;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:panel_presentation/panel_presentation.dart';
import 'package:panel_presentation/testing.dart';

const _slide = MotionSpec(Duration(milliseconds: 200), Curves.linear);

/// A tall phone in portrait, and its bottom safe area.
const _phone = PanelWindow(width: 440, height: 956);
const _safe = 34.0;

/// The same phone turned.
const _phoneLandscape = PanelWindow(width: 956, height: 440);

const _tuning = KeyboardReplacementTuning();

/// The fallback content height of a phone on the test platform (Android).
const _compactFallback = 200.0;

void main() {
  late RecordingDiagnostics diagnostics;
  late FakeImeInput ime;
  late ManualPanelClock clock;
  late FakeKeyValueStore kv;
  late KeyboardHeightStore heights;
  late ValueNotifier<PanelWindow> window;
  late KeyboardSlot slot;

  Future<void> create({PanelWindow at = _phone}) async {
    heights = await KeyboardHeightStore.open(kv);
    window = ValueNotifier(at);
    slot = KeyboardSlot(
      ime: ime,
      heights: heights,
      window: window,
      clock: clock,
    );
  }

  setUp(() {
    diagnostics = RecordingDiagnostics.install();
    ime = FakeImeInput();
    clock = ManualPanelClock();
    kv = FakeKeyValueStore();
  });

  tearDown(() {
    slot.dispose();
    window.dispose();
    ime.dispose();
  });

  void settled(double height) =>
      ime.report(ImeSample(height: height, safeAreaBottom: _safe));

  void openAndFinish() {
    slot.open(_slide);
    clock.advance(const Duration(seconds: 1));
    slot.advance(const Duration(seconds: 1));
  }

  double bottom() => slot.occupancy.value.bottom;

  List<ChatEvent> heightEvents() =>
      diagnostics.whereOp(PanelPresentationOp.slotHeight);

  group('a reading as tall as the window', () {
    test('is not remembered as the keyboard height', () async {
      await create();
      // A keyboard frame of nothing read as the distance from the screen's
      // top: the whole window.
      settled(_phone.height);
      expect(heights.heightFor(PanelOrientation.portrait), isNull);
    });

    test('is reported once as refused, with the ceiling', () async {
      await create();
      settled(_phone.height);
      settled(_phone.height);
      final refused = diagnostics.whereOp(PanelPresentationOp.keyboardRefused);
      expect(refused, hasLength(1));
      expect(refused.single.category, ChatEventCategory.presentation);
      expect(refused.single.level, ChatEventLevel.warning);
      expect(refused.single.fields, {
        'heightPx': (_phone.height - _safe).round(),
        'ceilingPx': (_phone.height * _tuning.keyboardCeilingShare).round(),
        'windowHeightPx': _phone.height.round(),
      });
    });

    test('stored by an earlier run, is not trusted: the panel opens at the '
        'fallback height', () async {
      // What the simulator kept: the window less its safe area.
      await KeyboardHeightStore.open(
        kv,
      ).then((store) => store.record(PanelOrientation.portrait, 922));
      await create();
      settled(0);
      openAndFinish();
      expect(bottom(), _compactFallback + _safe);
      expect(heightEvents().single.fields, {
        'heightPx': _compactFallback.round(),
        'safePx': _safe.round(),
        'source': 'fallback',
        'refusedPx': 922,
        'windowHeightPx': _phone.height.round(),
      });
    });

    test('standing under the panel, does not size it', () async {
      await create();
      settled(_phone.height);
      slot.open(_slide);
      expect(slot.state.value, KeyboardSlotState.replacing);
      settled(0);
      expect(slot.state.value, KeyboardSlotState.open);
      expect(bottom(), _compactFallback + _safe);
    });
  });

  group('a real keyboard', () {
    test('of a short landscape window is still remembered', () async {
      // A small phone turned: the keyboard and its suggestions take more
      // than half of the window.
      await create(at: const PanelWindow(width: 667, height: 375));
      ime.report(const ImeSample(height: 209));
      expect(heights.heightFor(PanelOrientation.landscape), 209);
      expect(diagnostics.whereOp(PanelPresentationOp.keyboardRefused), isEmpty);
    });

    test('opens the panel at its stored height, said so', () async {
      await create();
      settled(311 + _safe);
      openAndFinish();
      expect(bottom(), 311 + _safe);
      expect(heightEvents().single.fields, {
        'heightPx': 311,
        'safePx': _safe.round(),
        'source': 'stored',
        'windowHeightPx': _phone.height.round(),
      });
    });

    test('that is up when the panel opens sizes it, said so', () async {
      await create();
      await heights.record(PanelOrientation.portrait, 300);
      // Still rising, so not remembered yet, and taller than the stored one.
      ime.report(
        const ImeSample(height: 400, animating: true, safeAreaBottom: _safe),
      );
      slot.open(_slide);
      expect(bottom(), 400);
      expect(heightEvents().single.fields['source'], 'keyboard');
    });
  });

  group('no keyboard height known', () {
    for (final (name, sample) in [
      ('never read', null),
      ('read as zero', const ImeSample(height: 0, safeAreaBottom: _safe)),
    ]) {
      test('$name: the panel opens at the fallback height', () async {
        await create();
        if (sample != null) ime.report(sample);
        openAndFinish();
        final safe = sample?.safeAreaBottom ?? 0;
        expect(bottom(), _compactFallback + safe);
        expect(heightEvents().single.fields['source'], 'fallback');
        expect(heightEvents().single.fields.containsKey('refusedPx'), isFalse);
      });
    }

    test('a turn re-resolves the height and says so', () async {
      await create();
      openAndFinish();
      window.value = _phoneLandscape;
      expect(heightEvents(), hasLength(2));
      expect(heightEvents().last.fields['windowHeightPx'], 440);
    });

    test('a window of no size yet refuses nothing', () async {
      await create(at: const PanelWindow(width: 0, height: 0));
      settled(500);
      expect(heights.heightFor(PanelOrientation.portrait), 500 - _safe);
    });
  });
}
