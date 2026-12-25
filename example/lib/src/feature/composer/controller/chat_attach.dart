import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackClaim;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/platform/cache_directory.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_caption_dock.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/panel_playback_hold.dart'
    show ChatPlaybackClaim;
import 'package:chat_scroll_view_example/src/feature/composer/model/attach_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// The chat's composer under an attach surface, as the surface takes the
/// keyboard and the chat's playback over and gives them back.
abstract interface class AttachUnderlay {
  /// Whether the soft keyboard is up for the chat now (not merely whether
  /// its field has focus: a field keeps focus with the keyboard down).
  bool get keyboardUp;

  /// Puts the chat's panel in a raised keyboard's place as the surface
  /// opens, so the chat does not move under it; true when it did.
  bool yieldKeyboardToPanel();

  /// Gives the place back to the keyboard once the surface has gone.
  void handOffToKeyboard();

  /// Hands the soft keyboard to the surface (true) and back (false).
  set surfaceOwnsKeyboard(bool owned);

  /// Holds the chat's animations under the surface, which plays its own.
  ChatPlaybackClaim holdChatPlayback();
}

/// Picks what to send in place of the attach sheet or the confirm box: a
/// harness's picker, answering the outcome a surface would close with.
typedef AttachPicker = Future<AttachOutcome> Function(BuildContext context);

/// The app's **attach sheet host**: opens the sheet (Android, iOS) or the
/// confirm box (desktop, web) from the attach button, a drop or the file
/// dialog, moves the composer's text into the caption and back, parks the
/// keyboard, prepares the media at send and posts the messages.
final class ChatAttach extends AttachSheetHost {
  /// The attach host of one chat screen.
  ChatAttach({
    required this.dependencies,
    required this.composer,
    required this.bulletins,
    required this.actions,
    required this.l10n,
    this.underlay,
    this.chatTitle,
    this.capabilities,
    this.picker,
  });

  /// Stands in for the sheet and the box: the attach button takes what it
  /// answers as the outcome a surface closed with. The app leaves this
  /// null.
  final AttachPicker? picker;

  /// The chat's rights over the picker: the kinds it lets join, slow mode's
  /// one send and the chat's caption, file and album limits, applied over
  /// [limits] while the sheet or the box is up; null allows everything.
  final AttachCapabilities? capabilities;

  /// What attaching takes from the app.
  final AttachDependencies dependencies;

  /// The chat's composer, whose text moves into the caption.
  final ComposerController composer;

  /// The app's texts, read for each: the language may change while the chat
  /// is open.
  final AppLocalizations Function() l10n;

  /// The app's surfaces: a refusal is told on the topmost live one (the
  /// sheet or the box while it is up; the chat once a send closed it, as
  /// the send's outcome).
  final BulletinSurfaces bulletins;

  /// The chat's commands: a plan's messages are sent through them, one per
  /// planned send, the items not prepared yet prepared in their own jobs.
  final ChatActions actions;

  /// The chat's composer and playback under the surface; null holds nothing.
  final AttachUnderlay? underlay;

  /// The chat's name: the picker viewer's title.
  final String? chatTitle;

  ChatPlaybackClaim? _chatHold;

  // Whether the open put the chat's panel in the keyboard's place.
  bool _panelForKeyboard = false;

  // The sheet's back claim, on top of the chat's own while the sheet is up.
  ChatPreImeBackClaim? _backClaim;
  // The view the open sheet is in, and the docks of its captions (the
  // sheet's, a viewer's over it), the topmost last.
  FlutterView? _view;
  final List<ChatCaptionDock> _docks = [];
  ValueGetter<Future<bool>>? _back;

  /// The sheet or box family of this platform.
  final AttachSheetPolicy policy = AttachSheetPolicy.current();

  /// The model's family of this platform.
  final AttachPolicy attachPolicy = AttachPolicy.forPlatform(
    switch (defaultTargetPlatform) {
      TargetPlatform.android => AttachHostPlatform.android,
      TargetPlatform.iOS => AttachHostPlatform.iOS,
      TargetPlatform.macOS => AttachHostPlatform.macOS,
      TargetPlatform.windows => AttachHostPlatform.windows,
      TargetPlatform.linux => AttachHostPlatform.linux,
      TargetPlatform.fuchsia => AttachHostPlatform.fuchsia,
    },
    isWeb: kIsWeb,
  );

  /// The host's own limits, before the chat's [capabilities] narrow them:
  /// no timers (a group chat), scheduling allowed. The kinds, the caption,
  /// file and album limits and one-send mode are the chat's, derived from
  /// its capabilities by the picker.
  static const AttachLimits limits = AttachLimits(timerAllowed: false);

  // The selection of the open picker: its limits are the chat's, live.
  AttachSelection? _$selection;

  AttachSelection _select() =>
      _$selection = AttachSelection(policy: attachPolicy, limits: limits);

