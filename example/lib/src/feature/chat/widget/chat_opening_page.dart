import 'package:chat_composer/chat_composer.dart' show ComposerBottomFade;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_sound_bars.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_header_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_page_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_viewport_insets.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_opening_forms.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_page_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_page_scaffold.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_top_fade.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_opening_composer.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:panel_presentation/panel_presentation.dart';

/// The page of a chat that is not there yet: the open chat's page with
/// nothing in it. Its header is whole and works, its composer stands where it
/// will be, and only the messages have something in their place
/// ([ChatOpeningForms]).
///
/// What a press comes to is the opening policy's ([ChatOpeningController]).
class ChatOpeningPage extends StatefulWidget {
  /// The page of the chat [chatId]; [failure] once it could not be opened.
  const ChatOpeningPage({
    required this.dependencies,
    required this.chatId,
    required this.kind,
    required this.title,
    this.presentationPolicy,
    this.failure,
    super.key,
  });

  /// The app's long-lived dependencies.
  final ChatDependencies dependencies;

  /// The chat.
  final ChatId chatId;

  /// The class of the conversation.
  final ChatDeliveryKind kind;

  /// The chat's name; the app's word for a chat when null.
  final String? title;

  /// Where the chat's panel will appear; the platform's when null.
  final PanelPresentationPolicy? presentationPolicy;

  /// What stands for the messages of a chat that could not be opened.
  final Widget? failure;

  @override
  State<ChatOpeningPage> createState() => _ChatOpeningPageState();
}

class _ChatOpeningPageState extends State<ChatOpeningPage> {
  late ChatPageChrome _chrome;

  // What the server says of the chat; the open asks for it too.
  late final ValueListenable<ChatFactsState> _facts = widget
      .dependencies
      .account
      .chatFacts
      .of(widget.chatId);

  final ValueNotifier<double> _composerExtent = ValueNotifier(0);
  final ValueNotifier<PanelOccupancy> _occupancy = ValueNotifier(
    PanelOccupancy.zero,
  );
  late final ChatViewportInsets _insets = ChatViewportInsets(
    composerExtent: _composerExtent,
    occupancy: _occupancy,
  )..setHeaderBar(GlassHeaderMetrics.barHeight);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chrome = ChatScope.chromeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    _insets
      ..setSafeTop(safe.top)
      ..setSafeBottom(safe.bottom)
      ..setComposerShown(shown: !_previewing);
  }

  @override
  void dispose() {
    _insets.dispose();
    _occupancy.dispose();
    _composerExtent.dispose();
    super.dispose();
  }

  bool get _previewing => ChatPreviewScope.previewingOf(context);

  @override
  Widget build(BuildContext context) {
    final previewing = _previewing;
    final opening = _chrome.opening;
    return ChatPageScaffold(
      child: GlassSourceScope(
        child: ChatSoundBars(
          playback: widget.dependencies.playback,
          insets: _insets,
          shown: !previewing,
          builder: (context, bar) => Stack(
            children: [
              Positioned.fill(
                child: GlassSource(
                  child: ChatWallpaperLayer(
                    child: ChatOpeningForms(
                      key: _chrome.formsKey,
                      controller: opening,
                      failure: widget.failure,
                    ),
                  ),
                ),
              ),
              if (!previewing && widget.failure == null)
                _fadeAt(
                  _insets.bottomPadding,
                  (height) => Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: height,
                    child: ComposerBottomFade(
                      zoneHeight: height,
                      color: ChromeThemeScope.composerOf(context).contentFade,
                    ),
                  ),
                ),
              _fadeAt(
                _insets.topPadding,
                (height) => Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: height + 1,
                  child: ChatTopFade(zoneHeight: height + 1),
                ),
              ),
              bar,
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ChatPageHeader(
                  key: _chrome.headerKey,
                  dependencies: widget.dependencies,
                  chatId: widget.chatId,
                  kind: widget.kind,
                  title: widget.title,
                  facts: _facts,
                  controller: _chrome.header,
                  commands: _commands,
                  previewing: previewing,
                  backInChat:
                      ChatPreviewScope.maybeOf(context) != null ||
                      (ModalRoute.of(context)?.impliesAppBarDismissal ?? false),
                  // The button alone: the search opens with the chat.
                  searchField: opening.has(ChatOpeningPress.search)
                      ? const SizedBox.shrink()
                      : null,
                ),
              ),
              if (!previewing && opening.has(ChatOpeningPress.field))
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ChatOpeningComposer(
                    dependencies: widget.dependencies,
                    chatId: widget.chatId,
                    kind: widget.kind,
                    extent: _composerExtent,
                    onPress: opening.press,
                    presentationPolicy: widget.presentationPolicy,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _fadeAt(
    ValueListenable<double> height,
    Widget Function(double height) build,
  ) => ValueListenableBuilder<double>(
    valueListenable: height,
    builder: (context, height, _) => build(height),
  );

  late final ChatHeaderCommands _commands = _OpeningCommands(this);

  // The page has no layer of its own to close first: a back leaves it, but
  // not while it still slides in, as the system's back does not.
  bool _leave() {
    final route = ModalRoute.of(context);
    if (route == null || route.popDisposition == RoutePopDisposition.doNotPop) {
      return false;
    }
    final navigator = Navigator.of(context);
    if (!route.isCurrent || !navigator.canPop()) return false;
    navigator.pop();
    return true;
  }
}

/// The header's buttons before the chat is there.
final class _OpeningCommands implements ChatHeaderCommands {
  const _OpeningCommands(this._page);

  final _ChatOpeningPageState _page;

  @override
  Future<bool> back() async => _page._leave();

  @override
  void openSearch() => _page._chrome.opening.press(ChatOpeningPress.search);

  @override
  void onMenu({required bool open}) => _page._chrome.isMenuOpen = open;
}
