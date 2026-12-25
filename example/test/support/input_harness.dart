import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_composer/chat_composer.dart'
    show
        ComposerClock,
        ComposerTimer,
        DraftOptionsBubbleBuilder,
        DraftOptionsPolicy,
        LinkPreviewDismissalPolicy;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_media.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/address_link_preview_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_link_previews.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_bottom_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/link_url_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listen/listen.dart' as listen;
import 'package:panel_presentation/panel_presentation.dart';
import 'package:viewport_scroll/viewport_scroll.dart' show ViewportScrollRouter;

import 'chat_actions_fake.dart';
import 'soft_keyboard_port_fake.dart';
import 'test_composer.dart';
import 'test_l10n.dart';

/// One chat's input set and bottom chrome under the app's scopes, as the chat
/// screen lays them out, over a filler where the chat is.
///
/// The set is created from the first dependencies with the view's size and
/// disposed with the harness, as the screen does. What it sends and edits is
/// logged.
final class InputRig {
  InputRig._(this.dependencies, this.keyboard, this.selection);

  /// The composer's groups; the rig disposes none of them.
  final TestComposer dependencies;

  /// The soft keyboard.
  final SoftKeyboardPort$Fake keyboard;

  /// The chat's selection, which hides the composer on touch and which back clears
  /// before the panel.
  final ChatSelectionController selection;

  bool Function()? _failSends;
  LinkPreviewResolver? _linkPreviewResolver;
  LinkPreviewDismissalPolicy? _linkPreviewDismissal;
  listen.ValueListenable<ChatCapabilities>? _capabilities;
  DraftOptionsPolicy? _draftOptionsPolicy;
  Future<ContentKey?> Function()? _onCreateSticker;
  DraftOptionsBubbleBuilder? _draftBubble;

  /// Bodies sent.
  final List<String> sent = <String>[];

  /// Messages sent, with their link preview fields.
  final List<ChatOutgoingMessage> messages = <ChatOutgoingMessage>[];

  /// Edits saved, as `id:body`.
  final List<String> edited = <String>[];

  /// Whether an edit may be saved; asked before each.
  bool maySave = true;

  /// When set, every send is refused with it.
  ChatActionOutcome? sendDenied;

  /// Kinds the user was asked to clear and agreed to.
  final List<SemanticKind> clearAsked = <SemanticKind>[];

  /// When set, the confirmation to clear recents stays up until the test
  /// completes it; otherwise the user agrees at once.
  Completer<bool>? clearAnswer;

  /// Media the composer handed over: pasted, or inserted by a keyboard.
  final List<List<PastedMedia>> pastedMedia = <List<PastedMedia>>[];

  /// Every pack "View pack" asked for, in order.
  final List<PackId> packsAsked = <PackId>[];

  /// One per pack asked for: the sheet that pack opened, which closes when
  /// the test completes it.
  final List<Completer<void>> packSheets = <Completer<void>>[];

  /// Every library edit the user asked for, as the set reported it.
  final List<AppliedEdit> libraryEdits = <AppliedEdit>[];

  /// The set under test, once the first frame is built.
  late ComposerSession set;

  /// The screen's bulletins, mounted over the stack as the chat mounts its.
  late BulletinController bulletins;

  // What the chat's own teller does with an outcome, as far as the set waits
  // for it or a test reads it.
  Future<void> _carryOut(ChatActionOutcome outcome) async {
    switch (outcome) {
      case ChatActionOutcome$OpensPack():
        final sheet = Completer<void>();
        packSheets.add(sheet);
        await sheet.future;
      case ChatActionOutcome$Done(
        notice: ChatActionNotice$LibraryEdited(:final applied),
      ):
        libraryEdits.add(applied);
      case _:
    }
  }

  late ChatId _chatId;
  ChatDataSource? _chatMessages;
  ComposerDrafts? _drafts;

