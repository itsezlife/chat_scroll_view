import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackClaim;
import 'package:chat_scroll_view_example/src/common/platform/cache_directory.dart';
import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_caption_dock.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/files_notice_sticker.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_documents.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:l/l.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// Turns a send plan into the demo chat's messages: one message per planned
/// send, a send group as one message listing its items, the caption on the
/// send the plan put it on, and the web's leading caption as a text message.
///
/// The demo's messages carry text, so a media item is a line naming it (and
/// its prepared size when it was prepared); a file from disk goes as a
/// document row, which the chat draws as one.
abstract final class ChatAttachMessages {
  /// The texts of [plan], in order. With [documents] a file from disk goes
  /// as a document row (`![name](file:id)`), registered there.
  static List<String> of(
    SendPlan$Ready plan, {
    Map<AttachItemId, PreparedMedia> prepared = const {},
    SentDocuments? documents,
  }) {
    String line(AttachItem item) {
      if (documents?.register(item) case final id?) {
        final name = item.facts.name ?? id;
        return '![$name](${DocumentEmbedResolver.scheme}:$id)';
      }
      final kind = switch (item.kind) {
        AttachKind.photo => '🖼',
        AttachKind.video => '🎬',
        AttachKind.animation => 'GIF',
        AttachKind.audio => '🎵',
        AttachKind.file => '📎',
      };
      final name = item.facts.name ?? item.id;
      final out = prepared[item.id];
      final size = switch (out?.dimensions) {
        final d? => ' ${d.width}×${d.height}',
        null => '',
      };
      return '$kind $name$size';
    }

    return [
      for (final send in plan.sends)
        switch (send) {
          PlannedSend$Single(:final item, :final caption) => [
            line(item),
            if (caption != null) caption.plain,
          ].join('\n'),
          final PlannedSend$Group group => [
            for (var i = 0; i < group.items.length; i++) ...[
              line(group.items[i]),
              ?group.captionOf(i)?.plain,
            ],
          ].join('\n'),
          PlannedSend$Text(:final caption) => caption.plain,
        },
    ];
  }

  /// The text a message of [send] shows beside its items as media: its
  /// caption (an album's on the item the plan put it on), empty without
  /// one.
  static String captionOf(PlannedSend send) => switch (send) {
    PlannedSend$Single(:final caption) => caption?.plain ?? '',
    final PlannedSend$Group group => [
      for (var i = 0; i < group.items.length; i++) ?group.captionOf(i)?.plain,
    ].join('\n'),
    PlannedSend$Text(:final caption) => caption.plain,
  };
}

/// Sends a plan's [sends] through the chat's outbox; see
/// [ChatAttach.sendPlanned].
typedef AttachPlanSender =
    void Function(
      List<PlannedSend> sends, {
      required List<String> bodies,
      required Map<AttachItemId, PreparedMedia> prepared,
      required Map<AttachItemId, PublishSource> sources,
      required List<List<Rect?>> origins,
    });

/// Picks what to send in place of the attach sheet or the confirm box: a
/// harness's picker, answering the outcome a surface would close with.
typedef AttachPicker = Future<AttachOutcome> Function(BuildContext context);

/// Takes a back press for the keyboard when one is up over [view]: the
/// focused field lets go, which takes the keyboard down. False with no
/// keyboard up (the back is the surface's).
@visibleForTesting
bool keyboardTakesBack(FlutterView view) {
  final focus = FocusManager.instance.primaryFocus;
  if (view.viewInsets.bottom <= 0 || focus == null) return false;
  focus.unfocus();
  return true;
}

