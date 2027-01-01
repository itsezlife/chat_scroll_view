import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMediaItem, ChatMediaKind;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_page_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reader.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_session.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_texture_warmer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_session_environment.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart'
    show AttachPicker;
import 'package:chat_scroll_view_example/src/feature/message/model/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/reference_media_sizes.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show MediaLoadingStyleScope;
import 'package:panel_presentation/panel_presentation.dart'
    show PanelPresentationPolicy;

/// Builds the page of a chat that is not there yet: it opens, or it could not
/// be opened for [error] and [retry] opens it again.
typedef ChatOpeningBuilder =
    Widget Function(
      BuildContext context, {
      required VoidCallback retry,
      Object? error,
    });

/// Opens a chat and holds it for the widgets below.
///
/// It opens the chat as it mounts ([ChatOpenController]) and, in the frame the
/// chat is ready, makes its [ChatSession]; [child] is then built below, and
/// reaches the session with [ChatScope.of]. The session is freed as the scope leaves the tree.
///
/// The scope is where the widget tree meets the session: it resolves the
/// window, the theme, the language and the preview into the session's
/// environment, and gives it surfaces over its own context.
///
/// The page's chrome and its composer do not wait for the session: [chromeOf]
/// and [leadOf] are there from the first build, for [openingBuilder] and
/// [child] alike, and the search's `ControllerScope` with them.
class ChatScope extends StatefulWidget {
  /// Opens [chatId] from [chats] and shows it with [child].
  const ChatScope({
    required this.dependencies,
    required this.chatId,
    required this.chats,
    required this.openingBuilder,
    required this.child,
    this.kind = ChatDeliveryKind.standard,
    this.title,
    this.softKeyboard = const PlatformSoftKeyboard(),
    this.presentationPolicy,
    this.attachPicker,
    this.openingPolicy,
    super.key,
  });

  /// How long the chat opens before something stands for its messages. A chat
  /// read from the device waits for its first rows' previews
  /// ([ChatOpenWindow.deadline]) past the hold of its page, and nothing is to
  /// flash for that.
  static final Duration openingDelay =
      HeldOpenPolicy.timeout + ChatOpenWindow.deadline;

  /// The app's long-lived dependencies; the scope disposes none of them.
  final ChatDependencies dependencies;

  /// The chat.
  final ChatId chatId;

  /// Opens the chat, by [chatId].
  final ChatRepository chats;

  /// The class of the conversation.
  final ChatDeliveryKind kind;

  /// The chat's name; the app's word for a chat when null.
  final String? title;

  /// The soft keyboard's readings and commands.
  final SoftKeyboardPort softKeyboard;

  /// Where the panel appears, or null for the policy of the platform.
  final PanelPresentationPolicy? presentationPolicy;

  /// Stands in for the attach sheet and the confirm box; null in the app.
  final AttachPicker? attachPicker;

  /// Shown until the chat is there.
  final ChatOpeningBuilder openingBuilder;

  /// What the page shows and takes until then; the platform's when null.
  final ChatOpeningPolicy? openingPolicy;

  /// The open chat.
  final Widget child;

  /// The session of the chat around [context]: there is one wherever the
  /// scope's child is built.
  static ChatSession of(BuildContext context) => switch (context
      .dependOnInheritedWidgetOfExactType<_InheritedChatSession>()) {
    final scope? => scope.session,
    null => throw FlutterError(
      'ChatScope.of() was called outside an open chat.',
    ),
  };

  /// What of the page around [context] is older than its chat: there from the
  /// scope's first build.
  static ChatPageChrome chromeOf(BuildContext context) =>
      _older(context).chrome;

  /// The composer of the chat around [context] and all that goes with it,
  /// there from the scope's first build too; null where it could not be made,
  /// for a chat that says it could not be opened.
  static ChatLead? leadOf(BuildContext context) => _older(context).lead;

  static _InheritedChatChrome _older(BuildContext context) => switch (context
      .dependOnInheritedWidgetOfExactType<_InheritedChatChrome>()) {
    final scope? => scope,
    null => throw FlutterError('There is no ChatScope around the context.'),
  };

  @override
  State<ChatScope> createState() => _ChatScopeState();
}

class _ChatScopeState extends State<ChatScope> {
  late final ChatOpenController _open;

  /// The header and what stands for the messages, from the first build on.
  late final ChatPageChrome _chrome = ChatPageChrome(
    policy:
        widget.openingPolicy ??
        ChatOpeningPolicy.forPlatform(
          defaultTargetPlatform,
          isWeb: kIsWeb,
        ).copyWith(delay: ChatScope.openingDelay),
    kind: widget.kind.chatKind,
  );

  /// The composer and all that goes with it, from the first build on: the
  /// session takes it over.
  ChatLead? _lead;
  TeardownStack? _$leading;

  /// Reads the chat from the screen's first build, before it is open: it
  /// starts with where the screen stands.
  ChatReader? _reader;

  /// The open chat; null until it is ready.
  ChatSession? _session;

  /// What kept the session of a chat that was read from being made.
  Object? _error;

