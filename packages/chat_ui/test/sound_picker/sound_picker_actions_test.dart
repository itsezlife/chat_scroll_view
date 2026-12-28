import 'dart:async';

import 'package:chat_ui/src/sound_picker/sound_picker_actions.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_scope.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _bell = NoticeTone(
  id: NoticeToneId('bell'),
  title: 'Bell',
  origin: NoticeToneOrigin.builtIn,
);
const _one = NoticeTone(
  id: NoticeToneId('one'),
  title: 'One',
  origin: NoticeToneOrigin.account,
);
const _two = NoticeTone(
  id: NoticeToneId('two'),
  title: 'Two',
  origin: NoticeToneOrigin.account,
);
final _file = ToneCandidate(
  file: Uri.file('/picked/knock.mp3'),
  name: 'knock.mp3',
  bytes: 1000,
  length: const Duration(seconds: 1),
);

final class _Rig {
  _Rig({
    SoundPickerPolicy policy = SoundPickerPolicy.android,
    bool hasFiles = true,
  }) {
    picker = SoundPickerController(
      scope: const SoundPickerScope.kind(ChatKind.group),
      policy: policy,
      catalog: catalog,
      sounds: () => const NoticeSounds(),
      onSave: (_) {},
      onPreview: (_) {},
    );
    actions = SoundPickerActions(
      picker: picker,
      pickFile: hasFiles
          ? () {
              final pick = Completer<ToneCandidate?>();
              picks.add(pick);
              return pick.future;
            }
          : null,
      onShare: shared.add,
      onNotice: notices.add,
    );
    addTearDown(actions.dispose);
    addTearDown(picker.dispose);
  }

  final FakeToneCatalog catalog = FakeToneCatalog(
    known: const [_bell, _one, _two],
    rules: ToneRules.ios,
  );
  late final SoundPickerController picker;
  late final SoundPickerActions actions;
  final List<Completer<ToneCandidate?>> picks = [];
  final List<List<NoticeTone>> shared = [];
  final List<SoundPickerNotice> notices = [];

  List<String> get titles => [
    for (final tone in picker.value.tones) tone.title,
  ];
}

Future<_Rig> _open({
  SoundPickerPolicy policy = SoundPickerPolicy.android,
  bool hasFiles = true,
}) async {
  final rig = _Rig(policy: policy, hasFiles: hasFiles);
  await pumpEventQueue();
  return rig;
}

