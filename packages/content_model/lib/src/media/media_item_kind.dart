import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:meta/meta.dart';

/// What a media item of a message is shown as.
///
/// Set by the host, which knows how the item was sent: a photo sent as a
/// file is a [file]. [fromDescriptor] gives a default for a host that does
/// not care. Photos, videos and animations draw as boxes; audio, files and
/// custom kinds draw as rows, a voice message as a row of its own and a round
/// video as a circle.
///
/// Open to kinds this package does not know, as [SemanticKind] and
/// [MediaForm] are: [fromValue] reads an unknown string as [custom] with
/// that tag rather than failing, so a newer host or an older stored record
/// still shows its item (as a file row). Equal by [value].
@immutable
final class MediaItemKind {
  const MediaItemKind._(this.value);

  /// A kind this package does not name, written as [tag].
  ///
  /// [tag] is not empty and is none of the built-in kinds' values.
  const MediaItemKind.custom(String tag)
    : assert(tag != '', 'A custom kind needs a tag.'),
      assert(
        tag != 'photo' &&
            tag != 'video' &&
            tag != 'animation' &&
            tag != 'voice' &&
            tag != 'audio' &&
            tag != 'round' &&
            tag != 'file',
        'A custom kind does not reuse a built-in value.',
      ),
      value = tag;

  /// The kind written as [value]: a built-in kind, or [custom] with [value]
  /// as its tag. A missing or empty value is a [file].
  ///
  /// Never throws; an unknown value is an expected input.
  factory MediaItemKind.fromValue(String? value) {
    if (value == null || value.isEmpty) return file;
    for (final kind in builtIns) {
      if (kind.value == value) return kind;
    }
    return MediaItemKind.custom(value);
  }

  /// The default kind of [descriptor]'s content.
  ///
  /// A GIF is an [animation] whatever its form (a GIF is often sent as a
  /// video clip). Otherwise the media form decides when it names a still,
  /// an animated image or a video; failing that, the MIME type's class
  /// (`image/gif` is an animation, `image/*` a photo, `video/*` a video).
  /// Anything else, or nothing known, is a [file]. Audio is a [file] here
  /// too: which files are music differs per platform, and a voice message is
  /// known only by its sender's mark, so `MusicPolicy.kindOf` decides those.
  factory MediaItemKind.fromDescriptor(ContentDescriptor descriptor) {
    if (descriptor.semanticKind == SemanticKind.gif) return animation;
    switch (descriptor.mediaForm) {
      case MediaForm.still || MediaForm.vectorImage:
        return photo;
      case MediaForm.animatedImage:
        return animation;
      case MediaForm.video:
        return video;
      case MediaForm.glyph || MediaForm.vectorAnimation || MediaForm.unknown:
        break;
    }
    return _fromMimeType(descriptor.mimeType);
  }

  static MediaItemKind _fromMimeType(String? mimeType) {
    if (mimeType == null) return file;
    final type = mimeType.split(';').first.trim().toLowerCase();
    if (type == 'image/gif') return animation;
    return switch (type.split('/')) {
      ['image', _] => photo,
      ['video', _] => video,
      _ => file,
    };
  }

  /// A still image.
  static const photo = MediaItemKind._('photo');

  /// A video clip.
  static const video = MediaItemKind._('video');

  /// A GIF: a short silent loop, whether an animated image or a video clip.
  static const animation = MediaItemKind._('animation');

  /// A voice message: a recording played in the chat, shown by its waveform.
  static const voice = MediaItemKind._('voice');

  /// An audio file with a title and a performer. Laid out as a file's row,
  /// and grouped with other audio.
  static const audio = MediaItemKind._('audio');

  /// A round video message: a square clip shown as a circle.
  static const round = MediaItemKind._('round');

  /// A file, shown as a row with its name and size.
  static const file = MediaItemKind._('file');

  /// The kinds this package names, in a fixed order.
  static const List<MediaItemKind> builtIns = [
    photo,
    video,
    animation,
    voice,
    audio,
    round,
    file,
  ];

  /// The stable string for storage and host interchange.
  final String value;

  /// Whether this is a [custom] kind rather than a built-in one.
  bool get isCustom => !builtIns.contains(this);

  /// Whether this is a picture: a [photo], [video] or [animation], drawn as
  /// a box of its own aspect and paged together in a viewer. The other kinds
  /// are not, a [round] among them: it plays in its row and no viewer pages
  /// it.
  bool get isPicture => this == photo || this == video || this == animation;

  /// Whether items of this kind play: a [video], an [animation], a [voice],
  /// an [audio] or a [round].
  bool get plays =>
      this == video ||
      this == animation ||
      this == voice ||
      this == audio ||
      this == round;

  @override
  bool operator ==(Object other) =>
      other is MediaItemKind && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() =>
      isCustom ? 'MediaItemKind.custom($value)' : 'MediaItemKind.$value';
}