  final GlobalKey _island = GlobalKey();
  final GlobalKey _space = GlobalKey();

  /// Pumps the rig into [tester]. [policy] is the platform's unless given,
  /// and so is [selectionPolicy]; [size] is the window. [chat], when given,
  /// fills the space under the composer where the screen has its chat.
  /// Link previews are looked up through [linkPreviewResolver] (the
  /// address alone by default) under [linkPreviewDismissal] (the
  /// platform's), for the chat `rig-chat`, whose rights are [capabilities]
  /// (none: everything allowed). The strip opens the draft options of
  /// [draftOptionsPolicy] (the platform's), drawing the live preview with
  /// [draftBubble] (none: the set's stand-in). [navigatorObservers] go on
  /// the app's navigator (the app's keyboard observer, for one). The chat
  /// is [chatId] with [messages], its unsent text kept in [drafts].
  static Future<InputRig> pump(
    WidgetTester tester, {
    required TestComposer dependencies,
    PanelPresentationPolicy? policy,
    ChatSelectionPolicy? selectionPolicy,
    Size size = const Size(400, 800),
    SoftKeyboardPort$Fake? keyboard,
    bool Function()? failSends,
    int? messageLengthLimit = AppConfig.defaultMessageLengthMax,
    Widget? chat,
    LinkPreviewResolver? linkPreviewResolver,
    LinkPreviewDismissalPolicy? linkPreviewDismissal,
    listen.ValueListenable<ChatCapabilities>? capabilities,
    DraftOptionsPolicy? draftOptionsPolicy,
    DraftOptionsBubbleBuilder? draftBubble,
    List<NavigatorObserver> navigatorObservers = const [],
    Future<ContentKey?> Function()? onCreateSticker,
    ChatId chatId = const ChatId('rig-chat'),
    ChatDataSource? messages,
    ComposerDrafts? drafts,
  }) async {
    final rig =
        InputRig._(
            dependencies,
            keyboard ?? SoftKeyboardPort$Fake(),
            ChatSelectionController(policy: selectionPolicy),
          )
          .._failSends = failSends
          .._linkPreviewResolver = linkPreviewResolver
          .._linkPreviewDismissal = linkPreviewDismissal
          .._capabilities = capabilities
          .._draftOptionsPolicy = draftOptionsPolicy
          .._draftBubble = draftBubble
          .._onCreateSticker = onCreateSticker
          .._chatId = chatId
          .._chatMessages = messages
          .._drafts = drafts;
    addTearDown(() async {
      rig.selection.dispose();
      await rig.keyboard.dispose();
    });
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        navigatorObservers: navigatorObservers,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: _Screen(
          rig: rig,
          policy: policy,
          messageLengthLimit: messageLengthLimit,
          chat: chat,
        ),
      ),
    );
    return rig;
  }

  /// The composer's text field (the panel's search field is another).
  ///
  /// Found by the focus node it holds: the composer's editable is a leaf
  /// package's type, which a host does not name (and which is not Flutter's
  /// `EditableText`).
  Finder get field => find.byWidgetPredicate(
    (widget) => widget is Focus && widget.focusNode == set.composer.focusNode,
  );

  /// Types [text] into the composer's field as the platform keyboard does.
  ///
  /// `WidgetTester.enterText` needs Flutter's own `EditableText`, which the
  /// composer's field is not.
  Future<void> typeInField(WidgetTester tester, String text) async {
    set.composer.requestFocus();
    await tester.pump();
    tester.testTextInput.enterText(text);
    await tester.pump();
  }

  /// The composer's glass island.
  Finder get island => find.byKey(_island);

  /// The composer's action [id].
  Finder action(String id) => find.byKey(ValueKey<String>(id));

  /// Taps the composer's action [id] and runs a frame.
  Future<void> tapAction(WidgetTester tester, String id) async {
    await tester.tap(action(id));
    await tester.pump();
  }

  /// Runs frames until nothing is moving or [limit] has passed, and for at
  /// least 100 ms: a keyboard reading is confirmed by a timer, not a frame.
  Future<void> settle(
    WidgetTester tester, [
    Duration limit = const Duration(seconds: 3),
  ]) async {
    final start = tester.binding.clock.now();
    final end = start.add(limit);
    final least = start.add(const Duration(milliseconds: 100));
    do {
      await tester.pump(const Duration(milliseconds: 16));
    } while ((tester.binding.hasScheduledFrame ||
            tester.binding.clock.now().isBefore(least)) &&
        tester.binding.clock.now().isBefore(end));
  }
}