  late final Future<FileIntake> _$intake = PlatformIntake.fileIntake();
  late final Future<String> _$work = workDirectory();
  final IntakeItems _$items = IntakeItems();
  ConfirmBoxController? _$box;
  bool _keyboardWasUp = false;
  BuildContext? _$context;

  /// Whether a confirm box is up (one at a time: later routes add to it).
  final ValueNotifier<bool> boxOpen = ValueNotifier(false);

  /// The platform's drop source, on a family that picks through the box.
  late final DropSource? dropSource = policy.confirmBox == null
      ? null
      : PlatformIntake.dropSource();

  /// The attach work folder, where prepared items and camera shots are
  /// written, made when it is not there; empty where there are no files
  /// (the web).
  ///
  /// Made here because the platform encoders write into it and make no
  /// folder: on a fresh install every library photo failed its
  /// preparation as unreadable on iOS, where nothing else had made it.
  static Future<String> workDirectory() async =>
      await $madeCacheDirectory('attach') ?? '';

  SendOptionStore get _store =>
      SendOptionStore(dependencies.options, policy: attachPolicy);

  /// The attach button. A press while the sheet (or the file picker) is
  /// opening or open does nothing: the page opens one thing at a time
  /// ([AppNavigator.open]), and the time before the sheet shows must not
  /// open a second.
  Future<void> open(BuildContext context) =>
      AppNavigator.open<void>(context, () => _open(context));

  Future<void> _open(BuildContext context) async {
    _$context = context;
    if (picker case final pick?) {
      return await _finish(
        await pick(context),
        library: dependencies.library.library,
      );
    }
    if (policy.confirmBox != null) {
      final files = await (await _$intake).pickFiles();
      if (files.isEmpty || !context.mounted) return;
      return await openBox(context, files);
    }
    await _openSheet(context);
  }

  Future<void> _openSheet(BuildContext context) async {
    final intake = await _$intake;
    final directory = await _$work;
    if (!context.mounted) return;
    // One text: the caption starts as the chat's text, which stays in the
    // chat's field (nothing clears or blinks); see [_finish].
    final caption = composer.richText;
    final library = dependencies.library.library;
    // Back goes to the topmost surface: the sheet's claim stacks over the
    // panel's and is taken before the keyboard sees it, so it does what the
    // keyboard would first: a raised keyboard (a focused caption, in the
    // sheet or in the viewer over it) goes down, and only the next back pops
    // the top route of the sheet's navigator: the sheet itself (which asks
    // before dropping a selection), or what a page pushed over it.
    final navigator = Navigator.of(context);
    final view = View.of(context);
    Future<bool> back() async {
      // The caption's dock first, in the chat's order (its panel, a
      // hand-off under way); then a raised keyboard; then the sheet.
      // The topmost caption's dock: the viewer's over the sheet's.
      if (_docks.lastOrNull?.handleBack() ?? false) return true;
      if (keyboardTakesBack(view)) return true;
      unawaited(navigator.maybePop());
      return true;
    }

    _back = back;
    _view = view;
    _backClaim = ChatPreImeBackClaim.push(back);
    final AttachOutcome outcome;
    try {
      outcome = await AttachSheet.show(
        context,
        policy: policy,
        selection: _select(),
        host: this,
        capabilities: capabilities,
        opening: AttachSheetOpening(
          keyboardWasUp: underlay?.keyboardUp ?? composer.hasFocus,
        ),
        initialCaption: caption,
        optionStore: _store,
        pages: AttachPageRegistry([
          if (library != null)
            GalleryPage.create(
              library: library,
              label: l10n().attachGalleryTab,
              icon: const Icon(Icons.photo_library_outlined),
              players: dependencies.library.players,
              viewerTitle: chatTitle,
              camera: GalleryCamera(
                sessions: const PlatformCameraSessions(),
                outputDirectory: directory,
                cache: dependencies.captures,
                systemCamera: intake,
                // A send also puts the camera's shots into the gallery,
                // per the attach policy; on Android in the app's folder,
                // as the chat's own saves.
                gallerySaver: dependencies.saver,
                galleryAlbum:
                    Theme.of(context).platform == TargetPlatform.android
                    ? ChatSaveWiring.subfolder
                    : null,
              ),
            ),
          FilesPage.create(
            intake: intake,
            library: library,
            items: _$items,
            label: l10n().attachFilesTab,
            icon: const Icon(Icons.insert_drive_file_outlined),
          ),
        ]),
      );
    } finally {
      _backClaim?.pop();
      _backClaim = null;
      _back = null;
      _view = null;
    }
    await _finish(outcome, library: library);
  }

