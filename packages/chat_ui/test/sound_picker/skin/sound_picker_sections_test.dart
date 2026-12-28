import 'package:chat_ui/src/sound_picker/skin/sound_picker_sections.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _bell = NoticeTone(
  id: NoticeToneId('bell'),
  title: 'Bell',
  origin: NoticeToneOrigin.builtIn,
);
const _chime = NoticeTone(
  id: NoticeToneId('chime'),
  title: 'Chime',
  origin: NoticeToneOrigin.system,
);
const _mine = NoticeTone(
  id: NoticeToneId('mine'),
  title: 'Mine',
  origin: NoticeToneOrigin.account,
);
const _own = SoundPickerSectionSpec(
  [SoundPickerRowKind.account, SoundPickerRowKind.upload],
  title: SoundPickerTitleKind.own,
  note: SoundPickerNoteKind.hold,
);
const _rest = SoundPickerSectionSpec([
  SoundPickerRowKind.none,
  SoundPickerRowKind.standard,
  SoundPickerRowKind.builtIn,
  SoundPickerRowKind.system,
]);
const _loud = SoundPickerSectionSpec([SoundPickerRowKind.volume]);
const _ready = SoundPickerState.ready(
  chosen: NoticeSound.standard(),
  tones: [_bell, _chime, _mine],
);

SoundPickerRow _of(NoticeTone tone) =>
    SoundPickerRow.choice(NoticeSound.tone(tone.id), tone: tone);

void main() {
  List<SoundPickerSection> sections(
    SoundPickerState state, {
    bool canUpload = true,
    bool hasVolume = true,
  }) => SoundPickerSection.of(
    const [_own, _rest, _loud],
    state,
    canUpload: canUpload,
    hasVolume: hasVolume,
  );

  test('the rows stand in the order of the specs, each tone by where it is '
      'from', () {
    expect(sections(_ready), [
      SoundPickerSection(_own, [_of(_mine), const SoundPickerRow.upload()]),
      SoundPickerSection(_rest, [
        const SoundPickerRow.choice(NoticeSound.none()),
        const SoundPickerRow.choice(NoticeSound.standard()),
        _of(_bell),
        _of(_chime),
      ]),
      const SoundPickerSection(_loud, [SoundPickerRow.volume()]),
    ]);
  });

  test('a section with nothing in it is left out', () {
    const state = SoundPickerState.ready(chosen: NoticeSound.standard());
    expect(sections(state, canUpload: false, hasVolume: false), const [
      SoundPickerSection(_rest, [
        SoundPickerRow.choice(NoticeSound.none()),
        SoundPickerRow.choice(NoticeSound.standard()),
      ]),
    ]);
  });

  test("a list that could not be loaded is tried again from the user's "
      'tones', () {
    const state = SoundPickerState.failed(
      chosen: NoticeSound.standard(),
      tones: [_mine],
    );
    expect(sections(state).first.rows, [
      _of(_mine),
      const SoundPickerRow.failed(),
      const SoundPickerRow.upload(),
    ]);
    expect(
      sections(state).expand((section) => section.rows),
      containsOnce(const SoundPickerRow.failed()),
    );
  });
}
