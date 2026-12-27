import 'package:chat_composer/chat_composer.dart' show ComposerBottomFade;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/theme/glass_header_metrics.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/chat_facts_state.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_sound_bars.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_header_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_page_back.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_page_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_back_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_back_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_opening_forms.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_page_composer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_page_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_page_scaffold.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_scope.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_search_field.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_top_fade.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The page of a chat that is not there yet: the open chat's page without its
/// messages. Its header and its composer are the chat's own and do all they
/// always do, and only the messages have something in their place
/// ([ChatOpeningForms]).
class ChatOpeningPage extends StatefulWidget {
  /// The page of the chat [chatId]; [failure] once it could not be opened.
  const ChatOpeningPage({
    required this.dependencies,
    required this.chatId,
    required this.kind,
    required this.title,
    required this.softKeyboard,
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

  /// The soft keyboard, which a back closes first.
  final SoftKeyboardPort softKeyboard;

  /// What stands for the messages of a chat that could not be opened.
  final Widget? failure;

  @override
  State<ChatOpeningPage> createState() => _ChatOpeningPageState();
}

class _ChatOpeningPageState extends State<ChatOpeningPage> {
  late ChatPageChrome _chrome;
  // Null where it could not be made: the page has its header and says why.
  ChatLead? _lead;

  // What the server says of the chat; the open asks for it too.
  late final ValueListenable<ChatFactsState> _facts = widget
      .dependencies
      .account
      .chatFacts
      .of(widget.chatId);

  // Nothing can be selected yet.
  late final ChatSelectionController _selection = ChatSelectionController(
    chatId: widget.chatId,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chrome = ChatScope.chromeOf(context);
    _lead = ChatScope.leadOf(context);
  }

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  bool get _previewing => ChatPreviewScope.previewingOf(context);

  @override
  Widget build(BuildContext context) {
    // The panel may stand elsewhere for a new window.
    MediaQuery.sizeOf(context);
    final previewing = _previewing;
    return ChatBackScope(
      leaves: () =>
          _previewing ||
          (!(ModalRoute.of(context)?.isFirst ?? true) && _back.leaves),
      onBack: () {
        if (!_previewing) _runBack(ChatBackTrigger.system);
      },
      child: ChatPageScaffold(
        child: switch (_lead) {
          final lead? => ChatPageFrame(
            key: _chrome.frameKey,
            lead: lead,
            panelSpace: _chrome.panelSpace,
            platform: widget.dependencies.playback.platform,
            previewing: previewing,
            child: ChatSoundBars(
              playback: widget.dependencies.playback,
              insets: lead.input.insets,
              shown: !previewing,
              builder: (context, bar) => ListenableBuilder(
                listenable: Listenable.merge([
                  _chrome.opening,
                  lead.recording?.control,
                ]),
                builder: (context, _) => _region(bar, previewing: previewing),
              ),
            ),
          ),
          null => GlassSourceScope(
            child: ListenableBuilder(
              listenable: _chrome.opening,
              builder: (context, _) =>
                  _region(const SizedBox.expand(), previewing: previewing),
            ),
          ),
        },
      ),
    );
  }

  Widget _region(Widget bar, {required bool previewing}) {
    final lead = _lead;
    final insets = lead?.input.insets;
    final safe = MediaQuery.viewPaddingOf(context);
    final top =
        insets?.topPadding ??
        AlwaysStoppedAnimation(safe.top + GlassHeaderMetrics.barHeight);
    final bottom = insets?.bottomPadding ?? AlwaysStoppedAnimation(safe.bottom);
    final opening = _chrome.opening;
    // A chat that failed has nothing to write to; what was being recorded in
    // it is still the user's.
    final composed =
        opening.has(ChatOpeningPress.field) || (lead?.recording?.holds ?? false)
        ? lead
        : null;
    return Stack(
      children: [
        Positioned.fill(
          child: GlassSource(
            child: ChatWallpaperLayer(
              child: ChatOpeningForms(
                key: _chrome.formsKey,
                controller: opening,
                topPadding: top,
                bottomPadding: bottom,
                lead: lead,
                failure: widget.failure,
              ),
            ),
          ),
        ),
        if (!previewing && composed != null)
          _fadeAt(
            bottom,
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
          top,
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
            searchField: opening.has(ChatOpeningPress.search)
                ? const ChatSearchField()
                : null,
          ),
        ),
        if (lead != null) ChatRecordPicture(covered: bottom),
        if (composed != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ChatPageComposer(
              key: _chrome.composerKey,
              chrome: _chrome,
              lead: composed,
              selection: _selection,
              previewing: previewing,
            ),
          ),
      ],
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

  ChatPageBack get _back => ChatPageBack(
    surfaces: ChatBackSurfaces$Screen(
      context: context,
      chrome: _chrome,
      lead: _lead,
      session: null,
      softKeyboard: widget.softKeyboard,
    ),
    recording: _lead?.recording,
  );

  bool _runBack(ChatBackTrigger trigger) =>
      _back.run(trigger, isThere: () => mounted);
}

/// The header's buttons before the chat is there.
final class _OpeningCommands implements ChatHeaderCommands {
  const _OpeningCommands(this._page);

  final _ChatOpeningPageState _page;

  @override
  Future<bool> back() async => _page._runBack(ChatBackTrigger.header);

  @override
  void openSearch() => _page._chrome.search.open();

  @override
  void onMenu({required bool open}) => _page._chrome.isMenuOpen = open;
}