/// The demo's **attach sheet host**: opens the sheet (Android, iOS) or the
/// confirm box (desktop, web) from the attach button, a drop or the file
/// dialog, moves the composer's text into the caption and back, parks the
/// keyboard, prepares the media at send and posts the messages.
final class ChatAttach extends AttachSheetHost {
  /// The attach host of one chat screen.
  ChatAttach({
    required this.dependencies,
    required this.composer,
    required this.bulletins,
    required this.send,
    this.sendPlanned,
    this.chatTitle,
    this.yieldKeyboard,
    this.returnKeyboard,
    this.holdChatPlayback,
    this.keyboardUp,
    this.ownKeyboard,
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

  /// The app's dependencies (the device library, the key-value store).
  final Dependencies dependencies;

  /// The chat's composer, whose text moves into the caption.
  final ComposerController composer;

  /// The app's surfaces: a refusal is told on the topmost live one (the
  /// sheet or the box while it is up; the chat once a send closed it, as
  /// the send's outcome).
  final BulletinSurfaces bulletins;

  /// Posts one message.
  final Future<void> Function(String text) send;

  /// Sends a plan's messages through the chat's outbox, one per planned
  /// send: each with the text the demo shows for it ([bodies]), the items'
  /// prepared files, the sources the items not prepared yet are prepared
  /// from in their publish jobs, and the picker's send origins (by planned
  /// send, each by item order). Null posts each text through [send]
  /// instead.
  final AttachPlanSender? sendPlanned;

  /// The chat's name: the picker viewer's title.
  final String? chatTitle;

  /// Puts the chat's panel in a raised keyboard's place as the sheet opens,
  /// so the chat does not move under it; true when it did.
  final bool Function()? yieldKeyboard;

  /// Gives the place back to the keyboard once the sheet has gone.
  final VoidCallback? returnKeyboard;

  /// Whether the soft keyboard is up for the chat now (not merely whether
  /// its field has focus: a field keeps focus with the keyboard down).
  final bool Function()? keyboardUp;

  /// Hands the soft keyboard to the sheet (true) and back (false).
  final ValueChanged<bool>? ownKeyboard;

  /// Holds the chat's animations under the sheet while it is up (the sheet
  /// plays its own); the returned function gives the hold back.
  final VoidCallback Function()? holdChatPlayback;
  VoidCallback? _chatHold;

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
  // Where the chat's saves are, a root of the Files page while it exists.
  late final Future<String?> _$saves = ChatSaveWiring.savesFolder();
  // Opened with the first sheet. A platform without a source picks through
  // the confirm box, so its sheet has no roots to offer.
  FileSource? _$source;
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
      SendOptionStore(dependencies.keyValueStore, policy: attachPolicy);

  /// The attach button. A press while the sheet (or the file picker) is
  /// opening or open does nothing: the sheet is modal, and the time before
  /// it shows must not open a second.
  Future<void> open(BuildContext context) async {
    if (_$opening) return;
    _$opening = true;
    try {
      _$context = context;
      if (picker case final pick?) {
        return await _finish(
          await pick(context),
          library: dependencies.deviceLibrary.library,
        );
      }
      if (policy.confirmBox != null) {
        final files = await (await _$intake).pickFiles();
        if (files.isEmpty || !context.mounted) return;
        return await openBox(context, files);
      }
      await _openSheet(context);
    } finally {
      _$opening = false;
    }
  }

  // Whether an open (the sheet, or the picker before the box) runs.
  var _$opening = false;

  Future<void> _openSheet(BuildContext context) async {
    final (intake, directory, saves) = await (_$intake, _$work, _$saves).wait;
    if (!context.mounted) return;
    final source = _$source ??=
        PlatformFileSource.create(appFolder: saves) ??
        CombinedFileSource(const []);
    final sent = dependencies.openSentHistory();
    final pictures = dependencies.filePictures;
    // One text: the caption starts as the chat's text, which stays in the
    // chat's field (nothing clears or blinks); see [_finish].
    final caption = composer.richText;
    final library = dependencies.deviceLibrary.library;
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
          keyboardWasUp: keyboardUp?.call() ?? composer.hasFocus,
        ),
        initialCaption: caption,
        optionStore: _store,
        pages: AttachPageRegistry([
          if (library != null)
            GalleryPage.create(
              library: library,
              label: 'Галерея',
              icon: const Icon(Icons.photo_library_outlined),
              players: dependencies.deviceLibrary.players,
              viewerTitle: chatTitle,
              statePicture: FilesNoticeSticker.ofGallery,
              camera: GalleryCamera(
                sessions: const PlatformCameraSessions(),
                outputDirectory: directory,
                cache: dependencies.captureCache,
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
            source: source,
            intake: intake,
            library: library,
            items: _$items,
            // The device's own first, where it has a source for them; what
            // the user sent stands in where that has none.
            recents: [
              ?PlatformRecentFiles.create(folders: [?saves]),
              sent,
            ],
            search: sent,
            // A sent one as it was sent, any other image from its file.
            thumbnailOf: (file) => sent.pictureOf(file) ?? pictures.of(file),
            noticePicture: FilesNoticeSticker.of,
            galleryPicture: FilesNoticeSticker.ofGallery,
            onOpenSettings: switch (library) {
              final library? => () => unawaited(library.openSettings()),
              null => null,
            },
            label: 'Файл',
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
        captures: dependencies.captureCache,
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
            ChatBulletins.notSent(rejection, ChatBulletinStrings.demo),
          );
          return;
        }
        var outputs = prepared;
        var sources = const <AttachItemId, PublishSource>{};
        if (outputs.isEmpty) {
          // The sheet hands the request over unprepared. Through the outbox
          // the messages go at once, each item prepared in its publish job
          // behind the row's local preview (the engine's preparation is the
          // same as this one); waiting here for every item showed nothing
          // for seconds with tens of them. Posted as texts, the items are
          // prepared here first, two at a time.
          final preparation = _preparation(await _$work, library);
          if (preparation != null) {
            if (sendPlanned != null) {
              sources = {
                for (final item in request.items)
                  if (preparation.inputOf(item) case final input?)
                    item.id: PublishSource.prepare(
                      input,
                      AttachPreparation.intentOf(item, request.options),
                    ),
              };
            } else {
              outputs = await preparation.prepareAll(request);
            }
          }
        }
        final ready = plan as SendPlan$Ready;
        final bodies = ChatAttachMessages.of(
          ready,
          prepared: outputs,
          documents: dependencies.sentDocuments,
        );
        if (sendPlanned case final sendPlan?) {
          sendPlan(
            ready.sends,
            bodies: bodies,
            prepared: outputs,
            sources: sources,
            origins: [
              for (final planned in ready.sends) outcome.originsOf(planned),
            ],
          );
          return;
        }
        for (final text in bodies) {
          await send(text);
        }
      case AttachOutcome$Custom():
        return;
    }
  }

  // --- AttachSheetHost ---

  @override
  bool get samplesGlass => ScrollLab.sheetSource.value;

  // The sheet owns focus while it is up: the chat's field lets go (hardware
  // keys go to the caption, not the chat), and a raised keyboard's place
  // goes to the chat's panel, so the chat stays put under the sheet.
  @override
  void opened(AttachSheetOpening opening) {
    _keyboardWasUp = opening.keyboardWasUp;
    _chatHold?.call();
    _chatHold = holdChatPlayback?.call();
    _panelForKeyboard = yieldKeyboard?.call() ?? false;
    composer.focusNode.unfocus();
    ownKeyboard?.call(true);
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
    _chatHold?.call();
    _chatHold = null;
    ownKeyboard?.call(false);
    AttachLog.log(
      AttachLog.chat,
      'close: the keyboard ${_panelForKeyboard
          ? "comes back in the panel's place"
          : _keyboardWasUp
          ? 'comes back to the field'
          : 'stays down (it was down at open)'}',
    );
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
      dependencies: dependencies,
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
    inlineContentBuilder: ContentViewSpans.builder(scope: dependencies.assets),
  );

  @override
  void restoreKeyboard() {
    if (_panelForKeyboard) {
      _panelForKeyboard = false;
      returnKeyboard?.call();
      return;
    }
    if (_keyboardWasUp) composer.focusNode.requestFocus();
  }

  @override
  void interaction(AttachInteraction interaction) {
    final text = switch (interaction) {
      AttachInteraction$CaptionTooLong(:final over) =>
        'Подпись длиннее на $over',
      AttachInteraction$Refused(reason: AttachRefusal.capReached) =>
        'Можно выбрать не больше 100',
      AttachInteraction$Refused(reason: AttachRefusal.kindNotAllowed) =>
        'Такие файлы здесь отправлять нельзя',
      AttachInteraction$Refused(reason: AttachRefusal.fileTooLarge) =>
        switch (_$selection?.limits.fileSizeLimit) {
          final bytes? => 'Файл больше ${bytes ~/ (1024 * 1024)} МБ',
          null => 'Файл слишком большой',
        },
      AttachInteraction$Refused(reason: AttachRefusal.emptyFile) =>
        'Пустой файл',
      AttachInteraction$Refused(reason: AttachRefusal.unreadable) =>
        'Не удалось открыть файл',
      AttachInteraction$VideoRefused(reason: AttachVideoRefusal.notAllowed) =>
        demoChromeStrings.attach.captureVideoNotAllowed,
      AttachInteraction$VideoRefused(reason: AttachVideoRefusal.microphone) =>
        demoChromeStrings.attach.captureMicrophoneDenied,
      AttachInteraction$FilesUnavailable() => 'Не удалось открыть файлы',
      AttachInteraction$OneSendRefused() =>
        'В медленном режиме можно отправить один альбом',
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
  void dispose() {
    boxOpen.dispose();
    if (_$source case final source?) unawaited(_release(source));
  }

  static Future<void> _release(FileSource source) async {
    try {
      await source.dispose();
    } on Object catch (error, stackTrace) {
      // A platform error's text can hold a path: its type is enough.
      l.w(
        'Attach: the file source was not released: ${error.runtimeType}',
        stackTrace,
      );
    }
  }
}
