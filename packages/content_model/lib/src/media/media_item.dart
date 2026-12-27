import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item_id.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/media/media_lifetime.dart';
import 'package:meta/meta.dart';

/// One piece of media a message shows: an attachment, or a link preview's
/// photo or embedded media.
///
/// The unit every media surface takes (layout, cells, state, the outbox, the
/// picker). It names no message, so a row can show items from several.
/// Equal by value.
@immutable
final class MediaItem {
  /// An item [id] showing [descriptor]'s content.
  ///
  /// [kind] defaults to [MediaItemKind.fromDescriptor]; a host that knows
  /// how the item was sent passes it, and it wins (a photo sent as a file is
  /// [MediaItemKind.file]). With [audio] details and no kind it is theirs: a
  /// [MediaItemKind.voice] or a [MediaItemKind.audio].
  ///
  /// Throws an [ArgumentError] when [audio] is not [kind]'s: a voice carries
  /// [AudioDetails.voice], an audio file [AudioDetails.track], and no other
  /// kind carries any.
  MediaItem({
    required this.id,
    required this.descriptor,
    MediaItemKind? kind,
    this.spoiler = false,
    this.lifetime = MediaLifetime.none,
    this.audio,
  }) : kind =
           kind ??
           switch (audio) {
             AudioDetails$Voice() => MediaItemKind.voice,
             AudioDetails$Track() => MediaItemKind.audio,
             null => MediaItemKind.fromDescriptor(descriptor),
           } {
    final fits = switch (audio) {
      AudioDetails$Voice() => this.kind == MediaItemKind.voice,
      AudioDetails$Track() => this.kind == MediaItemKind.audio,
      null => true,
    };
    if (!fits) {
      throw ArgumentError.value(audio, 'audio', 'is not of ${this.kind}');
    }
  }

  /// The item's identity in the chat.
  final MediaItemId id;

  /// What is known about the content the item shows.
  final ContentDescriptor descriptor;

  /// What the item is shown as.
  final MediaItemKind kind;

  /// Whether the item is hidden behind a spoiler until revealed. Per item: an
  /// album may hide some of its media and not others.
  final bool spoiler;

  /// How long the item can be seen or heard once opened.
  final MediaLifetime lifetime;

  /// Whether the item is a picture nobody sees until they open it: it goes
  /// after that. No place shows it or its caption beside its own row, and
  /// the row shows it veiled.
  bool get isVeiled => lifetime.isLimited && kind.isPicture;

  /// What only audio has (a waveform, or a title and a performer); null for
  /// an item that is not audio, and for audio nothing more is known of.
  final AudioDetails? audio;

  @override
  bool operator ==(Object other) =>
      other is MediaItem &&
      other.id == id &&
      other.descriptor == descriptor &&
      other.kind == kind &&
      other.spoiler == spoiler &&
      other.lifetime == lifetime &&
      other.audio == audio;

  @override
  int get hashCode =>
      Object.hash(id, descriptor, kind, spoiler, lifetime, audio);

  @override
  String toString() =>
      'MediaItem($id, $kind${spoiler ? ', spoiler' : ''}'
      '${lifetime.isLimited ? ', $lifetime' : ''})';
}