/// The chat's commands, logged by the rig.
final class _RigActions extends ChatActions$Fake {
  _RigActions(this.rig);

  final InputRig rig;

  @override
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message) async {
    if (rig._failSends?.call() ?? false) throw Exception('network');
    if (rig.sendDenied case final denied?) return denied;
    rig.sent.add(message.body);
    rig.messages.add(message);
    return const ChatActionOutcome.quiet();
  }

  @override
  Future<ChatActionOutcome> edit(
    int messageId,
    String text, {
    Map<MediaItemId, bool> spoilers = const {},
  }) async {
    rig.edited.add('$messageId:$text');
    return const ChatActionOutcome.quiet();
  }

  @override
  ChatActionOutcome sendPasted(List<PastedMedia> media) {
    rig.pastedMedia.add(media);
    return const ChatActionOutcome.quiet();
  }

  @override
  LibraryActions get library => _RigLibraryActions(rig);
}

final class _RigLibraryActions extends Fake implements LibraryActions {
  _RigLibraryActions(this.rig);

  final InputRig rig;

  @override
  Future<ChatActionOutcome> openPack(
    PackId? id, {
    ContentKey? previewEmoji,
  }) async {
    if (id == null) return const ChatActionOutcome.quiet();
    rig.packsAsked.add(id);
    return ChatActionOutcome.opensPack(
      id,
      kind: PackKind.stickers,
      canPick: true,
    );
  }

  @override
  ChatActionOutcome edit(LibraryEdit edit) => ChatActionOutcome.done(
    ChatActionNotice.libraryEdited(
      rig.dependencies.panel.packs.libraryShown.apply(edit),
    ),
  );

  @override
  ChatActionOutcome editPack(LibraryPackEdit edit) => this.edit(edit);
}

/// The questions of the chat, answered by the rig.
final class _RigSurfaces extends Fake implements ChatSurfaces {
  _RigSurfaces(this.rig);

  final InputRig rig;

  @override
  Future<bool> confirmClearRecents(SemanticKind kind) async {
    rig.clearAsked.add(kind);
    return rig.clearAnswer?.future ?? Future.value(true);
  }

  @override
  Future<String?> askForLink(BuildContext field, String? currentUrl) =>
      LinkUrlDialog.promptOver(rig.dependencies.clipboard)(field, currentUrl);

  @override
  AppLocalizations get l10n => TestL10n.ru;

  @override
  Future<ContentKey?> createSticker() async => rig._onCreateSticker?.call();

  @override
  Future<bool> confirmPastedMedia(List<PastedMedia> media) async => true;
}

/// The media half of the rig's edits: none of it changes.
final class _RigMedia implements ComposerMedia {
  _RigMedia(this.rig);

  final InputRig rig;

  @override
  bool maySaveText(int id) => rig.maySave;

  @override
  Map<MediaItemId, bool> spoilersOf(int id) => const {};

  @override
  Future<bool?> takePasted(List<PastedMedia> media) async => null;
}

class _Screen extends StatefulWidget {
  const _Screen({
    required this.rig,
    required this.policy,
    required this.messageLengthLimit,
    this.chat,
  });

  final InputRig rig;
  final PanelPresentationPolicy? policy;
  final int? messageLengthLimit;
  final Widget? chat;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  ComposerSession? _input;