  /// Opens the confirm box with [files], or adds them to the open one.
  Future<void> openBox(
    BuildContext context,
    List<IntakeFile> files, {
    bool? asFiles,
  }) async {
    if (_$box case final box? when box.isOpen) {
      box.addFiles(files);
      return;
    }
    final intake = await _$intake;
    final directory = await _$work;
    if (!context.mounted) return;
    final caption = composer.richText;
    final box = _$box = ConfirmBoxController(
      policy: policy,
      selection: _select(),
      capabilities: capabilities,
      intake: intake,
      host: this,
      initialCaption: caption,
      store: _store,
      asFiles: asFiles,
      items: _$items,
      preparation: _preparation(directory, null),
    )..addFiles(files);
    boxOpen.value = true;
    final outcome = await ConfirmBox.show(context, controller: box);
    boxOpen.value = false;
    _$box = null;
    await _finish(outcome);
    box.dispose();
  }

  AttachPreparation? _preparation(String directory, MediaLibrary? library) =>
      preparationIn(
        directory,
        library: library,
        items: _$items,
        captures: dependencies.captures,
      );

  /// The app's media preparation, writing into [directory] (the attach
  /// work folder, [workDirectory]): the platform's preparer, two items at
  /// a time, library assets read from [library], picked files' blobs from
  /// [items] and camera shots from their files in [captures]. Null without
  /// a folder (the web), where nothing is prepared.
  ///
  /// The attach host prepares through it before a post, and the transfer
  /// engine's publish jobs through it after an outbox send (with
  /// [thumbnailFile], so the job's journal names the thumbnail), so an
  /// item is prepared the same way either way.
  static AttachPreparation? preparationIn(
    String directory, {
    MediaLibrary? library,
    IntakeItems? items,
    CaptureCache? captures,
    bool thumbnailFile = false,
  }) {
    if (directory.isEmpty) return null;
    return AttachPreparation.withPreparer(
      MediaPreparer(
        codec: const PlatformPreparationCodec(),
        transcoder: const PlatformTranscoder(),
        outputDirectory: directory,
      ),
      PreparationPolicy.forPlatform(defaultTargetPlatform),
      library: library,
      items: items,
      captures: captures,
      concurrency: 2,
      thumbnailFile: thumbnailFile,
    );
  }

  Future<void> _finish(AttachOutcome outcome, {MediaLibrary? library}) async {
    switch (outcome) {
      case AttachOutcome$Cancelled(:final caption):
        // The caption edited is the chat's text now; unchanged, the field
        // is left as it is.
        if (caption != composer.richText) composer.restore(caption);
      case AttachOutcome$Send(:final request, :final prepared):
        // The text went with the media: the chat's field empties.
        if (!request.caption.isEmpty) composer.clear();
        // The limits the picker sent under: the chat's, as they were then.
        final plan = planSend(
          request,
          attachPolicy,
          _$selection?.limits ?? limits,
        );
        if (plan case SendPlan$Rejected(:final rejection)) {
          bulletins.show(
            ChatBulletins.notSent(rejection, ChatBulletinStrings.of(l10n())),
          );
          return;
        }
        // The sheet hands the request over unprepared: the messages go at
        // once, each item prepared in its publish job behind the row's local
        // preview; waiting here for every item would show nothing for
        // seconds with tens of them.
        final preparation = prepared.isEmpty
            ? _preparation(await _$work, library)
            : null;
        final sends = (plan as SendPlan$Ready).sends;
        // A refused send is told by the outbox's denial.
        unawaited(
          actions.sendPlanned(
            sends,
            prepared: prepared,
            sources: {
              if (preparation != null)
                for (final item in request.items)
                  if (preparation.inputOf(item) case final input?)
                    item.id: PublishSource.prepare(
                      input,
                      AttachPreparation.intentOf(item, request.options),
                    ),
            },
            origins: [for (final planned in sends) outcome.originsOf(planned)],
          ),
        );
      case AttachOutcome$Custom():
        return;
    }
  }

  // --- AttachSheetHost ---

  @override
  bool get samplesGlass => dependencies.samplesGlass.value;

  // The sheet owns focus while it is up: the chat's field lets go (hardware
  // keys go to the caption, not the chat), and a raised keyboard's place
  // goes to the chat's panel, so the chat stays put under the sheet.
  @override
  void opened(AttachSheetOpening opening) {
    _keyboardWasUp = opening.keyboardWasUp;
    _chatHold?.release();
    _chatHold = underlay?.holdChatPlayback();
    _panelForKeyboard = underlay?.yieldKeyboardToPanel() ?? false;
    composer.focusNode.unfocus();
    underlay?.surfaceOwnsKeyboard = true;
    AttachLog.log(
      AttachLog.chat,
      'open: keyboard ${_keyboardWasUp ? 'up' : 'down'}, its place '
      '${_panelForKeyboard ? "to the chat's panel" : 'not taken'}, focus '
      '${_focusName()}',
    );
    // The panel that came up claimed back over the sheet: the sheet's claim
    // goes back on top, the topmost surface taking back first.
    if (_panelForKeyboard) {
      if (_back case final back?) {
        _backClaim?.pop();
        _backClaim = ChatPreImeBackClaim.push(back);
      }
    }
  }

