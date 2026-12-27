import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/sync/message_preview.dart';
import 'package:meta/meta.dart';

/// What the text of a song's preview is.
enum SongPreviewText {
  /// "performer – title".
  performerThenTitle,

  /// "title – performer".
  titleThenPerformer,

  /// The message's caption; without one the place shows the kind's word.
  caption,
}

/// How a voice message's or a round video's caption stands in its preview.
enum RecordingCaption {
  /// Alone: the caption is the whole line.
  alone,

  /// After the kind's small glyph, which stands for its word.
  afterGlyph,

  /// After the kind's word and a comma.
  afterWord,
}

/// The words a song's preview takes for a missing tag, in the user's
/// language ("Unknown title", "Unknown artist"); either may be left out, and
/// the tag then is.
typedef SongWords = ({String? title, String? performer});

/// How one place (a chat list row, a reply header) shows a message of audio.
///
/// [MessagePreview.of] reads the parts that decide what the preview holds
/// ([song], [separator], the thumbs); the place that draws it reads the rest.
/// Neither ever shows a duration.
@immutable
final class MessagePreviewForm {
  /// A form of the given parts.
  const MessagePreviewForm({
    this.song = SongPreviewText.performerThenTitle,
    this.separator = ' – ',
    this.namesMissingTitle = false,
    this.namesMissingPerformer = false,
    this.recordingCaption = RecordingCaption.alone,
    this.glyphs = const {},
    this.forwardedVoiceGlyph = true,
    this.songThumb = false,
    this.viewOnceThumb = true,
    this.namesViewOnce = false,
    this.marksUnlistened = false,
  });

  /// "performer – title" else the file name, a caption alone, no glyph.
  static const MessagePreviewForm standard = MessagePreviewForm();

  /// What a song's text is.
  final SongPreviewText song;

  /// What stands between a song's two names.
  final String separator;

  /// Whether a missing title is said ([SongWords]) rather than left out.
  final bool namesMissingTitle;

  /// Whether a missing performer is said rather than left out.
  final bool namesMissingPerformer;

  /// How a caption stands with a voice message or a round video.
  final RecordingCaption recordingCaption;

  /// The kinds whose small glyph is shown before the text.
  final Set<MessagePreviewKind> glyphs;

  /// Whether a forwarded voice message keeps its glyph.
  final bool forwardedVoiceGlyph;

  /// Whether a song shows its cover.
  final bool songThumb;

  /// Whether a round video that can be seen once shows its picture.
  final bool viewOnceThumb;

  /// Whether a recording that can be opened once has a word of its own.
  final bool namesViewOnce;

  /// Whether a voice message not listened to yet carries a dot.
  final bool marksUnlistened;

  /// Whether the glyph of [kind] stands before the text; [forwarded] for a
  /// message forwarded from elsewhere.
  bool showsGlyph(MessagePreviewKind kind, {bool forwarded = false}) =>
      glyphs.contains(kind) &&
      (!forwarded || forwardedVoiceGlyph || kind != MessagePreviewKind.voice);

  /// The text of the song [item]: its two names in the order of [song], one
  /// of them alone when the other is missing, else the file name, else
  /// empty. [words] stand for the missing ones the form names.
  ///
  /// For [SongPreviewText.caption] the names read performer first; the
  /// caller shows the caption instead.
  String songLine(MediaItem item, {SongWords? words}) {
    final (title, performer) = switch (item.audio) {
      AudioDetails$Track(:final title, :final performer) => (
        _filled(title),
        _filled(performer),
      ),
      _ => (null, null),
    };
    final fileName = _filled(item.descriptor.fileName);
    if (title == null && performer == null && fileName != null) {
      return fileName;
    }
    final names = [
      performer ?? (namesMissingPerformer ? words?.performer : null),
      title ?? (namesMissingTitle ? words?.title : null),
    ];
    return (song == SongPreviewText.titleThenPerformer ? names.reversed : names)
        .nonNulls
        .join(separator);
  }

