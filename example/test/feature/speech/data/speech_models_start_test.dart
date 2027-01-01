/// The models of speech the app ships with.
///
/// **Seam:** `SpeechModelsStart.platform` in a folder of the test's, with no
/// download asked for.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/speech/data/speech_models_start.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_speech/mpx_speech.dart';

void main() {
  test('lists its languages, keeps a choice, and fetches nothing', () async {
    final folder = await Directory.systemTemp.createTemp('speech');
    addTearDown(() => folder.delete(recursive: true));
    SpeechModelStore start() => SpeechModelsStart.platform(
      folder: folder.path,
      engineVersion: 10,
      conditions: SpeechFetchConditions.new,
    )!;
    Future<SpeechModelsState> listed(SpeechModels models) async {
      for (var i = 0; i < 200; i++) {
        if (models.state.value.listing != SpeechModelsListing.looking) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return models.state.value;
    }

    const russian = SpokenLanguage('ru');
    final first = start();
    final state = await listed(first);
    expect(state.listing, SpeechModelsListing.listed);
    expect(state.modelOf(russian)?.status, const SpeechModelStatus.absent());
    first.choose([russian]);
    final place = Directory('${folder.path}/${SpeechModelsStart.place}');
    for (var i = 0; i < 200 && place.listSync().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    first.dispose();
    expect(place.listSync().map((file) => file.uri.pathSegments.last), [
      'choices.json',
    ]);

    final next = start();
    addTearDown(next.dispose);
    expect((await listed(next)).chosen, [russian]);
  });

  test('without a folder for files there are none', () {
    expect(
      SpeechModelsStart.platform(
        folder: null,
        engineVersion: 10,
        conditions: SpeechFetchConditions.new,
      ),
      isNull,
    );
  });

  test('the network and the power are told', () {
    for (final (network, told) in [
      (NetworkClass.none, SpeechNetwork.none),
      (NetworkClass.unmetered, SpeechNetwork.unmetered),
      (NetworkClass.metered, SpeechNetwork.metered),
      (NetworkClass.roaming, SpeechNetwork.roaming),
    ]) {
      final conditions = SpeechModelsStart.conditionsOf(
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
        contains(rule.replaceAll('PLACE', SpeechModelsStart.place)),
        reason: file,
      );
    }
  });
}
