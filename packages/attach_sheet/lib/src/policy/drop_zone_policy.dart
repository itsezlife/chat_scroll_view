import 'package:attach_sheet/src/drop/drop_content.dart';
import 'package:attach_sheet/src/drop/drop_zone.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:meta/meta.dart';
import 'package:mpx_library/mpx_library.dart';

/// Which **drop zones** a drag gets, by what it carries.
///
/// One preset per place that shows the cards. Not sealed: a host changes one
/// case by extending a preset and overriding [zonesFor], which calls `super`
/// for the rest.
///
/// Not there: a card that sends files or a folder as one archive, and a
/// change of the cards by the keyboard's modifiers, which the platforms do
/// not tell during a drag.
@immutable
abstract base class DropZonePolicy {
  /// A policy; for subclasses.
  const DropZonePolicy();

  /// No cards, and the pointer shows that nothing is taken: where the user
  /// may not send, or is recording.
  const factory DropZonePolicy.none() = DropZonePolicy$None;

  /// A chat on the desktop; see [DropZonePolicy$Desktop].
  const factory DropZonePolicy.desktop() = DropZonePolicy$Desktop;

  /// A chat in a browser; see [DropZonePolicy$Web].
  const factory DropZonePolicy.web() = DropZonePolicy$Web;

  /// An open confirm box on the desktop; see [DropZonePolicy$OpenBox].
  const factory DropZonePolicy.openBox({required bool sendsMedia}) =
      DropZonePolicy$OpenBox;

  /// An open confirm box in a browser; see [DropZonePolicy$OpenBoxWeb].
  const factory DropZonePolicy.openBoxWeb() = DropZonePolicy$OpenBoxWeb;

  /// A chat while a message is edited; see [DropZonePolicy$Edit].
  const factory DropZonePolicy.edit([DropZonePolicy chat]) =
      DropZonePolicy$Edit;

  /// The cards of a drag of [content], from the top down; empty for none.
  /// [offer] is what [content] was read from.
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  });
}

/// [DropZonePolicy.none].
final class DropZonePolicy$None extends DropZonePolicy {
  /// No cards.
  const DropZonePolicy$None();

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) => const [];
}

/// The desktop's cards: what may go two ways gets two, as files above and as
/// media below; anything else one. What is not told yet gets two neutral
/// ones.
base class DropZonePolicy$Desktop extends DropZonePolicy {
  /// The desktop's cards.
  const DropZonePolicy$Desktop();

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) => switch (content) {
    DropContent.none => const [],
    DropContent.bitmap => [_DesktopZones.picture(strings)],
    DropContent.folder => [_DesktopZones.folder(strings)],
    DropContent.photos => [
      DropZone(
        id: DropZoneId.files,
        title: strings.imagesHere,
        subtitle: strings.toSendUncompressed,
        meaning: DropMeaning.files,
      ),
      DropZone(
        id: DropZoneId.media,
        title: strings.photosHere,
        subtitle: strings.toSendQuick,
        meaning: DropMeaning.media,
      ),
    ],
    DropContent.media => [
      _DesktopZones.documents(strings),
      DropZone(
        id: DropZoneId.media,
        title: strings.mediaHere,
        subtitle: strings.toSendAsMedia,
        meaning: DropMeaning.media,
      ),
    ],
    DropContent.files || DropContent.file => [_DesktopZones.documents(strings)],
    DropContent.unknown => [
      _DesktopZones.documents(strings),
      DropZone(
        id: DropZoneId.media,
        title: strings.filesHere,
        subtitle: strings.toSendQuick,
        meaning: DropMeaning.media,
      ),
    ],
  };
}

/// An open box's one card on the desktop, in the way the box sends now.
base class DropZonePolicy$OpenBox extends DropZonePolicy {
  /// The card of a box that sends photos and videos as media, or not.
  const DropZonePolicy$OpenBox({required this.sendsMedia});

  /// Whether the box sends photos and videos as media.
  final bool sendsMedia;

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) => switch (content) {
    DropContent.none => const [],
    DropContent.folder => [_DesktopZones.folder(strings)],
    DropContent.bitmap ||
    DropContent.photos ||
    DropContent.media when sendsMedia => [_DesktopZones.picture(strings)],
    _ => [_DesktopZones.documents(strings)],
  };

  @override
  bool operator ==(Object other) =>
      other is DropZonePolicy$OpenBox &&
      other.runtimeType == runtimeType &&
      other.sendsMedia == sendsMedia;

  @override
  int get hashCode => Object.hash(runtimeType, sendsMedia);
}

/// The web's cards: one title, "without compression" above and "in a quick
/// way" below. The second shows where there is a photo or a video, or where
/// the browser tells nothing.
base class DropZonePolicy$Web extends DropZonePolicy {
  /// The web's cards.
  const DropZonePolicy$Web();

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) {
    if (content == DropContent.none) return const [];
    final items = offer.items;
    final hasMedia =
        items == null ||
        items.any(
          (item) => switch (item.kind) {
            IntakeKind.photo ||
            IntakeKind.video ||
            IntakeKind.animation => true,
            IntakeKind.audio || IntakeKind.file || null => false,
          },
        );
    return [
      if (content != DropContent.bitmap)
        DropZone(
          id: DropZoneId.files,
          title: strings.filesHereToSend,
          subtitle: strings.uncompressed,
          meaning: DropMeaning.files,
        ),
      if (hasMedia)
        DropZone(
          id: DropZoneId.media,
          title: strings.filesHereToSend,
          subtitle: strings.quickly,
          meaning: DropMeaning.media,
        ),
    ];
  }
}

/// The web's one "Add items" card over an open box.
base class DropZonePolicy$OpenBoxWeb extends DropZonePolicy {
  /// The card.
  const DropZonePolicy$OpenBoxWeb();

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) => [
    if (content != DropContent.none)
      DropZone(
        id: DropZoneId.add,
        title: strings.addItems(offer.count),
        meaning: DropMeaning.add,
      ),
  ];
}

/// The cards while a message is edited: those of [chat], but for a folder,
/// which no message can hold.
///
/// Several files keep their cards: one file takes the place of a message's
/// media, and the host says so at the drop rather than take the first.
base class DropZonePolicy$Edit extends DropZonePolicy {
  /// The cards of [chat] for an edit.
  const DropZonePolicy$Edit([this.chat = const DropZonePolicy$Desktop()]);

  /// The cards without an edit.
  final DropZonePolicy chat;

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) => content == DropContent.folder
      ? const []
      : chat.zonesFor(content, offer: offer, strings: strings);
}

// The cards more than one desktop preset shows.
abstract final class _DesktopZones {
  static DropZone documents(AttachDropStrings strings) => DropZone(
    id: DropZoneId.files,
    title: strings.filesHere,
    subtitle: strings.toSendAsFiles,
    meaning: DropMeaning.files,
  );

  static DropZone folder(AttachDropStrings strings) => DropZone(
    id: DropZoneId.folder,
    title: strings.folderHere,
    subtitle: strings.toSendFolderFiles,
    meaning: DropMeaning.files,
  );

  static DropZone picture(AttachDropStrings strings) => DropZone(
    id: DropZoneId.media,
    title: strings.imagesHere,
    subtitle: strings.toSendQuick,
    meaning: DropMeaning.media,
  );
}