  /// Whether [item]'s picture is one of the preview's thumbs.
  bool showsThumb(MediaItem item) => switch (item.kind) {
    MediaItemKind.round => viewOnceThumb || !item.lifetime.isLimited,
    MediaItemKind.audio => songThumb,
    final kind => kind.isPicture,
  };

  static String? _filled(String? text) =>
      text == null || text.trim().isEmpty ? null : text;
}

/// How each platform previews a message of audio, in the chat list and in a
/// reply.
///
/// In the chat list:
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Glyph before the text | a song's | a voice's (not a forwarded one's), a song's | a song's | a song's |
/// | A recording's caption | after the glyph | after the glyph | after the word | after the word |
/// | A song | "performer - title", missing ones named | "title — performer" | "performer – title", a missing title named | "title - performer" |
/// | A song's cover | no | yes | no | no |
/// | A round video's picture | yes | not when seen once | yes | yes |
/// | A word for one opened once | yes | no | yes | yes |
/// | A dot when not listened to | no | no | yes | no |
///
/// A reply differs in:
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Glyph before the text | none | none | none | a song's |
/// | A recording's caption | alone | alone | after the word | after the word |
/// | A song | its caption, else its word | the same | the same | the same |
/// | A song's cover | no | yes | yes | no |
///
/// The words themselves ("Voice message", "Unknown artist") are the
/// presentation's, in its language. A platform value is a preset, never a
/// fork: a host with another design gives its own forms.
@immutable
final class MessagePreviewPolicy {
  /// A policy of one form per place.
  const MessagePreviewPolicy({
    this.chatList = MessagePreviewForm.standard,
    this.reply = MessagePreviewForm.standard,
  });

  /// See the tables.
  static const MessagePreviewPolicy android = MessagePreviewPolicy(
    chatList: MessagePreviewForm(
      separator: ' - ',
      namesMissingTitle: true,
      namesMissingPerformer: true,
      recordingCaption: RecordingCaption.afterGlyph,
      glyphs: {MessagePreviewKind.music},
      namesViewOnce: true,
    ),
    reply: MessagePreviewForm(
      song: SongPreviewText.caption,
      namesViewOnce: true,
    ),
  );

  /// See the tables.
  static const MessagePreviewPolicy ios = MessagePreviewPolicy(
    chatList: MessagePreviewForm(
      song: SongPreviewText.titleThenPerformer,
      separator: ' — ',
      recordingCaption: RecordingCaption.afterGlyph,
      glyphs: {MessagePreviewKind.voice, MessagePreviewKind.music},
      forwardedVoiceGlyph: false,
      songThumb: true,
      viewOnceThumb: false,
    ),
    reply: MessagePreviewForm(
      song: SongPreviewText.titleThenPerformer,
      separator: ' — ',
      songThumb: true,
      viewOnceThumb: false,
    ),
  );

  /// See the tables.
  static const MessagePreviewPolicy desktop = MessagePreviewPolicy(
    chatList: MessagePreviewForm(
      namesMissingTitle: true,
      recordingCaption: RecordingCaption.afterWord,
      glyphs: {MessagePreviewKind.music},
      namesViewOnce: true,
      marksUnlistened: true,
    ),
    reply: MessagePreviewForm(
      namesMissingTitle: true,
      recordingCaption: RecordingCaption.afterWord,
      songThumb: true,
      namesViewOnce: true,
      marksUnlistened: true,
    ),
  );

  /// See the tables.
  static const MessagePreviewPolicy web = MessagePreviewPolicy(
    chatList: _webForm,
    reply: _webForm,
  );

  static const MessagePreviewForm _webForm = MessagePreviewForm(
    song: SongPreviewText.titleThenPerformer,
    separator: ' - ',
    recordingCaption: RecordingCaption.afterWord,
    glyphs: {MessagePreviewKind.music},
    namesViewOnce: true,
  );

  /// A chat list row's.
  final MessagePreviewForm chatList;

  /// A reply header's, and the reply bar's over the composer.
  final MessagePreviewForm reply;
}
