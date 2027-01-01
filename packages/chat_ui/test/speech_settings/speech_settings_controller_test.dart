/// What the speech settings show and what a press does to the models.
///
/// **Seam:** `SpeechSettingsController` over `mpx_core`'s `FakeSpeechModels`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

const _en = SpokenLanguage('en');
const _de = SpokenLanguage('de');
const _uz = SpokenLanguage('uz');

final class _Rig {
  _Rig({
    SpeechSettingsPolicy policy = const SpeechSettingsPolicy(),
    SpeechPlaceSetting? place,
    ValueListenable<bool>? liveText,
    List<SpokenLanguage> preferred = const [],
    SpeechModelsState state = FakeSpeechModels.sample,
  }) : models = FakeSpeechModels(state: state) {
    settings = SpeechSettingsController(
      models: models,
      policy: policy,
      place: place,
      liveText: liveText == null
          ? null
          : SpeechSwitchSetting(value: liveText, onChanged: liveTexts.add),
      preferred: preferred,
      clock: () => now,
    );
    addTearDown(settings.dispose);
  }

  final FakeSpeechModels models;
  late final SpeechSettingsController settings;
  final List<bool> liveTexts = [];
  Duration now = Duration.zero;

  SpeechSettingsState get state => settings.state.value;

  SpeechLanguageRow row(SpokenLanguage language) =>
      state.languages.firstWhere((row) => row.language == language);

  /// A press long after the one before.
  void later(VoidCallback press) {
    now += const Duration(seconds: 5);
    press();
  }

  /// [status] as the model of every language, with [update].
  void put(SpeechModelStatus status, {SpeechModelUpdate? update}) =>
      models.shown = models.state.value.copyWith(
        models: [
          for (final model in models.state.value.models)
            model.copyWith(status: status, update: () => update),
        ],
      );

  void choose(List<SpokenLanguage> chosen) =>
      models.shown = models.state.value.copyWith(chosen: chosen);
}

SpeechDownload _bytes(int received, [int total = 1000]) =>
    SpeechDownload(received: received, total: total);