  // The sheet has gone: the chat plays again.
  @override
  void closed(AttachSheetOpening opening) {
    _chatHold?.release();
    _chatHold = null;
    underlay?.surfaceOwnsKeyboard = false;
    AttachLog.log(
      AttachLog.chat,
      'close: the keyboard ${_panelForKeyboard
          ? "comes back in the panel's place"
          : _keyboardWasUp
          ? 'comes back to the field'
          : 'stays down (it was down at open)'}',
    );
  }

  /// Takes a back press for the keyboard when one is up over [view]: the
  /// focused field lets go, which takes the keyboard down. False with no
  /// keyboard up (the back is the surface's).
  @visibleForTesting
  static bool keyboardTakesBack(FlutterView view) {
    final focus = FocusManager.instance.primaryFocus;
    if (view.viewInsets.bottom <= 0 || focus == null) return false;
    focus.unfocus();
    return true;
  }

  static String _focusName() {
    final focus = FocusManager.instance.primaryFocus;
    return focus == null
        ? 'none'
        : (focus.debugLabel ?? focus.runtimeType.toString());
  }

  // After the sheet: the keyboard comes back in the panel's place, or the
  // field takes focus back where no panel stood in for it.
  // The caption's emoji button brings the chat's emoji page, alone, in the
  // keyboard's place.
  @override
  AttachCaptionDock? createCaptionDock(ComposerController caption) {
    final view = _view;
    if (view == null) return null;
    late final ChatCaptionDock dock;
    dock = ChatCaptionDock(
      emoji: dependencies.emoji,
      recents: dependencies.recents,
      keyboardHeights: dependencies.keyboardHeights,
      view: view,
      caption: caption,
      onDispose: () {
        _docks.remove(dock);
        // The dock under it reads the keyboard again.
        _docks.lastOrNull?.paused = false;
      },
    );
    // The keyboard is the new caption's: the one under it reads none.
    _docks.lastOrNull?.paused = true;
    _docks.add(dock);
    return dock;
  }

  // The caption draws inline content as the chat's composer does: custom
  // and animated emoji through the app's content assets.
  @override
  ComposerTextController? createCaptionText() => ComposerTextController(
    inlineContentBuilder: ContentViewSpans.builder(
      scope: dependencies.emoji.assets,
    ),
  );

  @override
  void restoreKeyboard() {
    if (_panelForKeyboard) {
      _panelForKeyboard = false;
      underlay?.handOffToKeyboard();
      return;
    }
    if (_keyboardWasUp) composer.focusNode.requestFocus();
  }

  @override
  void interaction(AttachInteraction interaction) {
    final l10n = this.l10n();
    final text = switch (interaction) {
      AttachInteraction$CaptionTooLong(:final over) => l10n.attachCaptionOver(
        over,
      ),
      AttachInteraction$Refused(reason: AttachRefusal.capReached) =>
        l10n.attachTooMany(100),
      AttachInteraction$Refused(reason: AttachRefusal.kindNotAllowed) =>
        l10n.attachKindNotAllowed,
      AttachInteraction$Refused(reason: AttachRefusal.fileTooLarge) =>
        switch (_$selection?.limits.fileSizeLimit) {
          final bytes? => l10n.attachFileOverLimit(bytes ~/ (1024 * 1024)),
          null => l10n.attachFileTooLarge,
        },
      AttachInteraction$Refused(reason: AttachRefusal.emptyFile) =>
        l10n.attachEmptyFile,
      AttachInteraction$VideoRefused(reason: AttachVideoRefusal.notAllowed) =>
        l10n.attachCaptureVideoNotAllowed,
      AttachInteraction$VideoRefused(reason: AttachVideoRefusal.microphone) =>
        l10n.attachCaptureMicrophoneDenied,
      AttachInteraction$OneSendRefused() => l10n.attachSlowModeAlbum,
    };
    bulletins.show(ChatBulletins.notice(text));
  }

  @override
  Future<SendSchedule?> pickSchedule(BuildContext context) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null) return null;
    return SendSchedule.at(
      DateTime(day.year, day.month, day.day, time.hour, time.minute),
    );
  }

  @override
  void openExternalPicker() {
    final context = _$context;
    if (context == null) return;
    unawaited(
      _$intake.then((intake) async {
        final files = await intake.pickFiles(
          filter: IntakeFilter.imagesAndVideos,
        );
        if (files.isEmpty || !context.mounted) return;
        await openBox(context, files);
      }),
    );
  }

  /// Releases what the host made.
  void dispose() => boxOpen.dispose();
}
