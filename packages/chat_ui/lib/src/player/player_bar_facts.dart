import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What the host knows of an item that plays: who sent it, where and when,
/// and its media.
///
/// It is the same on every screen. A fact the host does not know yet is null,
/// and the bar shows what it can without it.
@immutable
final class PlayerBarFacts {
  /// Facts of an item.
  const PlayerBarFacts({
    this.sender,
    this.isOwn = false,
    this.group,
    this.sentAt,
    this.item,
    this.isElsewhere = false,
  });

  /// The name of who sent it first: of a forwarded message, its author.
  final String? sender;

  /// Whether the user sent it.
  final bool isOwn;

  /// The name of the group it was sent to; null in a direct chat and in a
  /// channel only its owners write to.
  final String? group;

  /// When it was sent.
  final DateTime? sentAt;

  /// Its media: the names in an audio file, and its cover.
  final MediaItem? item;

  /// Whether it belongs to another account than the one on screen.
  final bool isElsewhere;

  /// The track named in the file, or null.
  String? get title => switch (item?.audio) {
    AudioDetails$Track(:final title) => _filled(title),
    _ => null,
  };

  /// Who performs it by the file, or null.
  String? get performer => switch (item?.audio) {
    AudioDetails$Track(:final performer) => _filled(performer),
    _ => null,
  };

  /// The name of the file, or null.
  String? get fileName => _filled(item?.descriptor.fileName);

  static String? _filled(String? text) =>
      text == null || text.trim().isEmpty ? null : text;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarFacts &&
      other.sender == sender &&
      other.isOwn == isOwn &&
      other.group == group &&
      other.sentAt == sentAt &&
      other.item == item &&
      other.isElsewhere == isElsewhere;

  @override
  int get hashCode =>
      Object.hash(sender, isOwn, group, sentAt, item, isElsewhere);
}
