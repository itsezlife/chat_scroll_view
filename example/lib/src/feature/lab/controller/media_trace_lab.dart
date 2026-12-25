import 'package:chat_scroll_view_example/src/feature/lab/controller/lab_media_trace.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/media_trace.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/frame_pool.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:panel_pages/panel_pages.dart' show CatalogPageController;
import 'package:panel_presentation/panel_presentation.dart';

/// The media trace of a scroll lab build: marks and counts through
/// [LabMediaTrace], and the lab's replay summary reads the texture host and
/// pool it is given.
final class MediaTrace$Lab implements MediaTrace {
  /// The lab's trace.
  const MediaTrace$Lab();

  @override
  FramePageUploadTrace get uploads => LabMediaTrace.traceUpload;

  @override
  Decoder decoder(Decoder decoder, MediaKind kind) =>
      LabMediaTrace.traceDecodes(decoder, kind);

  @override
  void scheduler(String name, LeasePlaces Function() read) =>
      LabMediaTrace.schedulers[name] = read;

  /// Counts the textures made while a surface scrolls.
  @override
  FrameTextureHost textureHost(
    FrameTextureHost host,
    ValueListenable<bool> scrolling,
  ) => ScrollLab.textureHost = LabTextureHost(host, scrolling);

  @override
  void texturePool(FrameTexturePool? pool) {
    ScrollLab.texturePool = pool;
    LabMediaTrace.pool = pool;
  }

  @override
  void chatContent(ContentKey content) => LabMediaTrace.noteChat(content);

  @override
  InlineEmbedResolver chatResolver(InlineEmbedResolver resolver) =>
      _LabChatResolver(resolver);

  @override
  VoidCallback followPanel(ValueListenable<PanelVisibility> visibility) =>
      LabMediaTrace.watchPanel(visibility);

  @override
  void followCatalog(CatalogPageController Function() page) =>
      ScrollLab.watchCatalog(page());
}

/// The chat's resolver in a scroll lab build: notes each content key the
/// markdown bodies embed, so the lab tells the chat's uploads and decodes
/// from the panel's.
final class _LabChatResolver implements InlineEmbedResolver {
  _LabChatResolver(this._resolver);

  final InlineEmbedResolver _resolver;

  @override
  InlineEmbed? resolve(InlineEmbedTarget target, InlineEmbedMetrics metrics) {
    if (ContentKey.tryParse('${target.scheme}:${target.id}') case final key?) {
      LabMediaTrace.noteChat(key);
    }
    return _resolver.resolve(target, metrics);
  }
}
