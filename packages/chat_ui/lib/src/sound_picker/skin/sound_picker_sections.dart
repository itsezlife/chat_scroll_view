import 'package:chat_ui/src/sound_picker/sound_picker_state.dart';
import 'package:content_model/content_model.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

/// What may stand in a section of a sound picker.
enum SoundPickerRowKind {
  /// The default sound.
  standard,

  /// No sound.
  none,

  /// The tones the user added.
  account,

  /// The app's tones.
  builtIn,

  /// The device's tones.
  system,

  /// Adds a tone from a file.
  upload,

  /// How loud.
  volume,
}

/// The words over a section.
enum SoundPickerTitleKind {
  /// What the whole list is.
  choose,

  /// The tones the user added.
  own,

  /// The app's tones.
  app,

  /// The device's tones.
  system,

  /// The volume.
  volume,
}

/// The words under a section.
enum SoundPickerNoteKind {
  /// Another way to add a tone, by a press and hold.
  hold,

  /// The same by a secondary click.
  click,
}

/// What stands in a section of a sound picker, and in what order.
@immutable
final class SoundPickerSectionSpec extends Equatable {
  /// A section of [rows].
  const SoundPickerSectionSpec(this.rows, {this.title, this.note});

  /// What stands in it, from the top.
  final List<SoundPickerRowKind> rows;

  /// The words over it, or null.
  final SoundPickerTitleKind? title;

  /// The words under it, or null. They stand only where the user can add a
  /// tone.
  final SoundPickerNoteKind? note;

  @override
  List<Object?> get props => [rows, title, note];
}

/// One row of a sound picker.
@immutable
sealed class SoundPickerRow extends Equatable {
  const SoundPickerRow();

  /// Chooses [sound]; [tone] is what it is of, null for the default and none.
  const factory SoundPickerRow.choice(NoticeSound sound, {NoticeTone? tone}) =
      SoundPickerRow$Choice;

  /// Adds a tone.
  const factory SoundPickerRow.upload() = SoundPickerRow$Upload;

  /// Sets the volume.
  const factory SoundPickerRow.volume() = SoundPickerRow$Volume;

  /// The tones could not be loaded; loads them again.
  const factory SoundPickerRow.failed() = SoundPickerRow$Failed;

  @override
  List<Object?> get props => const [];
}

/// See [SoundPickerRow.choice].
final class SoundPickerRow$Choice extends SoundPickerRow {
  /// Chooses [sound].
  const SoundPickerRow$Choice(this.sound, {this.tone});

  /// What the row chooses.
  final NoticeSound sound;

  /// What it is of, null for the default and none.
  final NoticeTone? tone;

  /// Whether the user added it, and so may delete it.
  bool get isOwn => tone?.origin == NoticeToneOrigin.account;

  @override
  List<Object?> get props => [sound, tone];
}

/// See [SoundPickerRow.upload].
final class SoundPickerRow$Upload extends SoundPickerRow {
  /// Adds a tone.
  const SoundPickerRow$Upload();
}

/// See [SoundPickerRow.volume].
final class SoundPickerRow$Volume extends SoundPickerRow {
  /// Sets the volume.
  const SoundPickerRow$Volume();
}

/// See [SoundPickerRow.failed].
final class SoundPickerRow$Failed extends SoundPickerRow {
  /// The tones could not be loaded.
  const SoundPickerRow$Failed();
}

/// A section with the rows it has now.
@immutable
final class SoundPickerSection extends Equatable {
  /// [rows] by [spec].
  const SoundPickerSection(this.spec, this.rows);

  /// What it is made by.
  final SoundPickerSectionSpec spec;

  /// Its rows, never empty.
  final List<SoundPickerRow> rows;

  /// The sections of [state], each by its spec. A section with nothing in it
  /// is left out; the row that loads again stands where the user's tones do.
  static List<SoundPickerSection> of(
    List<SoundPickerSectionSpec> specs,
    SoundPickerState state, {
    required bool canUpload,
    required bool hasVolume,
  }) => [
    for (final spec in specs)
      if (_rowsOf(spec, state, canUpload: canUpload, hasVolume: hasVolume)
          case final rows when rows.isNotEmpty)
        SoundPickerSection(spec, rows),
  ];

  static List<SoundPickerRow> _rowsOf(
    SoundPickerSectionSpec spec,
    SoundPickerState state, {
    required bool canUpload,
    required bool hasVolume,
  }) => [
    for (final kind in spec.rows)
      ...switch (kind) {
        SoundPickerRowKind.standard => const [
          SoundPickerRow.choice(NoticeSound.standard()),
        ],
        SoundPickerRowKind.none => const [
          SoundPickerRow.choice(NoticeSound.none()),
        ],
        SoundPickerRowKind.account => [
          ..._tonesOf(state, NoticeToneOrigin.account),
          if (state is SoundPickerState$Failed) const SoundPickerRow.failed(),
        ],
        SoundPickerRowKind.builtIn => _tonesOf(state, NoticeToneOrigin.builtIn),
        SoundPickerRowKind.system => _tonesOf(state, NoticeToneOrigin.system),
        SoundPickerRowKind.upload => [
          if (canUpload) const SoundPickerRow.upload(),
        ],
        SoundPickerRowKind.volume => [
          if (hasVolume) const SoundPickerRow.volume(),
        ],
      },
  ];

  static Iterable<SoundPickerRow> _tonesOf(
    SoundPickerState state,
    NoticeToneOrigin origin,
  ) => [
    for (final tone in state.tones)
      if (tone.origin == origin)
        SoundPickerRow.choice(NoticeSound.tone(tone.id), tone: tone),
  ];

  @override
  List<Object?> get props => [spec, rows];
}
