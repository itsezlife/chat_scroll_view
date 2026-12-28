import 'package:chrome_foundation/src/header/header_panel_kind.dart';
import 'package:chrome_foundation/src/header/header_panel_row.dart';
import 'package:chrome_foundation/src/motion/header_panel_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The rules of a header panel stack: the [order] of its rows, which kinds
/// share a [places] entry, the [motion], and the room around the rows.
///
/// A value: the presets are the platforms' ([HeaderPanelPolicy.chat] and
/// [HeaderPanelPolicy.list]); a host changes one ([copyWith],
/// [withKind]) or gives its own.
@immutable
final class HeaderPanelPolicy {
  /// A policy with every rule given.
  const HeaderPanelPolicy({
    required this.order,
    required this.motion,
    this.places = const [],
    this.padding = EdgeInsets.zero,
  });

  /// The stack of a chat on [platform]; [web] is the browser on any
  /// platform.
  factory HeaderPanelPolicy.chat(
    TargetPlatform platform, {
    bool web = kIsWeb,
  }) => web
      ? webApp
      : switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => androidChat,
          TargetPlatform.iOS => iOSChat,
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => desktop,
        };

  /// The stack of a chat list on [platform]. On the desktop and the web the
  /// rows are the window's, the same over a list and a chat.
  factory HeaderPanelPolicy.list(
    TargetPlatform platform, {
    bool web = kIsWeb,
  }) => web
      ? webApp
      : switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => androidList,
          TargetPlatform.iOS => iOSList,
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => desktop,
        };

  /// A chat on Android: what plays stands under the pinned message.
  static const HeaderPanelPolicy androidChat = HeaderPanelPolicy(
    order: [
      HeaderPanelKind.pinned,
      HeaderPanelKind.report,
      HeaderPanelKind.requests,
      HeaderPanelKind.restartTopic,
      ..._androidPlace,
      HeaderPanelKind.liveLocation,
      HeaderPanelKind.bots,
      HeaderPanelKind.hint,
      HeaderPanelKind.ad,
      HeaderPanelKind.notice,
      HeaderPanelKind.translate,
    ],
    places: [_androidPlace],
    motion: HeaderPanelMotion.android,
    padding: EdgeInsets.all(7),
  );

  /// The chat list on Android.
  static const HeaderPanelPolicy androidList = HeaderPanelPolicy(
    order: [
      HeaderPanelKind.tabs,
      HeaderPanelKind.notice,
      HeaderPanelKind.requests,
      ..._androidPlace,
      HeaderPanelKind.liveLocation,
    ],
    places: [_androidPlace],
    motion: HeaderPanelMotion.android,
    padding: EdgeInsets.symmetric(horizontal: 11, vertical: 7),
  );

  /// A chat on iOS: what plays stands over the pinned message.
  static const HeaderPanelPolicy iOSChat = HeaderPanelPolicy(
    order: [
      HeaderPanelKind.topics,
      HeaderPanelKind.listening,
      HeaderPanelKind.playing,
      HeaderPanelKind.liveLocation,
      HeaderPanelKind.groupCall,
      HeaderPanelKind.ad,
      HeaderPanelKind.pinned,
      HeaderPanelKind.report,
      HeaderPanelKind.requests,
      HeaderPanelKind.fee,
      HeaderPanelKind.translate,
    ],
    motion: HeaderPanelMotion.iOS,
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  );

  /// The chat list on iOS.
  static const HeaderPanelPolicy iOSList = HeaderPanelPolicy(
    order: [
      HeaderPanelKind.tabs,
      HeaderPanelKind.notice,
      HeaderPanelKind.listening,
      HeaderPanelKind.playing,
      HeaderPanelKind.liveLocation,
    ],
    motion: HeaderPanelMotion.iOS,
    padding: EdgeInsets.symmetric(horizontal: 16),
  );

  /// A desktop window's middle column.
  static const HeaderPanelPolicy desktop = HeaderPanelPolicy(
    order: [
      HeaderPanelKind.call,
      HeaderPanelKind.export,
      HeaderPanelKind.listening,
      HeaderPanelKind.playing,
      HeaderPanelKind.groupCall,
      HeaderPanelKind.requests,
      HeaderPanelKind.pinned,
    ],
    motion: HeaderPanelMotion.desktop,
  );

  /// The web application's chat column.
  static const HeaderPanelPolicy webApp = HeaderPanelPolicy(
    order: [
      HeaderPanelKind.call,
      HeaderPanelKind.listening,
      HeaderPanelKind.playing,
      HeaderPanelKind.pinned,
      HeaderPanelKind.groupCall,
      HeaderPanelKind.requests,
      HeaderPanelKind.fee,
      HeaderPanelKind.translate,
    ],
    motion: HeaderPanelMotion.web,
  );

  // The forms of the one row Android has for all of these.
  static const List<HeaderPanelKind> _androidPlace = [
    HeaderPanelKind.call,
    HeaderPanelKind.listening,
    HeaderPanelKind.importing,
    HeaderPanelKind.groupCall,
    HeaderPanelKind.playing,
  ];

  /// The kinds from the top down. A kind that is not here stands under all
  /// that are; rows of one rank keep the order the screen gives them in.
  final List<HeaderPanelKind> order;

  /// The places several kinds share, each with its kinds from the strongest:
  /// of the rows of one place only the strongest shows, and stands where the
  /// place's first kind in [order] does. A kind belongs to one place at
  /// most; one in none always shows.
  final List<List<HeaderPanelKind>> places;

  /// The motion of every change.
  final HeaderPanelMotion motion;

  /// The room around the rows. Its top and bottom are a part of the stack's
  /// height, coming and going with the first and the last row.
  final EdgeInsets padding;

  /// The rows of [rows] that show, from the top down.
  List<HeaderPanelRow> arrange(List<HeaderPanelRow> rows) {
    final strongest = <int, HeaderPanelRow>{};
    for (final row in rows) {
      final place = placeOf(row.kind);
      if (place == null) continue;
      final held = strongest[place];
      if (held == null || _strength(row.kind) < _strength(held.kind)) {
        strongest[place] = row;
      }
    }
    final shown =
        [
          for (final (index, row) in rows.indexed)
            if (placeOf(row.kind) case final place
                when place == null || identical(strongest[place], row))
              (rank: rankOf(row.kind), index: index, row: row),
        ]..sort((a, b) {
          final byRank = a.rank.compareTo(b.rank);
          return byRank != 0 ? byRank : a.index.compareTo(b.index);
        });
    return [for (final entry in shown) entry.row];
  }

  /// The index in [places] of the place [kind] shares, or null.
  int? placeOf(HeaderPanelKind kind) {
    final index = places.indexWhere((place) => place.contains(kind));
    return index < 0 ? null : index;
  }

  int _strength(HeaderPanelKind kind) => places[placeOf(kind)!].indexOf(kind);

  /// Where [kind] stands from the top; the rank of its place for one that
  /// shares a place, and past every other for one [order] does not name.
  int rankOf(HeaderPanelKind kind) {
    final place = placeOf(kind);
    final index = place == null
        ? order.indexOf(kind)
        : order.indexWhere(places[place].contains);
    return index < 0 ? order.length : index;
  }

  /// This policy with [kind] put right [above] or [below] another in the
  /// order, moved there if it is in the order already.
  HeaderPanelPolicy withKind(
    HeaderPanelKind kind, {
    HeaderPanelKind? above,
    HeaderPanelKind? below,
  }) {
    assert(
      (above == null) != (below == null),
      'a kind goes above or below one other',
    );
    final next = [...order]..remove(kind);
    final at = next.indexOf((above ?? below)!);
    assert(at >= 0, 'the other kind is in the order');
    next.insert(above != null ? at : at + 1, kind);
    return copyWith(order: next);
  }

  /// A copy with the named rules replaced.
  HeaderPanelPolicy copyWith({
    List<HeaderPanelKind>? order,
    List<List<HeaderPanelKind>>? places,
    HeaderPanelMotion? motion,
    EdgeInsets? padding,
  }) => HeaderPanelPolicy(
    order: order ?? this.order,
    places: places ?? this.places,
    motion: motion ?? this.motion,
    padding: padding ?? this.padding,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HeaderPanelPolicy &&
          listEquals(other.order, order) &&
          other.places.length == places.length &&
          places.indexed.every(
            (entry) => listEquals(entry.$2, other.places[entry.$1]),
          ) &&
          other.motion == motion &&
          other.padding == padding;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(order),
    Object.hashAll(places.map(Object.hashAll)),
    motion,
    padding,
  );
}
