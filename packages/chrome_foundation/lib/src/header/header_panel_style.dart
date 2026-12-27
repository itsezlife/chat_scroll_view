import 'package:chrome_foundation/src/glass/glass_material.dart';
import 'package:flutter/foundation.dart';

/// The look of a header panel stack's card, apart from its colours: the
/// material behind the rows, its corners and the line between two rows. The
/// colours are the theme's (the material's role and the palette's
/// separator).
@immutable
final class HeaderPanelStyle {
  /// A style with every part given.
  const HeaderPanelStyle({
    required this.material,
    required this.cornerRadius,
    this.separatorInset = 0,
  });

  /// The card over a chat on [platform]; [web] is the browser on any
  /// platform.
  factory HeaderPanelStyle.chat(TargetPlatform platform, {bool web = kIsWeb}) =>
      web
      ? webApp
      : switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => androidChat,
          TargetPlatform.iOS => iOS,
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => desktop,
        };

  /// The card over a chat list on [platform].
  factory HeaderPanelStyle.list(TargetPlatform platform, {bool web = kIsWeb}) =>
      web
      ? webApp
      : switch (platform) {
          TargetPlatform.android || TargetPlatform.fuchsia => androidList,
          TargetPlatform.iOS => iOSList,
          TargetPlatform.macOS ||
          TargetPlatform.windows ||
          TargetPlatform.linux => desktop,
        };

  /// Glass with 18 corners; a new row's line grows in from 16 at each end.
  static const HeaderPanelStyle androidChat = HeaderPanelStyle(
    material: GlassMaterial.header,
    cornerRadius: 18,
    separatorInset: 16,
  );

  /// Glass of a list's top cards, with 24 corners.
  static const HeaderPanelStyle androidList = HeaderPanelStyle(
    material: GlassMaterial.topPanel,
    cornerRadius: 24,
    separatorInset: 16,
  );

  /// Glass with 20 corners.
  static const HeaderPanelStyle iOS = HeaderPanelStyle(
    material: GlassMaterial.header,
    cornerRadius: 20,
  );

  /// Glass of a list's top cards, with 20 corners.
  static const HeaderPanelStyle iOSList = HeaderPanelStyle(
    material: GlassMaterial.topPanel,
    cornerRadius: 20,
  );

  /// A bar from edge to edge.
  static const HeaderPanelStyle desktop = HeaderPanelStyle(
    material: GlassMaterial.bar,
    cornerRadius: 0,
  );

  /// A plate with 16 corners.
  static const HeaderPanelStyle webApp = HeaderPanelStyle(
    material: GlassMaterial.bar,
    cornerRadius: 16,
  );

  /// What is behind the rows.
  final GlassMaterial material;

  /// The card's corner radius, never more than half its height.
  final double cornerRadius;

  /// How far from each edge the line over a row starts as the row comes.
  final double separatorInset;

  /// A copy with the named parts replaced.
  HeaderPanelStyle copyWith({
    GlassMaterial? material,
    double? cornerRadius,
    double? separatorInset,
  }) => HeaderPanelStyle(
    material: material ?? this.material,
    cornerRadius: cornerRadius ?? this.cornerRadius,
    separatorInset: separatorInset ?? this.separatorInset,
  );

  @override
  bool operator ==(Object other) =>
      other is HeaderPanelStyle &&
      other.material == material &&
      other.cornerRadius == cornerRadius &&
      other.separatorInset == separatorInset;

  @override
  int get hashCode => Object.hash(material, cornerRadius, separatorInset);
}
