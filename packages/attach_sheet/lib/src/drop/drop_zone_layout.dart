import 'package:attach_sheet/src/drop/drop_content.dart';
import 'package:attach_sheet/src/drop/drop_zone.dart';
import 'package:attach_sheet/src/policy/drop_zone_policy.dart';
import 'package:attach_sheet/src/policy/drop_zone_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mpx_library/mpx_library.dart';

/// The drop zones of one drag and where they lie in the region: which one is
/// under the pointer, and which one takes the drop. No widgets: a host that
/// draws its own cards over an `IntakeDropRegion` asks the same.
@immutable
final class DropZoneLayout {
  /// The [zones] and their [cards], in the same order.
  const DropZoneLayout(this.zones, this.cards);

  /// The zones [policy] gives a drag of [offer], laid out by [style] in a
  /// region of [size].
  factory DropZoneLayout.of(
    DropOffer offer, {
    required Size size,
    required DropZonePolicy policy,
    required DropZoneStyle style,
    required AttachDropStrings strings,
    int? maxFileBytes,
  }) {
    final zones = policy.zonesFor(
      DropContent.of(offer, maxFileBytes: maxFileBytes),
      offer: offer,
      strings: strings,
    );
    return DropZoneLayout(zones, style.cardsIn(size, zones.length));
  }

  /// The zones, from the top down.
  final List<DropZone> zones;

  /// The card of each zone, local to the region.
  final List<Rect> cards;

  /// The zone whose card is at [position]; null in a gap or at the edges, and
  /// where the platform did not tell where.
  DropZone? zoneAt(Offset? position) {
    if (position == null) return null;
    final index = cards.indexWhere((card) => card.contains(position));
    return index < 0 ? null : zones[index];
  }

  /// Whether a drag at [position] would be taken: over a card, or anywhere
  /// with cards while the platform does not tell where.
  bool takesAt(Offset? position) =>
      position == null ? zones.isNotEmpty : zoneAt(position) != null;

  /// The zone that takes [files] let go at [position]. Not told where, they
  /// go as media when one of them is a photo or a video.
  DropZone? zoneOf(Offset? position, List<IntakeFile> files) {
    if (position != null) return zoneAt(position);
    final meaning = files.any(_isMedia) ? DropMeaning.media : DropMeaning.files;
    return zones.where((zone) => zone.meaning == meaning).firstOrNull ??
        zones.firstOrNull;
  }

  static bool _isMedia(IntakeFile file) =>
      switch (IntakeKind.classify(mimeType: file.mimeType, name: file.name)) {
        IntakeKind.photo || IntakeKind.video || IntakeKind.animation => true,
        IntakeKind.audio || IntakeKind.file => false,
      };

  @override
  bool operator ==(Object other) =>
      other is DropZoneLayout &&
      listEquals(other.zones, zones) &&
      listEquals(other.cards, cards);

  @override
  int get hashCode => Object.hash(Object.hashAll(zones), Object.hashAll(cards));
}