  late final BulletinController _bulletins = _rig.bulletins =
      BulletinController();

  /// The bulletins' obstruction: the chat's bottom padding, as the screen
  /// gives it.
  MappedValueListenable<double, EdgeInsets>? _obstruction;

  InputRig get _rig => widget.rig;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final input = _input ??= _rig.set = ComposerSession(
      dependencies: _rig.dependencies.composer,
      view: View.of(context),
      actions: _RigActions(_rig),
      surfaces: _RigSurfaces(_rig),
      media: _RigMedia(_rig),
      createsStickers: _rig._onCreateSticker != null,
      onOutcome: _rig._carryOut,
      keyboard: _rig.keyboard,
      policy: widget.policy,
      messageLengthLimit: widget.messageLengthLimit,
      chat: ComposerChat(
        id: _rig._chatId,
        messages: _rig._chatMessages,
        drafts: _rig._drafts,
        selection: _rig.selection,
        capabilities: _rig._capabilities,
      ),
      linkPreviews: ComposerLinkPreviews(
        resolver:
            _rig._linkPreviewResolver ?? const AddressLinkPreviewResolver(),
        dismissal: _rig._linkPreviewDismissal,
        optionsPolicy: _rig._draftOptionsPolicy,
        optionsBubble: _rig._draftBubble,
        optionsClock: const _TestClock(),
      ),
    );
    _obstruction ??= input.insets.bottomPadding.map(
      (bottom) => EdgeInsets.only(bottom: bottom),
    );
    final safe = MediaQuery.viewPaddingOf(context);
    input
      ..updateEnvironment(
        size: MediaQuery.sizeOf(context),
        safeTop: safe.top,
        safeBottom: safe.bottom,
      )
      ..applyTheme(ChromeThemeScope.composerOf(context));
  }

  @override
  void dispose() {
    _obstruction?.dispose();
    _input?.dispose();
    _bulletins.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final input = _input!;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: BulletinHost(
        controller: _bulletins,
        obstruction: _obstruction,
        tracksObstruction: true,
        // The screen's key routing: the panel under the mouse takes the
        // scroll keys, else the chat. The rig leaves the focus where tests
        // put it (no focus holding).
        child: ViewportScrollRouter(
          child: Stack(
            key: _rig._space,
            children: [
              if (widget.chat case final chat?) Positioned.fill(child: chat),
              Positioned.fill(
                // The chat gives a docked section its room, as the screen does:
                // only the padding follows the inset, the chat is not rebuilt.
                child: ValueListenableBuilder<double>(
                  valueListenable: input.insets.inlineEnd,
                  builder: (context, inlineEnd, child) => Padding(
                    padding: EdgeInsetsDirectional.only(end: inlineEnd),
                    child: child,
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ChatBottomChrome(
                      input: input,
                      selection: _rig.selection,
                      islandKey: _rig._island,
                      anchorSpace: _rig._space,
                      bulletins: _bulletins,
                    ),
                  ),
                ),
              ),
              if (!ChatBottomChrome.replacesKeyboard(input))
                Positioned.fill(
                  child: PanelPresentationView(controller: input.presentation),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A unicode emoji key.
ContentKey$Unicode emojiKey(String glyph) => ContentKey$Unicode(glyph);

/// The composer clock on the test's fake time: the guards of the draft
/// options read the time, which `DateTime.now` would give from the wall.
final class _TestClock implements ComposerClock {
  const _TestClock();

  @override
  DateTime now() => TestWidgetsFlutterBinding.instance.clock.now();

  @override
  ComposerTimer after(Duration delay, void Function() callback) =>
      _TestTimer(Timer(delay, callback));
}

final class _TestTimer implements ComposerTimer {
  _TestTimer(this._timer);

  final Timer _timer;

  @override
  void cancel() => _timer.cancel();
}