void main() {
  group('a row by the state of its model', () {
    const ready = SpeechModelStatus.ready();
    const absent = SpeechModelStatus.absent();
    const failed = SpeechModelStatus.absent(hasFailed: true);
    SpeechModelUpdate newer(SpeechModelStatus status) =>
        SpeechModelUpdate(size: 1200, status: status);

    final cases =
        <
          ({
            String name,
            SpeechModelStatus status,
            SpeechModelUpdate? update,
            SpeechLanguageStatus shows,
            SpeechLanguageAction? offers,
            bool isHere,
            bool isDeletable,
          })
        >[
          (
            name: 'not here',
            status: absent,
            update: null,
            shows: const SpeechLanguageStatus.absent(1000),
            offers: SpeechLanguageAction.download,
            isHere: false,
            isDeletable: false,
          ),
          (
            name: 'did not arrive',
            status: failed,
            update: null,
            shows: const SpeechLanguageStatus.failed(1000),
            offers: SpeechLanguageAction.retry,
            isHere: false,
            isDeletable: false,
          ),
          (
            name: 'asked for, nothing yet',
            status: SpeechModelStatus.downloading(_bytes(0)),
            update: null,
            shows: const SpeechLanguageStatus.waiting(1000),
            offers: SpeechLanguageAction.pause,
            isHere: false,
            isDeletable: false,
          ),
          (
            name: 'on its way',
            status: SpeechModelStatus.downloading(_bytes(400)),
            update: null,
            shows: SpeechLanguageStatus.downloading(_bytes(400)),
            offers: SpeechLanguageAction.pause,
            isHere: false,
            isDeletable: false,
          ),
          (
            name: 'paused',
            status: SpeechModelStatus.paused(_bytes(400)),
            update: null,
            shows: SpeechLanguageStatus.paused(_bytes(400)),
            offers: SpeechLanguageAction.resume,
            isHere: false,
            isDeletable: true,
          ),
          (
            name: 'arrived, being unpacked',
            status: SpeechModelStatus.downloading(_bytes(1000)),
            update: null,
            shows: const SpeechLanguageStatus.unpacking(),
            offers: null,
            isHere: false,
            isDeletable: false,
          ),
          (
            name: 'here',
            status: ready,
            update: null,
            shows: const SpeechLanguageStatus.ready(),
            offers: null,
            isHere: true,
            isDeletable: true,
          ),
          (
            name: 'here, a newer one is there',
            status: ready,
            update: newer(absent),
            shows: const SpeechLanguageStatus.outdated(1200),
            offers: SpeechLanguageAction.update,
            isHere: true,
            isDeletable: true,
          ),
          (
            name: 'here, the newer one on its way',
            status: ready,
            update: newer(SpeechModelStatus.downloading(_bytes(300, 1200))),
            shows: SpeechLanguageStatus.downloading(_bytes(300, 1200)),
            offers: SpeechLanguageAction.pause,
            isHere: true,
            isDeletable: true,
          ),
          (
            name: 'here, the newer one paused',
            status: ready,
            update: newer(SpeechModelStatus.paused(_bytes(300, 1200))),
            shows: SpeechLanguageStatus.paused(_bytes(300, 1200)),
            offers: SpeechLanguageAction.resume,
            isHere: true,
            isDeletable: true,
          ),
          (
            name: 'here, the newer one did not arrive',
            status: ready,
            update: newer(failed),
            shows: const SpeechLanguageStatus.failed(1200),
            offers: SpeechLanguageAction.retry,
            isHere: true,
            isDeletable: true,
          ),
        ];
    for (final c in cases) {
      test(c.name, () {
        final rig = _Rig()..put(c.status, update: c.update);
        final row = rig.row(_en);
        expect(row.status, c.shows);
        expect(row.action, c.offers);
        expect(row.isHere, c.isHere);
        expect(row.isDeletable, c.isDeletable);
      });
    }

    test('without pausing or deleting one where the policy has neither', () {
      final rig = _Rig(
        policy: const SpeechSettingsPolicy(
          pausesDownloads: false,
          deletesOne: false,
        ),
      )..put(SpeechModelStatus.downloading(_bytes(400)));
      expect(rig.row(_en).action, isNull);
      rig.put(const SpeechModelStatus.ready());
      expect(rig.row(_en).isDeletable, isFalse);
    });
  });

  group('a tap on a language', () {
    // What is chosen before, whether the model is here, what is chosen after,
    // and whether it is fetched.
    for (final (before, isHere, after, isFetched) in [
      (const <SpokenLanguage>[], true, const [_en], false),
      (const <SpokenLanguage>[], false, const [_en], true),
      (const [_uz], true, const [_uz, _en], false),
      (const [_uz], false, const [_uz, _en], true),
      (const [_uz, _en], true, const [_uz], false),
      (const [_uz, _en], false, const [_uz], false),
      (const [_en], true, const <SpokenLanguage>[], false),
      (const [_en], false, const <SpokenLanguage>[], false),
    ]) {
      test('$before, ${isHere ? 'here' : 'not here'}', () {
        final rig = _Rig()..choose(before);
        if (isHere) rig.put(const SpeechModelStatus.ready());
        rig.settings.press(_en);
        expect(rig.models.state.value.chosen, after);
        expect(
          rig.models.state.value.modelOf(_en)!.status
              is SpeechModelStatus$Downloading,
          isFetched,
        );
        expect(rig.state.detectsLanguage, after.isEmpty);
      });
    }

    test('goes on with a paused one', () {
      final rig = _Rig()..put(SpeechModelStatus.paused(_bytes(400)));
      rig.settings.press(_en);
      expect(
        rig.row(_en).status,
        SpeechLanguageStatus.downloading(_bytes(400)),
      );
    });

    test('does not fetch the newer file of one that is here', () {
      final rig = _Rig()
        ..put(
          const SpeechModelStatus.ready(),
          update: const SpeechModelUpdate(size: 1200),
        );
      rig.settings.press(_en);
      expect(rig.row(_en).status, const SpeechLanguageStatus.outdated(1200));
      expect(rig.row(_en).isChosen, isTrue);
    });

    test('only fetches what is not here where the policy says so', () {
      final rig = _Rig(
        policy: const SpeechSettingsPolicy(choosesAbsent: false),
      );
      rig.settings.press(_en);
      expect(rig.models.state.value.chosen, isEmpty);
      expect(rig.row(_en).status, const SpeechLanguageStatus.waiting(1000));
    });
  });

  test('detecting the language again forgets the chosen ones', () {
    final rig = _Rig()..choose([_en, _uz]);
    expect(rig.state.detectsLanguage, isFalse);
    rig.settings.detectLanguage();
    expect(rig.state.detectsLanguage, isTrue);
    expect(rig.state.languages.any((row) => row.isChosen), isFalse);
  });

  group('a burst of presses', () {
    test('on the control of a row is one', () {
      final rig = _Rig();
      for (var i = 0; i < 6; i++) {
        rig.settings.act(_en);
      }
      // Without the guard the second would pause what the first began.
      expect(rig.row(_en).status, const SpeechLanguageStatus.waiting(1000));
      rig.later(() => rig.settings.act(_en));
      expect(rig.row(_en).action, SpeechLanguageAction.resume);
    });

    test('on a row is one', () {
      final rig = _Rig()..put(const SpeechModelStatus.ready());
      for (var i = 0; i < 6; i++) {
        rig.settings.press(_en);
      }
      expect(rig.models.state.value.chosen, [_en]);
    });

    test('on one row and then another is two', () {
      final rig = _Rig()..put(const SpeechModelStatus.ready());
      rig.settings
        ..press(_en)
        ..press(_uz);
      expect(rig.models.state.value.chosen, [_en, _uz]);
    });
  });

  group('deleting', () {
    test('one names the languages of its file', () {
      final rig = _Rig()..put(const SpeechModelStatus.ready());
      expect(
        rig.settings.deletionOf(_en),
        const SpeechDeletion.language(_en, others: [_de]),
      );
      expect(rig.settings.deletionOf(_uz), const SpeechDeletion.language(_uz));
    });

    test('one that is not here is none', () {
      expect(_Rig().settings.deletionOf(_en), isNull);
    });

    test('one takes the others along, and what was chosen', () {
      final rig = _Rig()
        ..put(const SpeechModelStatus.ready())
        ..choose([_de, _uz]);
      rig.settings.delete(rig.settings.deletionOf(_en)!);
      expect(rig.row(_en).isHere, isFalse);
      expect(rig.row(_de).isHere, isFalse);
      expect(rig.row(_uz).isHere, isTrue);
      expect(rig.models.state.value.chosen, [_uz]);
    });

    test('all names every language that is here, or partly here', () {
      final rig = _Rig();
      expect(rig.state.canDeleteAll, isFalse);
      expect(rig.settings.deletionOfAll(), isNull);
      rig.models
        ..download(_en)
        ..arrive();
      expect(rig.state.canDeleteAll, isTrue);
      expect(
        rig.settings.deletionOfAll(),
        const SpeechDeletion.all([_en, _de]),
      );
      rig.models
        ..download(_uz)
        ..arrive(100)
        ..pause(_uz);
      expect(
        rig.settings.deletionOfAll(),
        const SpeechDeletion.all([_en, _de, _uz]),
      );
      rig.settings.delete(rig.settings.deletionOfAll()!);
      expect(rig.state.canDeleteAll, isFalse);
      expect(rig.row(_uz).status, const SpeechLanguageStatus.absent(500));
    });
  });

  test('a variant is picked without choosing or fetching the language', () {
    final rig = _Rig();
    expect(rig.row(_uz).variants, hasLength(2));
    expect(rig.row(_uz).variant, const SpokenLanguage('uz-Latn'));
    expect(rig.row(_en).variants, isEmpty);
    rig.settings.pickVariant(const SpokenLanguage('uz-Cyrl'));
    expect(rig.row(_uz).variant, const SpokenLanguage('uz-Cyrl'));
    expect(rig.row(_uz).isChosen, isFalse);
    expect(rig.row(_uz).status, const SpeechLanguageStatus.absent(500));
  });

  test('the preferred languages come first, in their order', () {
    final rig = _Rig(
      preferred: const [SpokenLanguage('uz-UZ'), SpokenLanguage('fr'), _de],
    );
    expect(rig.state.languages.map((row) => row.language), [_uz, _de, _en]);
  });

  group('the sections', () {
    for (final (listing, hasLanguages, shown) in [
      (
        SpeechModelsListing.looking,
        false,
        const {SpeechSettingsPart.liveText, SpeechSettingsPart.looking},
      ),
      (
        SpeechModelsListing.failed,
        false,
        const {SpeechSettingsPart.liveText, SpeechSettingsPart.listFailed},
      ),
      (
        SpeechModelsListing.failed,
        true,
        const {
          SpeechSettingsPart.liveText,
          SpeechSettingsPart.detection,
          SpeechSettingsPart.languages,
          SpeechSettingsPart.listFailed,
        },
      ),
      (
        SpeechModelsListing.listed,
        true,
        const {
          SpeechSettingsPart.liveText,
          SpeechSettingsPart.detection,
          SpeechSettingsPart.languages,
        },
      ),
      (
        SpeechModelsListing.unavailable,
        false,
        const {SpeechSettingsPart.unavailable},
      ),
    ]) {
      test('$listing, ${hasLanguages ? 'with' : 'without'} languages', () {
        final rig = _Rig(
          liveText: ValueNotifier(true),
          state: hasLanguages
              ? FakeSpeechModels.sample.copyWith(listing: listing)
              : SpeechModelsState(listing: listing),
        );
        expect(rig.state.parts, {SpeechSettingsPart.privacy, ...shown});
      });
    }

    test('live text only where the host has it', () {
      expect(_Rig().state.parts, isNot(contains(SpeechSettingsPart.liveText)));
    });
  });

  test('live text is the host’s to keep', () {
    final value = ValueNotifier(true);
    final rig = _Rig(liveText: value);
    expect(rig.state.liveText, isTrue);
    rig.settings.writeLiveText(on: false);
    expect(rig.liveTexts, [false]);
    value.value = false;
    expect(rig.state.liveText, isFalse);
  });

  group('the device or a server', () {
    test('is no choice without a server the host allows', () {
      final rig = _Rig();
      expect(rig.state.place, isNull);
      expect(rig.state.parts, isNot(contains(SpeechSettingsPart.place)));
    });

    for (final (route, place, mayLeave) in [
      (TranscriptionRoutePolicy.device, SpeechPlace.device, false),
      (TranscriptionRoutePolicy.deviceThenServer, SpeechPlace.device, true),
      (TranscriptionRoutePolicy.serverThenDevice, SpeechPlace.server, true),
    ]) {
      test('$route', () {
        final rig = _Rig(
          place: SpeechPlaceSetting(
            value: ValueNotifier(route),
            onChanged: (_) {},
          ),
        );
        expect(rig.state.parts, contains(SpeechSettingsPart.place));
        expect(rig.state.place, place);
        expect(rig.state.mayLeaveDevice, mayLeave);
      });
    }

    test('is chosen as a route, the same one once', () {
      final value = ValueNotifier(TranscriptionRoutePolicy.device);
      final asked = <TranscriptionRoutePolicy>[];
      final rig = _Rig(
        place: SpeechPlaceSetting(
          value: value,
          onChanged: (route) {
            asked.add(route);
            value.value = route;
          },
        ),
      );
      rig.settings
        ..hearAt(SpeechPlace.server)
        ..hearAt(SpeechPlace.server)
        ..hearAt(SpeechPlace.device);
      expect(asked, [
        TranscriptionRoutePolicy.serverThenDevice,
        TranscriptionRoutePolicy.device,
      ]);
    });
  });

  test('opening asks for the list again; so does the retry', () {
    final rig = _Rig();
    expect(rig.models.refreshes, 1);
    rig.settings.refresh();
    expect(rig.models.refreshes, 2);
  });

  test('tells once for what changed, and nothing after it is disposed', () {
    final rig = _Rig();
    var told = 0;
    rig.settings.state.addListener(() => told++);
    rig.settings.act(_en);
    expect(told, 1);
    rig.models.shown = rig.models.state.value.copyWith();
    expect(told, 1);
  });

  group('what the privacy text is about', () {
    List<SpeechPrivacyTopic> topics({
      bool mayLeaveDevice = false,
      SpeechModelOrigin origin = SpeechModelOrigin.publicRepository,
    }) => SpeechPrivacyTopic.of(mayLeaveDevice: mayLeaveDevice, origin: origin);

    test('the device alone, models from the public repository', () {
      expect(topics(), [
        SpeechPrivacyTopic.onDevice,
        SpeechPrivacyTopic.publicModels,
        SpeechPrivacyTopic.ownChoice,
      ]);
    });
    test('a server that may hear', () {
      expect(topics(mayLeaveDevice: true).first, SpeechPrivacyTopic.server);
    });
    test('models from a source of the host’s', () {
      expect(
        topics(origin: SpeechModelOrigin.host),
        contains(SpeechPrivacyTopic.hostModels),
      );
    });
  });
}
