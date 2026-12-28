/// Panel Catalog Viewport — extent-scroll catalog body with paint leaves.
///
/// Owns recycle, cell paint, and section geometry for the **catalog body**.
/// Does **not** own panel chrome (category strip, search, type tabs, pickers)
/// or asset fetch/decode (the host's `ContentAssetScope` from `content_assets`).
///
/// Primary host types: [PanelCatalogViewport], [CatalogSnapshot] (published
/// through a foundation `ValueListenable`),
/// [PanelCatalogController] ([jumpTo], [scrollBy],
/// [PanelCatalogController.jumpToSection], [PanelCatalogController.events],
/// roving focus: [PanelCatalogController.moveFocus] with [CatalogFocusMove]),
/// [PanelCatalogThemeData], [PanelCatalogTheme], the drag hand-over past
/// the top edge ([CatalogOverscrollSink]), the leaf value
/// ([CatalogLeaf], [CatalogLeafHit]) and the section models ([CatalogSection],
/// [SectionLayout], [CatalogSectionState], [CatalogSectionAction]), the
/// near-viewport event ([PanelCatalogSectionNearViewport]), and section
/// landing ([CatalogSectionNavigation.scrollOffsetForSectionHeader],
/// [CatalogSectionNavigation.farPathDistanceGateFactor] flat-row near/far
/// gate). Fakes live in `package:panel_catalog/testing.dart`.
///
/// [PanelCatalogThemeData] / [PanelCatalogTheme] supply the viewport's own
/// paint tokens (placeholders, press, section header); the viewport resolves
/// them for the engine and depends on no chrome package.
///
/// Engine internals (`RenderPanelCatalog`, binding pool, painter, slot
/// projection) are not exported — they live under `src/viewport/`.
/// Theme types live under `src/theme/`.
library;

export 'src/data/catalog_snapshot.dart';
export 'src/model/catalog_glyph_box.dart' show CatalogContentBox;
export 'src/model/catalog_leaf.dart';
export 'src/model/catalog_leaf_hit.dart';
export 'src/model/catalog_leaf_remove_badge.dart';
export 'src/model/catalog_section.dart';
export 'src/model/catalog_section_action.dart';
export 'src/model/catalog_section_state.dart';
export 'src/model/section_layout.dart';
export 'src/theme/panel_catalog_theme.dart';
export 'src/viewport/catalog_focus.dart';
export 'src/viewport/catalog_leaf_preview.dart' show CatalogLeafPreview;
export 'src/viewport/catalog_leaf_scale.dart';
export 'src/viewport/catalog_overscroll_sink.dart' show CatalogOverscrollSink;
export 'src/viewport/catalog_scroll_position.dart';
export 'src/viewport/catalog_section_navigation.dart'
    show CatalogSectionNavigation;
export 'src/viewport/panel_catalog_controller.dart';
export 'src/viewport/panel_catalog_fast_scroll_target.dart';
export 'src/viewport/panel_catalog_scroll_events.dart';
export 'src/viewport/panel_catalog_viewport.dart';
