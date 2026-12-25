import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_surface_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/demo_chat_theme.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/demo_media_loading_style.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        ReactionActivationMotion,
        ReactionFlightPolicy$Mobile,
        ReactionStyle,
        ReactionStyleScope,
        ReactionThrow;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show AssetCacheProvider;
import 'package:panel_pages/panel_pages.dart';

/// The app-level scopes every chrome widget reads, over [child].
///
/// Host-owned and above the whole app: the chrome theme (dark palette), the
/// strings, the motion speed (reduce motion mapped to instant: no chrome
/// package reads the platform flag itself), the glass quality, the panel's
/// category icons, the input class (touch or mouse, from the last pointer)
/// and the asset cache the content widgets look up. The chat screen adds its own
/// nested scopes (glass source) below.
///
/// It also owns the app's one bulletin stack, and lays a bulletin host over
/// every surface a route opens (`ChatSurfaceBulletins`), so feedback shows
/// on the surface the user is on.
///
/// Needs a [MediaQuery] above it; nothing here owns [Dependencies.assets].
class AppChrome extends StatefulWidget {
  /// Scopes [child] with what [dependencies] provides.
  const AppChrome({required this.dependencies, required this.child, super.key});

  /// Where the asset cache comes from.
  final Dependencies dependencies;

  /// The app.
  final Widget child;

  @override
  State<AppChrome> createState() => _AppChromeState();
}

class _AppChromeState extends State<AppChrome> {
  // The app's live surfaces, the topmost last: where feedback raised
  // without a context shows.
  final BulletinSurfaces _surfaces = BulletinSurfaces();

  static final ReactionChipTokens _reactionChip = () {
    final base = ReactionChipTokens.fromPalette(const ChromePalette.dark());
    ReactionChipFamilyColors own(ReactionChipFamilyColors family) =>
        family.copyWith(
          outgoing: family.outgoing.copyWith(
            chosenText: DemoMessageColors.outgoingBubble,
          ),
          outsideOutgoing: family.outsideOutgoing.copyWith(
            chosenFill: DemoMessageColors.outgoingBubble,
          ),
        );
    return base.copyWith(phone: own(base.phone), desktop: own(base.desktop));
  }();

  // The animated pack is drawn to its edges: half the box a chip plays a
  // reaction in, so it ends on the still picture it fades to.
  static const ReactionStyle _reactions = ReactionStyle(
    // Or `.framed(artwork: 0.5)`: the set's content has no margin.
    mobileActivation: ReactionActivationMotion.swell(),
    // Or `ReactionThrow.spread`.
    mobileFlight: ReactionFlightPolicy$Mobile(thrown: ReactionThrow.burst),
  );

  @override
  Widget build(BuildContext context) => ChromeThemeScope(
    palette: const ChromePalette.dark(),
    // The selection menu is a Material card: it takes its fill, text and
    // divider from the app's colour scheme. The dark palette's separator is a
    // 12% black, which is invisible on a dark card.
    selectionMenu: SelectionMenuTokens.fromPalette(
      ChromePalette.fromColorScheme(Theme.of(context).colorScheme),
    ),
    // The text on a white chip is cut to the user's own bubble's colour.
    reactionChip: _reactionChip,
    // The desktop pointer menu of the composer's field is drawn in the
    // night colours of its own preset.
    pointerMenu: PointerMenuTokens.night,
    // The bulletins' desktop toast in the toolkit's own colours on a
    // desktop (the web included); the dark card preset elsewhere.
    bulletin: AppPlatformPolicy.current().bulletinTokens,
    child: ChromeStringsScope(
      strings: demoChromeStrings,
      child: ChromeMotionScope(
        speed: MediaQuery.disableAnimationsOf(context)
            ? ChromeMotionSpeed.instant
            : ChromeMotionSpeed.normal,
        // The glass policy of the app: frosted, on the best strategy the
        // device supports. A host with a low-power mode passes `liteMode`
        // here; the lab's glass switch puts it there for an A/B arm without
        // the capture, and its liquid switch turns refraction on.
        child: ListenableBuilder(
          listenable: Listenable.merge([ScrollLab.glass, ScrollLab.liquid]),
          builder: (context, child) => GlassQualityScope(
            quality: ScrollLab.liquid.value
                ? GlassQuality.fullLiquid
                : GlassQuality.frosted,
            liteMode: DemoConfig.glassLite || !ScrollLab.glass.value,
            child: child!,
          ),
          child: EmojiTabIconScope(
            // How media look while they load (stand-ins, the status control,
            // the badge), in the app's tokens.
            child: DemoMediaLoadingStyle(
              // The attach sheet's grid reads its thumbnails from the media
              // cache directly.
              child: AssetCacheProvider(
                scope: widget.dependencies.assets.media,
                child: ContentAssetProvider(
                  scope: widget.dependencies.assets,
                  // Every route of the navigator below reads the chrome
                  // face: a route a package pushes without a text root of
                  // its own (a picker's menu, a viewer) inherits this one,
                  // not the framework's underlined debug style.
                  // The input class follows the last pointer anywhere in
                  // the app: the web's media policy reads it.
                  child: ChromeInputClassScope(
                    child: ChatSurfaceBulletins.scope(
                      surfaces: _surfaces,
                      child: ReactionStyleScope(
                        style: _reactions,
                        child: ChromeTextRoot(child: widget.child),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