void main() {
  group('a file', () {
    test('is picked once however often it is asked for, and becomes a '
        'tone', () async {
      final rig = await _open();
      for (var i = 0; i < 5; i++) {
        unawaited(rig.actions.upload());
      }
      expect(rig.picks, hasLength(1));
      expect(rig.actions.isUploading, isTrue);

      rig.picks.single.complete(_file);
      await pumpEventQueue();
      expect(rig.catalog.offered, [_file]);
      expect(rig.actions.isUploading, isFalse);
    });

    test('that is not picked adds nothing, and another may be', () async {
      final rig = await _open();
      unawaited(rig.actions.upload());
      rig.picks.single.complete(null);
      await pumpEventQueue();
      expect(rig.catalog.offered, isEmpty);

      unawaited(rig.actions.upload());
      expect(rig.picks, hasLength(2));
    });

    test('that cannot be read is told of, and another may be picked', () async {
      final told = RecordingDiagnostics.install();
      final rig = await _open();
      unawaited(rig.actions.upload());
      rig.picks.single.completeError(Exception('no access'));
      await pumpEventQueue();
      expect(rig.notices, const [SoundPickerNotice.addFailed()]);
      expect(told.whereOp(ToneCatalogOp.pickFailed).single.error, isException);
      expect(rig.actions.isUploading, isFalse);
    });

    test('is not asked for where none can be a tone or none picked', () async {
      final web = await _open(policy: SoundPickerPolicy.web);
      final bare = await _open(hasFiles: false);
      for (final rig in [web, bare]) {
        expect(rig.actions.canUpload, isFalse);
        await rig.actions.upload();
        expect(rig.picks, isEmpty);
      }
    });

    test('that comes after the surface is gone is dropped', () async {
      final rig = await _open();
      unawaited(rig.actions.upload());
      rig.actions.dispose();
      rig.picks.single.complete(_file);
      await pumpEventQueue();
      expect(rig.catalog.offered, isEmpty);
    });
  });

  test('a listener added twice hears once', () async {
    final rig = await _open();
    var heard = 0;
    void listener() => heard++;
    rig.actions
      ..addListener(listener)
      ..addListener(listener)
      ..toggle(_one.id);
    expect(heard, 1);
    rig.actions
      ..removeListener(listener)
      ..toggle(_one.id);
    expect(heard, 1);
  });

  group('a selection', () {
    test("takes the user's own tones, in the list's order", () async {
      final rig = await _open();
      expect(rig.actions.toggle(_two.id), isTrue);
      expect(rig.actions.toggle(_one.id), isTrue);
      expect(rig.actions.toggle(_bell.id), isFalse);
      expect(rig.actions.selected, const [_one, _two]);

      rig.actions.toggle(_one.id);
      expect(rig.actions.selected, const [_two]);
      rig.actions.clearSelection();
      expect(rig.actions.isSelecting, isFalse);
    });

    test('loses a tone that is gone', () async {
      final rig = await _open();
      rig.actions.toggle(_one.id);
      expect(rig.actions.isSelecting, isTrue);
      rig.catalog.lose(_one.id);
      await rig.catalog.load();
      expect(rig.actions.isSelecting, isFalse);
    });

    test('is shared and ended', () async {
      final rig = await _open();
      rig.actions
        ..toggle(_one.id)
        ..shareSelected()
        ..shareSelected();
      expect(rig.shared, const [
        [_one],
      ]);
      expect(rig.actions.isSelecting, isFalse);
    });
  });

  group('deleting', () {
    test('asks once, and does what the user says', () async {
      final rig = await _open();
      final asked = <List<NoticeTone>>[];
      var answer = Completer<bool>();
      Future<bool> ask(List<NoticeTone> tones) {
        asked.add(tones);
        return answer.future;
      }

      for (var i = 0; i < 4; i++) {
        unawaited(rig.actions.delete([_one.id], ask: ask));
      }
      expect(asked, const [
        [_one],
      ]);
      answer.complete(false);
      await pumpEventQueue();
      expect(rig.titles, ['Bell', 'One', 'Two']);

      answer = Completer()..complete(true);
      rig.actions
        ..toggle(_one.id)
        ..toggle(_two.id);
      await rig.actions.delete([_one.id, _two.id], ask: ask);
      await pumpEventQueue();
      expect(rig.titles, ['Bell']);
      expect(rig.actions.isSelecting, isFalse);
    });

    test('leaves alone what the user did not add', () async {
      final rig = await _open();
      await rig.actions.delete([_bell.id]);
      await pumpEventQueue();
      expect(rig.titles, contains('Bell'));
    });

    test('that fails is told of', () async {
      final rig = await _open();
      rig.catalog.failure = Exception('offline');
      await rig.actions.delete([_one.id]);
      await pumpEventQueue();
      expect(rig.notices, const [SoundPickerNotice.removeFailed()]);
    });
  });

  test(
    'a surface on its way out may still listen, and hears nothing',
    () async {
      final rig = await _open();
      var heard = 0;
      rig.actions.dispose();
      expect(() => rig.actions.addListener(() => heard++), returnsNormally);
      expect(rig.actions.toggle(_one.id), isFalse);
      rig.actions
        ..clearSelection()
        ..shareSelected();
      await rig.actions.upload();
      await rig.actions.delete([_one.id]);
      expect(heard, 0);
      expect(rig.titles, ['Bell', 'One', 'Two']);
    },
  );
}
