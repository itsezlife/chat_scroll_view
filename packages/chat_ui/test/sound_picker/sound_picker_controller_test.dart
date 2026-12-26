import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_scope.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

const _chat = CachedChatId('chat');
const _own = SoundPickerScope.chat(_chat, ChatKind.group);
const _group = SoundPickerScope.kind(ChatKind.group);
const _standard = NoticeSound.standard();
const _none = NoticeSound.none();
const _bellId = NoticeToneId('bell');
const _chimeId = NoticeToneId('chime');
const _mineId = NoticeToneId('mine');
const _bell = NoticeSound.tone(_bellId);
const _chime = NoticeSound.tone(_chimeId);
const _mine = NoticeSound.tone(_mineId);

const _platforms = [
  ('Android', SoundPickerPolicy.android),
  ('iOS', SoundPickerPolicy.ios),
  ('desktop', SoundPickerPolicy.desktop),
  ('web', SoundPickerPolicy.web),
];

const _tones = [
  NoticeTone(id: _bellId, title: 'Bell', origin: NoticeToneOrigin.builtIn),
  NoticeTone(id: _chimeId, title: 'Chime', origin: NoticeToneOrigin.system),
  NoticeTone(id: _mineId, title: 'Mine', origin: NoticeToneOrigin.account),
];

SoundPreview _plays(NoticeToneId id, {double? volume}) => SoundPreview.play(
  PlayableNoticeSound.file(FakeToneCatalog.fileOf(id), volume: volume),
);

/// A picker, the host around it and what the host was told.
final class _Host {
  _Host(
    SoundPickerPolicy policy, {
    SoundPickerScope scope = _own,
    this.sounds = const NoticeSounds(),
    List<NoticeTone> known = _tones,
    Set<NoticeToneId> pending = const {},
    ToneRules rules = ToneRules.ios,
    Exception? failure,
  }) : catalog = FakeToneCatalog(known: known, pending: pending, rules: rules)
         ..failure = failure {
    picker = SoundPickerController(
      scope: scope,
      policy: policy,
      catalog: catalog,
      sounds: () => sounds,
      onSave: (value) {
        saved.add(value);
        sounds = value;
      },
      onPreview: previews.add,
      clock: () => now,
    )..addNoticeListener(notices.add);
    addTearDown(picker.dispose);
  }

  final FakeToneCatalog catalog;
  late final SoundPickerController picker;
  NoticeSounds sounds;
  Duration now = Duration.zero;
  final List<NoticeSounds> saved = [];
  final List<SoundPreview> previews = [];
  final List<SoundPickerNotice> notices = [];

  SoundPickerState get state => picker.value;

  void later([Duration time = const Duration(seconds: 1)]) => now += time;
}

