/// The user's switches over sounds and haptics.
///
/// **Seam:** `CueSettings` over a fake key-value store.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/data/cue_settings.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nothing is on until the switches are read, then both are', () async {
    final settings = CueSettings();
    addTearDown(settings.dispose);
    expect(settings.switches.value, isNull);
    expect((settings.sounds, settings.haptics), (false, false));

    await settings.load(FakeKeyValueStore());

    expect(settings.switches.value, isNotNull);
    expect((settings.sounds, settings.haptics), (true, true));
  });

  test('each switch is kept on the device by itself', () async {
    final storage = FakeKeyValueStore();
    final first = CueSettings();
    addTearDown(first.dispose);
    await first.load(storage);
    expect(first.switches.value, isNotNull);
    await first.switches.value!.sounds.set(false);
    expect((first.sounds, first.haptics), (false, true));

    final next = CueSettings();
    addTearDown(next.dispose);
    await next.load(storage);

    expect((next.sounds, next.haptics), (false, true));
  });

  test('raising the phone does nothing until it is read; then it listens, and '
      'speaks once the user says so', () async {
    final storage = FakeKeyValueStore();
    final settings = CueSettings();
    addTearDown(settings.dispose);
    final told = <RaiseSwitches>[];
    settings.raise.addListener(() => told.add(settings.raise.value));
    expect(settings.raise.value, (toListen: false, toSpeak: false));

    await settings.load(storage);
    expect(settings.raise.value, (toListen: true, toSpeak: false));

    await settings.switches.value!.raiseToSpeak.set(true);
    expect(settings.raise.value, (toListen: true, toSpeak: true));
    await settings.switches.value!.raiseToListen.set(false);
    expect(settings.raise.value, (toListen: false, toSpeak: false));
    expect(told, hasLength(3));
    expect((await storage.read('cue_settings', 'raise_to_speak'))?.value, 'on');
  });

  test('an app that closes while they are read ends quietly', () async {
    final storage = _SlowStore();
    final settings = CueSettings();
    final loading = settings.load(storage);
    settings.dispose();
    storage.release.complete();

    await loading;

    expect((settings.sounds, settings.haptics), (false, false));
  });
}

final class _SlowStore implements KeyValueStore {
  final Completer<void> release = Completer();
  final KeyValueStore _inner = FakeKeyValueStore();

  @override
  Future<StoredValue?> read(String namespace, String key) async {
    await release.future;
    return _inner.read(namespace, key);
  }

  @override
  Future<void> write(String namespace, String key, StoredValue value) =>
      _inner.write(namespace, key, value);

  @override
  Future<void> remove(String namespace, String key) =>
      _inner.remove(namespace, key);
}
