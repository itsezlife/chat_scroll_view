import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view_example/src/common/l10n/chrome_strings_l10n.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/theme/app_theme.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_chrome_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_media_loading_style.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_surface_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_typefaces.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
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
import 'package:mpx_editor/mpx_editor.dart' show EditPolicyScope;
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
/// Needs a [MediaQuery] above it; it owns none of [dependencies].
class AppChrome extends StatefulWidget {
  /// Scopes [child] with what [dependencies] provides.
  const AppChrome({required this.dependencies, required this.child, super.key});

  /// The asset cache and the glass switches.
  final AppChromeDependencies dependencies;

  /// The app.
  final Widget child;

  @override
  State<AppChrome> createState() => _AppChromeState();
}

class _AppChromeState extends State<AppChrome> {
  // The app's live surfaces, the topmost last: where feedback raised
  // without a context shows.
  final BulletinSurfaces _surfaces = BulletinSurfaces();

  static final MessageTokens _messageTokens = MessageTokens.fromPalette(
    AppTheme.palette,
  );

  static final ReactionChipTokens _reactionChip = () {
    final base = ReactionChipTokens.fromPalette(AppTheme.palette);
    final bubble = _messageTokens.outgoing.fill;
    ReactionChipFamilyColors own(ReactionChipFamilyColors family) =>
        family.copyWith(
          outgoing: family.outgoing.copyWith(chosenText: bubble),
          outsideOutgoing: family.outsideOutgoing.copyWith(chosenFill: bubble),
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

  // The packages' texts, built once per language: they are read by every
  // chrome widget, and a new table rebuilds them all.
  late ChromeStrings _strings;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = context.l10n;
    if (identical(l10n, _l10n)) return;
    _l10n = l10n;
    _strings = ChromeStringsL10n.of(l10n);
  }

  AppLocalizations? _l10n;

  @override
  Widget build(BuildContext context) => ChromeThemeScope(
    palette: AppTheme.palette,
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
      strings: _strings,
      child: ChromeMotionScope(
        speed: MediaQuery.disableAnimationsOf(context)
            ? ChromeMotionSpeed.instant
            : ChromeMotionSpeed.normal,
        // The glass policy of the app: frosted, on the best strategy the
        // device supports. A host with a low-power mode passes `liteMode`
        // here; the tuning's glass switch puts it there too, and its
        // refraction switch turns the full look on.
        child: ListenableBuilder(
          listenable: Listenable.merge([
            widget.dependencies.tuning.glass,
            widget.dependencies.tuning.refraction,
          ]),
          builder: (context, child) => GlassQualityScope(
            quality: widget.dependencies.tuning.refraction.value
                ? GlassQuality.fullLiquid
                : GlassQuality.frosted,
            liteMode:
                widget.dependencies.glassLite ||
                !widget.dependencies.tuning.glass.value,
            child: child!,
          ),
          child: EmojiTabIconScope(
            // How media look while they load (stand-ins, the status control,
            // the badge), in the app's tokens.
            child: AppMediaLoadingStyle(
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
                      // The message rows' look: other tokens here restyle
                      // them all, a scope of its own restyles one chat.
                      child: MessageTokensScope(
                        tokens: _messageTokens,
                        child: ReactionStyleScope(
                          style: _reactions,
                          // Every editor of the app: the attach sheet's, a
                          // sent message's, the settings' pictures.
                          child: EditPolicyScope(
                            policy: EditorTypefaces.apply,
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
      ),
    ),
  );
}