  // A field: feedback asks for its words after a wait, when the scope's
  // context may be gone.
  AppLocalizations get _l10n => _l10nOrNull!;
  AppLocalizations? _l10nOrNull;
  ChatSessionEnvironment? _environment;

  /// The app's live surfaces (`AppChrome`'s), or the chat's own where it is
  /// mounted without the app's chrome. Read once: the stack lives as long as
  /// the app.
  late final BulletinSurfaces _bulletinSurfaces =
      BulletinSurfaces.maybeOf(context) ?? BulletinSurfaces();

  late final ChatSurfaces$Screen _surfaces = ChatSurfaces$Screen(
    context: () => mounted ? context : null,
    l10n: () => _l10n,
    packs: widget.dependencies.composer.panel.packs,
    journal: widget.dependencies.journal,
    clipboard: widget.dependencies.composer.clipboard,
    editor: widget.dependencies.attach.editor,
    pictures: widget.dependencies.pictures,
    speech: widget.dependencies.speech,
  );

  @override
  void initState() {
    super.initState();
    final dependencies = widget.dependencies;
    _open = ChatOpenController(
      chatId: widget.chatId,
      chats: widget.chats,
      outbox: dependencies.account.outbox.chat(widget.chatId),
      warmPreviews: dependencies.warmPreviews,
      kind: widget.kind,
      hasSent: () => _lead?.hasSent ?? false,
    )..addListener(_onOpenChanged);
    unawaited(_open.open());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = context.l10n;
    final isReworded = !identical(l10n, _l10nOrNull);
    _l10nOrNull = l10n;
    if (_environment == null) _warmTextures();
    final preview = ChatPreviewScope.maybeOf(context);
    final environment = _environment = _resolveEnvironment(
      previewing: preview?.value ?? false,
    );
    if (_session case final session?) {
      session.environment = environment;
      if (isReworded) session.reword();
    } else if (_lead case final lead?) {
      lead.environment = environment;
    } else if (_error == null) {
      _makeLead();
      if (_lead == null) _fail();
    }
    final routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    if (_reader case final reader?) {
      reader.update(preview: preview, routeCurrent: routeCurrent);
    } else {
      _reader = _makeReader(preview: preview, routeCurrent: routeCurrent);
    }
  }

  // No lead, and [_error] set, when it could not be made: what it had made is
  // freed by then.
  void _makeLead() {
    _error = null;
    final ChatDependencies(:account) = widget.dependencies;
    final teardowns = TeardownStack();
    try {
      final lead = ChatLead(
        teardowns,
        dependencies: widget.dependencies,
        chatId: widget.chatId,
        kind: widget.kind,
        title: widget.title ?? _l10n.chatFallbackTitle,
        outbox: account.outbox.chat(widget.chatId),
        rights: account.chatRights.of(widget.chatId),
        facts: account.chatFacts.of(widget.chatId),
        keepsDraft: widget.chats.outlivesLaunch,
        surfaces: _surfaces,
        bulletinSurfaces: _bulletinSurfaces,
        environment: _environment!,
        view: View.of(context),
        softKeyboard: widget.softKeyboard,
        presentationPolicy: widget.presentationPolicy,
        attachPicker: widget.attachPicker,
      );
      lead.sent.addListener(_chrome.opening.send);
      unawaited(lead.readDraft());
      _lead = lead;
      _$leading = teardowns;
    } on Object catch (error, stackTrace) {
      teardowns.dispose();
      _report(
        error,
        stackTrace,
        ErrorDescription('while making the composer of a chat'),
      );
    }
  }

