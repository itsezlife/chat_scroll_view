/// The speech of this device, as the app ships it.
///
/// **Seam:** `DeviceSpeechStart`, in a folder of the test's and with no download
/// asked for.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/speech/data/device_speech_start.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show AutoDownloadPresets, NetworkClass;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_speech/mpx_speech.dart';

void main() {
  DeviceSpeech start(String? folder) => DeviceSpeechStart.platform(
    platform: SoundPlatform.desktop,
    folder: folder,
    conditions: SpeechFetchConditions.new,
    fetchesOn: const {},
    isHot: ValueNotifier(false),
    memoryWarning: ChangeNotifier(),
    candidates: () => const [],
    lastHeard: LastHeardLanguage.inMemory(),
    isKeyboardUp: () => false,
  );

  test('made, it writes nothing into its folder', () async {
    final folder = await Directory.systemTemp.createTemp('speech');
    addTearDown(() => folder.delete(recursive: true));
    final speech = start(folder.path);
    addTearDown(speech.dispose);
    await pumpEventQueue();
    expect(folder.listSync(), isEmpty);
    expect(speech.models, isNotNull);
  });

  test('without a folder for files there is none', () {
    final speech = start(null);
    expect(speech.models, isNull);
    expect(speech.live.value, isNull);
  });

  // u: on an unmetered network, m: on a metered one, r: when roaming.
  String lettersOf(Set<SpeechNetwork> networks) =>
      [for (final network in networks) network.name[0]].join();

  for (final (platform, device, missing, updates) in [
    (SoundPlatform.android, TargetPlatform.android, 'um', 'u'),
    (SoundPlatform.ios, TargetPlatform.iOS, 'umr', 'u'),
    (SoundPlatform.desktop, TargetPlatform.macOS, 'umr', 'umr'),
    (SoundPlatform.web, TargetPlatform.android, 'u', 'u'),
  ]) {
    test('on ${platform.name} models come unasked where files do', () {
      final policy = DeviceSpeechStart.policyOf(
        platform,
        fetchesOn: DeviceSpeechStart.networksOf(
          AutoDownloadPresets.forPlatform(device),
        ),
      );
      expect(lettersOf(policy.fetches.missingOn), missing);
      expect(lettersOf(policy.fetches.updatesOn), updates);
    });
  }

  test('where no files come unasked no model does', () {
    final policy = DeviceSpeechStart.policyOf(
      SoundPlatform.ios,
      fetchesOn: const {},
    );
    expect(policy.fetches.missingOn, isEmpty);
    expect(policy.fetches.identifierUpdatesOn, isEmpty);
  });

  test('the network and the power are told', () {
    for (final (network, told) in [
      (NetworkClass.none, SpeechNetwork.none),
      (NetworkClass.unmetered, SpeechNetwork.unmetered),
      (NetworkClass.metered, SpeechNetwork.metered),
      (NetworkClass.roaming, SpeechNetwork.roaming),
    ]) {
      final conditions = DeviceSpeechStart.conditionsOf(
        network,
        isSavingPower: network == NetworkClass.metered,
      );
      expect(conditions.network, told);
      expect(conditions.isSavingPower, network == NetworkClass.metered);
    }
  });

  test('the backups leave their folder out', () {
    for (final (file, rule) in [
      ('android/app/src/main/res/xml/backup_rules.xml', 'path="PLACE/"'),
      (
        'android/app/src/main/res/xml/data_extraction_rules.xml',
        'path="PLACE/"',
      ),
      ('ios/Runner/AppDelegate.swift', '"PLACE"'),
      ('macos/Runner/AppDelegate.swift', '"PLACE"'),
    ]) {
      expect(
        File(file).readAsStringSync(),
        contains(rule.replaceAll('PLACE', DeviceSpeechStart.place)),
        reason: file,
      );
    }
  });
}
