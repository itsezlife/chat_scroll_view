import 'package:content_assets/content_assets.dart' show InlineEmbedResolver;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/frame_pool.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:panel_pages/panel_pages.dart' show CatalogPageController;
import 'package:panel_presentation/panel_presentation.dart';

/// Where the leases of one frame scheduler play now, as the schedulers'
/// `leasePlaces()` reads it.
typedef LeasePlaces = ({
  int onTextures,
  int onSlots,
  int forCanvas,
  int kept,
  List<Object> slotKeys,
});

/// What watches the media path, from the decoders to the surfaces that show
/// what they made.
///
/// The path calls it at each point worth a mark. A shipped build has
/// [none], which wraps nothing and keeps nothing.
abstract interface class MediaTrace {
  /// Watches nothing.
  static const MediaTrace none = MediaTrace$None();

  /// Wraps each page upload of the frame atlases; null, and the atlases
  /// collect nothing for it.
  FramePageUploadTrace? get uploads;

  /// [decoder] of [kind], watched.
  Decoder decoder(Decoder decoder, MediaKind kind);

  /// The scheduler [name] started; [read] says where its leases play.
  void scheduler(String name, LeasePlaces Function() read);

  /// [host], watched; [scrolling] is whether a surface scrolls now.
  FrameTextureHost textureHost(
    FrameTextureHost host,
    ValueListenable<bool> scrolling,
  );

  /// The texture pool of the build; null without a texture host.
  void texturePool(FrameTexturePool? pool);

  /// A chat's body shows [content].
  void chatContent(ContentKey content);

  /// The resolver of a chat's inline embeds, watched.
  InlineEmbedResolver chatResolver(InlineEmbedResolver resolver);

  /// Follows the panel's [visibility] until the returned stop is called.
  VoidCallback followPanel(ValueListenable<PanelVisibility> visibility);

  /// Follows a panel page's catalogue. [page] is read only by a trace that
  /// follows it.
  void followCatalog(CatalogPageController Function() page);
}

/// The trace of a shipped build: nothing is watched.
final class MediaTrace$None implements MediaTrace {
  /// Watches nothing.
  const MediaTrace$None();

  @override
  FramePageUploadTrace? get uploads => null;

  @override
  Decoder decoder(Decoder decoder, MediaKind kind) => decoder;

  @override
  void scheduler(String name, LeasePlaces Function() read) {}

  @override
  FrameTextureHost textureHost(
    FrameTextureHost host,
    ValueListenable<bool> scrolling,
  ) => host;

  @override
  void texturePool(FrameTexturePool? pool) {}

  @override
  void chatContent(ContentKey content) {}

  @override
  InlineEmbedResolver chatResolver(InlineEmbedResolver resolver) => resolver;

  @override
  VoidCallback followPanel(ValueListenable<PanelVisibility> visibility) =>
      _nothing;

  static void _nothing() {}

  @override
  void followCatalog(CatalogPageController Function() page) {}
}