  void _report(Object error, StackTrace stackTrace, DiagnosticsNode during) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'chat_scroll_view_example',
        context: during,
      ),
    );
    _error = error;
  }

  ChatReader _makeReader({
    required ChatPreviewController? preview,
    required bool routeCurrent,
  }) {
    final dependencies = widget.dependencies;
    return ChatReader(
      chatId: widget.chatId,
      account: dependencies.account,
      notifications: dependencies.notifications,
      preview: preview,
      routeCurrent: routeCurrent,
      onHidden: () => switch (_session) {
        final session? => session.flush(),
        null => _lead?.input.flushDraft(),
      },
    );
  }

  ChatSessionEnvironment _resolveEnvironment({required bool previewing}) {
    final safe = MediaQuery.viewPaddingOf(context);
    return ChatSessionEnvironment(
      size: MediaQuery.sizeOf(context),
      safeTop: safe.top,
      safeBottom: safe.bottom,
      previewing: previewing,
      composer: ChromeThemeScope.composerOf(context),
      // The document rows set their text over the chrome's text root.
      documentStyle: const DocumentRowStyle().withText(
        DefaultTextStyle.of(context).style,
        l10n: _l10n,
      ),
      stages: MediaLoadingStyleScope.resolve(context).stages,
      // The spoiler token's particles: no tick (reduce motion, lite mode)
      // leaves the dust still.
      spoilersMove:
          ChromeThemeScope.spoilerOf(
            context,
          ).particles.tickAt(ChromeMotionScope.of(context).speed) !=
          null,
    );
  }

  // The chat's stickers and GIFs composite as texture layers: the pool is
  // warmed for them once, as the chat starts to open (ADR 043, "Pool"), in
  // the class of a sticker as the media size policy draws one.
  void _warmTextures() {
    final pool = widget.dependencies.assets.textures;
    if (pool == null) return;
    final viewport = MediaQuery.sizeOf(context);
    final sizes = ReferenceMediaSizes.forPlatform();
    ChatTextureWarmer.warm(
      pool,
      stickerExtent: sizes
          .sizeFor(
            const ChatMediaItem(kind: ChatMediaKind.sticker),
            viewport: viewport,
            parentWidth: viewport.width,
          )
          .longestSide,
      devicePixelRatio: View.of(context).devicePixelRatio,
      maxPixelExtent: sizes.maxDecodeExtent,
    );
  }

  void _onOpenChanged() {
    switch (_open.state) {
      case ChatOpenState$Opening():
        _chrome.opening.open();
        setState(() {});
        return;
      case ChatOpenState$Opened(:final chat, :final missed):
        // In the notification of the opened state: from here on the session
        // hears the chat's outbox, with [missed] what the open heard for it.
        _show(chat, missed);
      case ChatOpenState$Failed():
        _fail();
        setState(() {});
    }
    // A chat pushed held slides in now, its rows built in this frame.
    HeldOpenScope.ready(context);
  }

  // The chat that was read, shown, or told as failed.
  void _show(OpenedChat chat, ChatOpenMissed missed) {
    final session = switch (_lead) {
      final lead? => _makeSession(chat, missed, lead),
      null => null,
    };
    if (session == null) {
      _fail();
    } else {
      _chrome.opening.land();
    }
    setState(() => _session = session);
  }

  // The composer and the search leave the page: what of them is open closes,
  // and what was typed stays for the next try.
  void _fail() {
    _chrome.opening.fail();
    _chrome.search.close();
    if (_lead case final lead?) {
      lead.input
        ..composer.unfocus()
        ..presentation.hide();
    }
  }

  // Null, with [_error] set, when it could not be made: what it had
  // made is freed by then.
  ChatSession? _makeSession(
    OpenedChat chat,
    ChatOpenMissed missed,
    ChatLead lead,
  ) {
    _error = null;
    try {
      return ChatSession(
        dependencies: widget.dependencies,
        chat: chat,
        missed: lead.untold(missed),
        kind: widget.kind,
        title: widget.title ?? _l10n.chatFallbackTitle,
        surfaces: _surfaces,
        bulletinSurfaces: _bulletinSurfaces,
        reader: _reader!,
        header: _chrome.header,
        lead: lead,
        search: _chrome.search,
        environment: _environment!,
        view: View.of(context),
        softKeyboard: widget.softKeyboard,
      );
    } on Object catch (error, stackTrace) {
      _report(
        error,
        stackTrace,
        ErrorDescription('while making the session of a chat'),
      );
      return null;
    }
  }

  // Opens the chat again, or, of a chat that was read, makes its session
  // again; the composer first where that could not be made.
  void _retry() {
    if (_lead == null) {
      _makeLead();
      if (_lead == null) return;
      _chrome.opening.open();
      setState(() {});
    }
    if (_open.state case ChatOpenState$Opened(:final chat, :final missed)) {
      if (_session == null) _show(chat, missed);
      return;
    }
    unawaited(_open.open());
  }

  @override
  void dispose() {
    _open.removeListener(_onOpenChanged);
    // The list below has detached by now: the session writes where the reader
    // was while it was attached.
    _session?.dispose();
    _$leading?.dispose();
    _reader?.dispose();
    _open.dispose();
    _chrome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _open.state;
    // A chat that was read and has no session failed too.
    final failure = _error ?? state.mapOrNull(failed: (s) => s.error);
    return BulletinSurfacesScope(
      // The chat's host registers on this stack.
      surfaces: _bulletinSurfaces,
      child: _InheritedChatChrome(
        chrome: _chrome,
        lead: _lead,
        child: ControllerScope.value(
          _chrome.search,
          child: switch (_session) {
            final session? => _InheritedChatSession(
              session: session,
              child: widget.child,
            ),
            null => Builder(
              builder: (context) =>
                  widget.openingBuilder(context, error: failure, retry: _retry),
            ),
          },
        ),
      ),
    );
  }
}

class _InheritedChatChrome extends InheritedWidget {
  const _InheritedChatChrome({
    required this.chrome,
    required this.lead,
    required super.child,
  });

  final ChatPageChrome chrome;
  final ChatLead? lead;

  @override
  bool updateShouldNotify(_InheritedChatChrome oldWidget) =>
      !identical(chrome, oldWidget.chrome) || !identical(lead, oldWidget.lead);
}

class _InheritedChatSession extends InheritedWidget {
  const _InheritedChatSession({required this.session, required super.child});

  final ChatSession session;

  @override
  bool updateShouldNotify(_InheritedChatSession oldWidget) =>
      !identical(session, oldWidget.session);
}
