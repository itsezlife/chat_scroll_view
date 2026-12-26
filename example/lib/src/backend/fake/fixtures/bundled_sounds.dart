import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One recording of [BundledSounds]: a voice, a piece of music or a round
/// video in the app bundle, standing in for a file a backend serves.
@immutable
final class BundledSound implements BundledItem {
  const BundledSound._voice(
    this.name, {
    required this.byteSize,
    required this.duration,
    required List<int> peaks,
  }) : kind = MediaItemKind.voice,
       mimeType = 'audio/ogg',
       _extension = 'ogg',
       _peaks = peaks,
       _title = null,
       _side = null;

  const BundledSound._track(
    this.name, {
    required this.byteSize,
    required this.duration,
    required String title,
  }) : kind = MediaItemKind.audio,
       mimeType = 'audio/mpeg',
       _extension = 'mp3',
       _peaks = null,
       _title = title,
       _side = null;

  const BundledSound._round(
    this.name, {
    required this.byteSize,
    required this.duration,
  }) : kind = MediaItemKind.round,
       mimeType = 'video/mp4',
       _extension = 'mp4',
       _peaks = null,
       _title = null,
       _side = 400;

  static const String _performer = 'The Sine Waves';

  /// The file's name, without its extension.
  final String name;

  /// What a message shows it as.
  final MediaItemKind kind;

  /// Its media type.
  final String mimeType;

  /// Its size in bytes, as the server would say.
  final int byteSize;

  /// How long it plays.
  final Duration duration;

  final String _extension;
  final List<int>? _peaks;
  final String? _title;
  final int? _side;

  String get _fileName => '$name.$_extension';

  /// The waveform of a voice, the tags of a piece of music; null for a round
  /// video.
  AudioDetails? get audio => switch ((_peaks, _title)) {
    (final peaks?, _) => AudioDetails.voice(Waveform.fromPeaks(peaks)),
    (_, final title?) => AudioDetails.track(
      title: title,
      performer: _performer,
    ),
    _ => null,
  };

  @override
  ContentKey get key => ContentKey.document('demo-sound:$name');

  @override
  ContentDescriptor get descriptor => ContentDescriptor(
    key: key,
    mediaForm: _side == null ? MediaForm.unknown : MediaForm.video,
    size: switch (_side) {
      final side? => ContentSize(side, side),
      null => null,
    },
    duration: duration,
    byteSize: byteSize,
    mimeType: mimeType,
    // A voice and a round video have no name for people.
    fileName: _title == null ? null : _fileName,
  );

  @override
  String get assetPath => 'assets/sounds/$_fileName';
}

/// The recordings the demo's messages play, computed for it
/// (`assets/sounds/README.md`): no one's voice, music or face.
abstract final class BundledSounds {
  /// A voice of four seconds.
  static const hello = BundledSound._voice(
    'hello',
    byteSize: 7708,
    duration: Duration(seconds: 4),
    peaks: [
      23,
      27,
      24,
      3,
      14,
      24,
      27,
      27,
      22,
      10,
      15,
      21,
      26,
      26,
      26,
      24,
      17,
      8,
      9,
      21,
      29,
      31,
      31,
      28,
      21,
      8,
      0,
      0,
      0,
      0,
      0,
      9,
      31,
      31,
      13,
      8,
      13,
      13,
      13,
      9,
      0,
      9,
      13,
      13,
      10,
      6,
      21,
      21,
      9,
      5,
      8,
      10,
      11,
      11,
      10,
      9,
      7,
      3,
      0,
      10,
      15,
      18,
      18,
      18,
      15,
      8,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      6,
      24,
      29,
      29,
      23,
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      4,
      10,
      13,
      14,
      14,
      11,
      6,
      9,
    ],
  );

  /// A voice of nine seconds.
  static const answer = BundledSound._voice(
    'answer',
    byteSize: 17094,
    duration: Duration(seconds: 9),
    peaks: [
      16,
      16,
      27,
      27,
      24,
      27,
      27,
      17,
      28,
      28,
      17,
      26,
      25,
      15,
      19,
      9,
      17,
      17,
      11,
      0,
      0,
      0,
      0,
      8,
      10,
      10,
      6,
      18,
      22,
      22,
      15,
      20,
      21,
      13,
      23,
      28,
      26,
      5,
      0,
      0,
      0,
      0,
      28,
      30,
      0,
      0,
      0,
      0,
      5,
      25,
      27,
      23,
      31,
      30,
      13,
      14,
      9,
      9,
      7,
      18,
      19,
      18,
      5,
      0,
      0,
      0,
      8,
      7,
      8,
      9,
      6,
      0,
      0,
      0,
      8,
      16,
      16,
      15,
      7,
      20,
      21,
      15,
      18,
      25,
      23,
      14,
      20,
      21,
      17,
      14,
      22,
      22,
      18,
      24,
      23,
      5,
      9,
      9,
      7,
      13,
    ],
  );

  /// A voice of twenty one seconds.
  static const plan = BundledSound._voice(
    'plan',
    byteSize: 38032,
    duration: Duration(seconds: 21),
    peaks: [
      9,
      8,
      15,
      18,
      18,
      20,
      19,
      20,
      21,
      20,
      0,
      0,
      26,
      16,
      14,
      0,
      0,
      25,
      19,
      8,
      7,
      18,
      14,
      13,
      14,
      0,
      15,
      19,
      12,
      12,
      27,
      13,
      10,
      28,
      12,
      25,
      22,
      12,
      11,
      10,
      25,
      17,
      0,
      14,
      19,
      18,
      13,
      18,
      20,
      17,
      18,
      31,
      0,
      0,
      10,
      13,
      14,
      17,
      12,
      15,
      25,
      25,
      17,
      16,
      31,
      25,
      15,
      0,
      5,
      17,
      14,
      12,
      17,
      23,
      0,
      26,
      26,
      26,
      27,
      0,
      0,
      19,
      21,
      19,
      9,
      31,
      30,
      20,
      19,
      0,
      18,
      25,
      17,
      0,
      0,
      18,
      16,
      20,
      24,
      24,
    ],
  );

  /// A piece of forty eight seconds.
  static const morning = BundledSound._track(
    'morning',
    byteSize: 384479,
    duration: Duration(seconds: 48),
    title: 'Morning Steps',
  );

  /// A piece of forty seconds.
  static const evening = BundledSound._track(
    'evening',
    byteSize: 320543,
    duration: Duration(seconds: 40),
    title: 'Evening Steps',
  );

  /// A round video of eight seconds.
  static const sunrise = BundledSound._round(
    'sunrise',
    byteSize: 104447,
    duration: Duration(seconds: 8),
  );

  /// A round video of fourteen seconds.
  static const tide = BundledSound._round(
    'tide',
    byteSize: 167461,
    duration: Duration(seconds: 14),
  );

  /// All of them.
  static const List<BundledSound> all = [
    hello,
    answer,
    plan,
    morning,
    evening,
    sunrise,
    tide,
  ];
}