void main() {
  group('the list', () {
    test('loads the tones, the choice there from the start', () async {
      final host = _Host(
        SoundPickerPolicy.android,
        sounds: const NoticeSounds(group: _bell),
      );
      expect(host.state, const SoundPickerState.loading(chosen: _bell));

      await pumpEventQueue();
      expect(
        host.state,
        const SoundPickerState.ready(chosen: _bell, tones: _tones),
      );
    });

    test('that cannot be loaded is tried again', () async {
      final told = RecordingDiagnostics.install();
      final host = _Host(SoundPickerPolicy.ios, failure: Exception('offline'));
      await pumpEventQueue();
      expect(host.state, const SoundPickerState.failed(chosen: _standard));
      expect(told.whereOp(ToneCatalogOp.loadFailed).single.error, isException);

      host.catalog.failure = null;
      final loaded = host.picker.load();
      expect(host.state, isA<SoundPickerState$Loading>());
      await loaded;
      expect(host.state, isA<SoundPickerState$Ready>());
    });

    test('follows the catalogue while the picker is open', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.catalog.lose(_chimeId);
      await host.catalog.load();

      expect(host.state.tones, [_tones.first, _tones.last]);
    });

    test('in a browser: the default and none, and the catalogue is not '
        'asked', () async {
      final host = _Host(SoundPickerPolicy.web);
      await pumpEventQueue();

      expect(host.state, const SoundPickerState.ready(chosen: _standard));
      expect(host.catalog.tones.value, isEmpty);
      expect(host.picker.canAdd, isFalse);
    });

    test('a chosen tone that is gone shows as the default, and is not '
        'saved over', () async {
      final host = _Host(
        SoundPickerPolicy.android,
        sounds: const NoticeSounds(
          chats: {_chat: NoticeSound.tone(NoticeToneId('gone'))},
        ),
      );
      await pumpEventQueue();
      expect(host.state.isChosen(_standard), isTrue);

      host.picker.dispose();
      expect(host.saved, isEmpty);
    });
  });

  group('the choice (V-50): platform x when it is saved', () {
    for (final (platform, policy) in _platforms) {
      final atOnce = policy.saves == SoundPickerSaves.atOnce;
      final onLeave = policy.saves == SoundPickerSaves.onLeave;

      test('$platform: choosing, then leaving', () async {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker.choose(_none);
        expect(host.state.chosen, _none);
        expect(host.saved, hasLength(atOnce ? 1 : 0));

        host.picker.dispose();
        expect(host.saved, hasLength(atOnce || onLeave ? 1 : 0));
      });

      test('$platform: choosing, then confirming and leaving', () async {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker
          ..choose(_none)
          ..confirm()
          ..confirm()
          ..dispose();

        expect(host.saved, [
          const NoticeSounds(chats: {_chat: _none}),
        ]);
      });

      test('$platform: opened and confirmed, nothing chosen', () async {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker
          ..confirm()
          ..dispose();

        expect(host.saved, isEmpty);
      });
    }

    test('a kind\'s choice is the kind\'s', () async {
      final host = _Host(SoundPickerPolicy.ios, scope: _group);
      await pumpEventQueue();
      host.picker
        ..choose(_bell)
        ..confirm();

      expect(host.sounds, const NoticeSounds(group: _bell));
    });

    test('what changed elsewhere meanwhile is kept', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.picker.choose(_bell);
      host.sounds = const NoticeSounds(channel: _none);
      host.picker.confirm();

      expect(
        host.sounds,
        const NoticeSounds(channel: _none, chats: {_chat: _bell}),
      );
    });

    for (final (platform, policy, follows) in const [
      ('Android', SoundPickerPolicy.android, false),
      ('iOS', SoundPickerPolicy.ios, true),
      ('desktop', SoundPickerPolicy.desktop, false),
      ('web', SoundPickerPolicy.web, false),
    ]) {
      test('$platform: the default for a chat whose kind has a tone '
          '${follows ? 'follows the kind' : 'is the app\'s sound'}', () async {
        final host = _Host(
          policy,
          sounds: const NoticeSounds(group: _bell, chats: {_chat: _none}),
        );
        await pumpEventQueue();
        host.picker
          ..choose(_standard)
          ..confirm();

        expect(
          host.sounds.of(_chat, ChatKind.group),
          follows ? _bell : _standard,
        );
        expect(host.state.isChosen(_standard), isTrue);
      });
    }

    test('iOS: a chat that follows its kind shows the default', () async {
      final host = _Host(
        SoundPickerPolicy.ios,
        sounds: const NoticeSounds(group: _bell),
      );
      await pumpEventQueue();

      expect(host.state.isChosen(_standard), isTrue);
    });
  });

  group('the preview (N-12)', () {
    const stop = SoundPreview.stop();

    for (final (platform, policy) in _platforms.take(3)) {
      test('$platform: a tone plays, marked as asked for; another row stops '
          'it', () async {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker.choose(_bell);
        await pumpEventQueue();
        expect(host.previews, [_plays(_bellId)]);
        expect((host.previews.single as SoundPreview$Play).isAskedFor, isTrue);

        host.picker.choose(_chime);
        expect(host.previews.last, stop);
        await pumpEventQueue();
        expect(host.previews, [_plays(_bellId), stop, _plays(_chimeId)]);
      });

      test('$platform: leaving stops it, and only once', () async {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker.choose(_bell);
        await pumpEventQueue();
        host.picker
          ..dispose()
          ..dispose();

        expect(host.previews, [_plays(_bellId), stop]);
      });
    }

    test('nothing is stopped where nothing played', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.picker
        ..choose(_none)
        ..dispose();

      expect(host.previews, isEmpty);
    });

    test('the default plays, none only stops', () async {
      final host = _Host(SoundPickerPolicy.android);
      await pumpEventQueue();
      host.picker.choose(_standard);
      await pumpEventQueue();
      host.picker.choose(_none);
      await pumpEventQueue();

      expect(host.previews, const [
        SoundPreview.play(PlayableNoticeSound.standard()),
        stop,
      ]);
    });

    test('iOS: the default of a chat plays what its kind has', () async {
      final host = _Host(
        SoundPickerPolicy.ios,
        sounds: const NoticeSounds(group: _bell, chats: {_chat: _none}),
      );
      await pumpEventQueue();
      host.picker.choose(_standard);
      await pumpEventQueue();

      expect(host.previews, [_plays(_bellId)]);
    });

    test('a tone whose file cannot be asked for is not played', () async {
      final told = RecordingDiagnostics.install();
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.catalog.failure = Exception('offline');
      host.picker.choose(_mine);
      await pumpEventQueue();
      expect(
        told.whereOp(ToneCatalogOp.resolveFailed).single.error,
        isException,
      );
    });

    test('a tone whose file is not here is asked for and not played', () async {
      final host = _Host(SoundPickerPolicy.ios, pending: {_chimeId});
      await pumpEventQueue();
      host.picker.choose(_bell);
      await pumpEventQueue();
      host.picker.choose(_chime);
      await pumpEventQueue();

      expect(host.previews, [_plays(_bellId), stop]);
      expect(host.catalog.resolved, [_bellId, _chimeId]);
      expect(host.state.chosen, _chime);

      host
        ..catalog.bring(_chimeId)
        ..later()
        ..picker.choose(_chime);
      await pumpEventQueue();
      expect(host.previews.last, _plays(_chimeId));
    });

    test('a file that comes after another row was chosen, or after leaving, '
        'does not play', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.catalog.gate.pause();
      host.picker
        ..choose(_bell)
        ..choose(_chime);
      host.catalog.gate.resume();
      await pumpEventQueue();
      expect(host.previews, [_plays(_chimeId)]);

      host.catalog.gate.pause();
      host.picker
        ..choose(_mine)
        ..dispose();
      host.catalog.gate.resume();
      await pumpEventQueue();
      expect(host.previews, [_plays(_chimeId), stop]);
    });

    test('a burst of taps on a row is heard once; a later tap plays it '
        'again', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      for (var i = 0; i < 10; i++) {
        host.picker.choose(_bell);
        await pumpEventQueue();
        host.later(const Duration(milliseconds: 100));
      }
      expect(host.previews, [_plays(_bellId)]);

      host.later();
      host.picker.choose(_bell);
      await pumpEventQueue();
      expect(host.previews, [_plays(_bellId), stop, _plays(_bellId)]);
    });

    test('a catalogue that fails plays nothing', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.catalog.failure = Exception('offline');
      host.picker.choose(_bell);
      await pumpEventQueue();

      expect(host.previews, isEmpty);
      expect(host.state.chosen, _bell);
    });
  });

  group('the volume', () {
    test('desktop: moving it is silent, coming to one plays it, and it is '
        'saved with the row', () async {
      final host = _Host(SoundPickerPolicy.desktop);
      await pumpEventQueue();
      host.picker.choose(_bell);
      await pumpEventQueue();
      host.previews.clear();
      host.picker
        ..moveVolume(0.8)
        ..moveVolume(0.6);
      expect(host.state.volume, 0.6);
      await pumpEventQueue();
      expect(host.previews, isEmpty);

      host.picker.setVolume(0.5);
      await pumpEventQueue();
      expect(host.previews, [
        const SoundPreview.stop(),
        _plays(_bellId, volume: 0.5),
      ]);

      host.picker
        ..choose(_chime)
        ..confirm();
      expect(
        host.sounds.chats[_chat],
        const NoticeSound.tone(_chimeId, volume: 0.5),
      );
    });

    test('one the kind has is shown and not made the chat\'s own', () async {
      final host = _Host(
        SoundPickerPolicy.desktop,
        sounds: const NoticeSounds(group: NoticeSound.standard(volume: 0.3)),
      );
      await pumpEventQueue();
      expect(host.state.volume, 0.3);

      host.picker
        ..choose(_bell)
        ..confirm();
      expect(host.sounds.chats[_chat], _bell);
    });

    test(
      'has nothing to say with no sound, and is there again after',
      () async {
        final host = _Host(SoundPickerPolicy.desktop);
        await pumpEventQueue();
        host.picker
          ..setVolume(0.5)
          ..choose(_none);
        await pumpEventQueue();
        host.previews.clear();
        expect(host.state.hasVolume, isFalse);
        host.picker.setVolume(0.9);
        await pumpEventQueue();
        expect(host.previews, isEmpty);

        host.picker.choose(_bell);
        expect(host.state.volume, 0.5);
      },
    );

    test('never comes to silence', () async {
      final host = _Host(SoundPickerPolicy.desktop);
      await pumpEventQueue();
      host.picker.setVolume(0);
      expect(host.state.volume, 0.01);
      host.picker.setVolume(2);
      expect(host.state.volume, 1);
    });

    test('elsewhere there is none to set', () async {
      for (final policy in const [
        SoundPickerPolicy.android,
        SoundPickerPolicy.ios,
        SoundPickerPolicy.web,
      ]) {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker
          ..moveVolume(0.5)
          ..setVolume(0.5)
          ..confirm();
        await pumpEventQueue();

        expect(host.saved, isEmpty);
        expect(host.previews, isEmpty);
      }
    });

    test('is offered where the notices follow it', () {
      for (final (index, notices) in const [
        NotificationPolicy.android,
        NotificationPolicy.ios,
        NotificationPolicy.desktop,
        NotificationPolicy.web,
      ].indexed) {
        expect(_platforms[index].$2.offersVolume, notices.choiceVolume);
      }
    });
  });

  group('a tone of the user\'s own (N-10)', () {
    ToneCandidate file({
      int bytes = 1000,
      String name = 'new.mp3',
      Duration? length = const Duration(seconds: 1),
    }) => ToneCandidate(
      file: Uri.parse('file:///$name'),
      name: name,
      bytes: bytes,
      length: length,
    );

    for (final (platform, policy) in _platforms.take(3)) {
      test('$platform: is listed, and '
          '${policy.choosesAdded ? 'chosen' : 'left to be chosen'}', () async {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker.choose(_bell);
        await pumpEventQueue();
        host.previews.clear();
        final added = host.picker.add(file());
        expect(host.state, isA<SoundPickerState$Adding>());
        await added;

        expect(host.state, isA<SoundPickerState$Ready>());
        final tone = host.state.tones.last;
        expect(tone.origin, NoticeToneOrigin.account);
        expect(
          host.state.isChosen(NoticeSound.tone(tone.id)),
          policy.choosesAdded,
        );
        expect(host.previews, [
          if (policy.choosesAdded) const SoundPreview.stop(),
        ]);
        expect(host.notices, isEmpty);
      });
    }

    for (final (reason, candidate) in [
      (ToneRefusal.wrongType, file(name: 'a.wav')),
      (ToneRefusal.tooLarge, file(bytes: 200 * 1024)),
      (ToneRefusal.tooLong, file(length: const Duration(seconds: 6))),
    ]) {
      test('${reason.name}: adds nothing and says why; the host is not '
          'asked', () async {
        final host = _Host(SoundPickerPolicy.desktop);
        await pumpEventQueue();
        final before = host.state;
        await host.picker.add(candidate);

        expect(host.notices, [
          SoundPickerNotice.refused(reason, ToneRules.ios),
        ]);
        expect(host.state, before);
        expect(host.catalog.offered, isEmpty);
      });
    }

    test('one too many, counted by the user\'s own', () async {
      final host = _Host(
        SoundPickerPolicy.desktop,
        rules: ToneRules.ios.copyWith(maxCount: () => 2),
      );
      await pumpEventQueue();
      await host.picker.add(file());
      expect(host.notices, isEmpty);

      await host.picker.add(file());
      expect(host.notices, [
        SoundPickerNotice.refused(ToneRefusal.tooMany, host.catalog.rules),
      ]);
      expect(host.state.tones, hasLength(4));
    });

    test('one at a time: a second while the first is on its way is '
        'dropped', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.catalog.gate.pause();
      final first = host.picker.add(file());
      final second = host.picker.add(file());
      host.catalog.gate.resume();
      await Future.wait([first, second]);

      expect(host.catalog.offered, hasLength(1));
      expect(host.state.tones, hasLength(4));
    });

    test('that could not be sent says so, and can be tried again', () async {
      final told = RecordingDiagnostics.install();
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.catalog.failure = Exception('offline');
      await host.picker.add(file());
      expect(host.notices, const [SoundPickerNotice.addFailed()]);
      expect(told.whereOp(ToneCatalogOp.addFailed).single.error, isException);
      expect(host.state, isA<SoundPickerState$Ready>());

      host.catalog.failure = null;
      await host.picker.add(file());
      expect(host.state.tones, hasLength(4));
    });

    test('that arrives after leaving changes nothing here', () async {
      final host = _Host(SoundPickerPolicy.desktop);
      await pumpEventQueue();
      host.catalog.gate.pause();
      final added = host.picker.add(file());
      host.picker.dispose();
      host.catalog.gate.resume();
      await added;

      expect(host.notices, isEmpty);
      expect(host.saved, isEmpty);
    });

    test('deleted while chosen: the default is, and the preview '
        'stops', () async {
      for (final (_, policy) in _platforms.take(3)) {
        final host = _Host(policy);
        await pumpEventQueue();
        host.picker.choose(_mine);
        await pumpEventQueue();
        host.previews.clear();
        await host.picker.remove(_mineId);

        expect(host.state.isChosen(_standard), isTrue);
        expect(host.state.tones, isNot(contains(_tones.last)));
        expect(host.previews, const [SoundPreview.stop()]);

        host.picker
          ..confirm()
          ..dispose();
        expect(host.sounds.of(_chat, ChatKind.group), _standard);
      }
    });

    test('deleted while another is chosen leaves the choice', () async {
      final host = _Host(SoundPickerPolicy.android);
      await pumpEventQueue();
      await host.picker.remove(_mineId);
      host.picker.dispose();

      expect(host.saved, isEmpty);
    });

    test('that could not be deleted says so and stays', () async {
      final told = RecordingDiagnostics.install();
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.picker.choose(_mine);
      host.catalog.failure = Exception('offline');
      await host.picker.remove(_mineId);

      expect(host.notices, const [SoundPickerNotice.removeFailed()]);
      expect(
        told.whereOp(ToneCatalogOp.removeFailed).single.error,
        isException,
      );
      expect(host.state.chosen, _mine);
      expect(host.state.tones, contains(_tones.last));
    });

    test('only the user\'s own can be deleted', () async {
      final host = _Host(SoundPickerPolicy.ios);
      await pumpEventQueue();
      host.picker.choose(_bell);
      await host.picker.remove(_bellId);

      expect(host.state.chosen, _bell);
      expect(host.state.tones, _tones);
    });
  });

  test('listeners: twice is once, and nothing after leaving', () async {
    final host = _Host(SoundPickerPolicy.ios);
    await pumpEventQueue();
    var heard = 0;
    void listen() => heard++;
    host.picker
      ..addListener(listen)
      ..addListener(listen)
      ..addNoticeListener(host.notices.add)
      ..choose(_none);
    expect(heard, 1);

    host.picker
      ..dispose()
      ..addListener(listen)
      ..choose(_standard)
      ..setVolume(0.5)
      ..confirm();
    await host.picker.load();
    await host.picker.remove(_mineId);
    await pumpEventQueue();
    expect(heard, 1);
    expect(host.saved, isEmpty);
    expect(host.previews, isEmpty);
    expect(host.state.chosen, _none);
  });
}
