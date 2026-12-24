import 'package:mpx_library/mpx_library.dart';

/// What a drag carries as a whole, which decides the cards it gets.
enum DropContent {
  /// Nothing to take: a link, a text, a folder among other things, something
  /// that is no file beside files, or a file over the size limit.
  none,

  /// Files, but not told (or not told yet) of which kind.
  unknown,

  /// A picture without a file, as a browser drags one.
  bitmap,

  /// One folder.
  folder,

  /// Still pictures only.
  photos,

  /// Photos, videos and animations.
  media,

  /// Several files, not all of them media.
  files,

  /// One file that is no media.
  file;

  /// What [offer] carries. Nothing is guessed: one item whose kind the
  /// platform does not tell makes the whole [unknown]. A file known to be
  /// over [maxFileBytes] makes it [none].
  factory DropContent.of(DropOffer offer, {int? maxFileBytes}) {
    final items = offer.items ?? const [];
    if (items.isEmpty) return offer.hasFiles ? unknown : none;
    if (items.any((item) => !item.isLocalFile)) {
      return items.every(
            (item) => !item.isLocalFile && item.kind == IntakeKind.photo,
          )
          ? bitmap
          : none;
    }
    if (items.any((item) => item.isFolder ?? false)) {
      return items.length == 1 ? folder : none;
    }
    if (maxFileBytes != null &&
        items.any((item) => (item.size ?? 0) > maxFileBytes)) {
      return none;
    }
    final kinds = {for (final item in items) item.kind};
    if (kinds.contains(null)) return unknown;
    if (kinds.every((kind) => kind == IntakeKind.photo)) return photos;
    if (kinds.every(_isMedia)) return media;
    return items.length > 1 ? files : file;
  }

  static bool _isMedia(IntakeKind? kind) => switch (kind) {
    IntakeKind.photo || IntakeKind.video || IntakeKind.animation => true,
    IntakeKind.audio || IntakeKind.file || null => false,
  };
}
