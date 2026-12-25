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
import 'package:chat_scroll_view_example/src/feature/composer/data/pasted_files.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/box_emoji_popup.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_box_album.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_caption_dock.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_drop_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/attach_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_text_emoji.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/demo_editor_skin.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/sent_documents.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:content_model/content_model.dart'
    show PastedMedia, RichClipboard, RichText;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide RichText;
import 'package:message_media/message_media.dart' show MessageMediaPolicy;
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaKey, MediaKey$Local, PixelEncoder, PreparedMedia, VideoExcerpts;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles, EditSkin, EditSlots;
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
      final kind = switch (item.effectiveKind) {
        AttachKind.photo => '🖼',
        AttachKind.video => '🎬',
        AttachKind.animation => 'GIF',
        AttachKind.audio => '🎵',
        AttachKind.file => '📎',
      };
      final name = AttachPreparation.fileNameOf(item) ?? item.id;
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

/// Sends a plan's [sends] through the chat's outbox; completes once every
/// one is journaled. See [ChatAttach.sendPlanned].
typedef AttachPlanSender =
    Future<void> Function(
      List<PlannedSend> sends, {
      required List<String> bodies,
      required Map<AttachItemId, PreparedMedia> prepared,
      required Map<AttachItemId, PublishSource> sources,
      required List<List<Rect?>> origins,
    });

/// Picks what to send in place of the attach sheet or the confirm box: a
/// harness's picker, answering the outcome a surface would close with.
typedef AttachPicker = Future<AttachOutcome> Function(BuildContext context);

/// Puts [send]'s item into the message being edited, with its caption as the
/// text: from [prepared], or from [source] in the edit's own job.
typedef AttachReplaceCommit =
    void Function(
      PlannedSend$Single send, {
      PreparedMedia? prepared,
      PublishSource? source,
    });

/// An open of the picker that brings a sent message new media instead of a
/// send: one item of the kinds the message takes, with the message's text as
/// its caption. It reads and writes no attach draft and no remembered send
/// option, and gives no keyboard back when it closes.
final class AttachReplacement {
  /// An open that ends in [commit], or in [onCancelled].
  const AttachReplacement({
    required this.capabilities,
    required this.limits,
    required this.caption,
    required this.commit,
    this.onCancelled,
    this.denial,
    this.spoiler = false,
    this.offersMedia = true,
    this.offersFiles = true,
  });

  /// The chat's rights as the message narrows them: what it does not take is
  /// denied with the reason.
  final AttachCapabilities capabilities;

  /// One item, with none of the options of a send.
  final AttachLimits limits;

  /// The message's text as it is edited now.
  final RichText caption;

  /// Whether the page of photos and videos stands: an album of files takes
  /// none.
  final bool offersMedia;

  /// Whether the page of files stands: an album of photos takes none.
  final bool offersFiles;

  /// Whether what is picked goes as a file whatever it is.
  bool get asFile => !offersMedia && limits.sendAsFileAllowed;

  /// Whether what is picked starts behind a spoiler, as the media it replaces.
  final bool spoiler;

  /// Why what is picked cannot take the place now, in words; asked at Save by
  /// a box for edits, which shows them and stays.
  final String? Function(AttachItem item, {required bool asFile})? denial;

  /// Takes the item at Done.
  final AttachReplaceCommit commit;

  /// Takes the caption back when the picker closes without an item.
  final ValueChanged<RichText>? onCancelled;
}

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
    this.chatKey,
    this.allowsCover = false,
    MessageMediaPolicy? media,
    this.encoder = const PlatformPixelEncoder(),
    this.transcoder = const PlatformTranscoder(),
    DropSource? Function()? drops,
  }) : _drops = drops ?? _platformDrops,
       media = media ?? MessageMediaPolicy.platform();

  // Makes a source of dragged files, one for each surface that takes them: the
  // platform's, which a test replaces.
  final DropSource? Function() _drops;
  static DropSource? _platformDrops() =>
      PlatformIntake.dropSource(directory: workDirectory);

  /// How the chat's messages lay media out, which the box does alike.
  final MessageMediaPolicy media;

  /// Whether a video sent to this chat may have a cover the user chooses.
  final bool allowsCover;

  /// Writes the edited photos: the platform's encoder, which a test
  /// replaces.
  final PixelEncoder encoder;

  /// Reads the videos to edit and applies their edits: the platform's, which a
  /// test replaces.
  final Transcoder transcoder;

  /// Names the chat for its attach draft, asked at each open: what was
  /// picked and edited comes back after the app was closed in the middle.
  /// Null, or a null answer, for a chat that keeps none.
  final String? Function()? chatKey;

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

  // What the open picker replaces; null for a send.
  AttachReplacement? _$replacing;

  // What an open that has closed is still sending or letting go: the next
  // open waits for it, or it would read the draft just sent.
  Future<void>? _$ending;

  /// Starts one open of the picker: its selection, with the chat's kept
  /// draft in it, and the editor over it. One that is [replacing] media starts
  /// with [item] alone, or empty.
  Future<_AttachOpen> _begin(
    EditSkin skin, {
    AttachReplacement? replacing,
    AttachItem? item,
  }) async {
    await _$ending;
    final edits = dependencies.attachEdits;
    final selection = _$selection = AttachSelection(
      policy: attachPolicy,
      limits: replacing?.limits ?? limits,
    );
    if (item != null) selection.toggle(item);
    _$replacing = replacing;
    var caption = replacing?.caption ?? composer.richText;
    if (!edits.isAvailable) {
      return _AttachOpen(
        selection: selection,
        caption: caption,
        replacing: replacing,
      );
    }
    final draft = replacing == null ? await _draftOf(edits) : null;
    // One text: the caption starts as the chat's text, which stays in the
    // chat's field (nothing clears or blinks); see [_finish]. A kept draft's
    // own caption is the later of the two.
    var lostEdits = 0;
    if (await draft?.read(
          lost: _lost,
          remake: dependencies.outbox.sentEdits?.makeOf,
          onEditsLost: (_) => lostEdits++,
        )
        case final kept?) {
      selection.restoreDraft(kept);
      if (!kept.caption.isEmpty) caption = kept.caption;
    }
    final editor = await _editorOver(
      selection,
      skin: skin,
      drafted: draft?.named,
      lostEdits: lostEdits,
    );
    draft?.follow(selection);
    return _AttachOpen(
      selection: selection,
      caption: caption,
      editor: editor,
      draft: draft,
      replacing: replacing,
    );
  }

  Future<AttachEditor> _editorOver(
    AttachSelection selection, {
    required EditSkin skin,
    Future<Set<EditFile>> Function()? drafted,
    int lostEdits = 0,
  }) async {
    final intake = await _$intake;
    final content = EditorContent(dependencies: dependencies, intake: intake);
    final panel = EditorTextEmoji(dependencies);
    final device = dependencies.deviceLibrary;
    final edits = dependencies.attachEdits;
    return AttachEditor(
      selection: selection,
      files: edits.files,
      encoder: encoder,
      drafted: drafted,
      lostEdits: lostEdits,
      library: device.library,
      capturedFile: _capturedFile,
      video: device.canEditVideos
          ? AttachVideoEditing(
              players: () => device.editorPlayers!,
              probe: transcoder.probe,
              files: device.pickedVideos,
              excerpts: await _excerpts(),
              allowsCover: allowsCover,
            )
          : null,
      skin: skin,
      slots: EditSlots(
        pickEntity: content.pick,
        paste: content.paste,
        textPanel: panel,
        confirmDiscard: DemoEditorSkin.confirmDiscard,
      ),
      entityPicture: content.picture,
      memory: edits.memory,
      onDisposed: () {
        panel.dispose();
        content.dispose();
      },
    );
  }

  // Shows a chosen quality; null where the platform encodes no video.
  Future<VideoExcerpts?> _excerpts() async => switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.macOS when !kIsWeb => switch (await excerptDirectory()) {
      final directory? => CaptureVideoExcerpts(
        transcoder: transcoder,
        outputDirectory: directory,
      ),
      null => null,
    },
    _ => null,
  };

  /// Whether a sent message's own picture can be edited here: edits need a
  /// folder that lasts.
  bool get canEditSent => dependencies.attachEdits.isAvailable;

  /// Edits [item], the picture or video of a sent message, in the editor over
  /// [context], with [skin]'s ways to finish. [onDone] gets the item with its
  /// edits (without any when nothing was changed) once they are files, and
  /// answers when what it made of it is journaled: the edit's files are kept
  /// until then. Not called when the edit failed, which the user is told.
  ///
  /// The keyboard goes as the editor opens, and nothing brings it back.
  Future<void> editSent(
    BuildContext context, {
    required AttachItem item,
    required AttachLimits limits,
    required EditSkin skin,
    required Future<void> Function(AttachItem result) onDone,
  }) async {
    final selection = AttachSelection(policy: attachPolicy, limits: limits)
      ..toggle(item);
    final editor = await _editorOver(selection, skin: skin)
      ..onMotionLost = (loss) =>
          interaction(AttachInteraction.motionLost(loss));
    final hold = holdChatPlayback?.call();
    try {
      if (!context.mounted) return;
      composer.focusNode.unfocus();
      ownKeyboard?.call(true);
      final bool isThere;
      try {
        isThere = await editor.open(context, item);
      } finally {
        ownKeyboard?.call(false);
      }
      if (!isThere) return interaction(const AttachInteraction.editNotOpened());
      if (!await editor.settled) return;
      await onDone(selection.items.firstOrNull ?? item);
    } finally {
      hold?.call();
      selection.dispose();
      await editor.dispose();
    }
  }

  /// What [item] is prepared from in its publish job, or null when it goes as
  /// it is.
  Future<PublishSource?> sourceOf(
    AttachItem item, [
    SendOptions options = const SendOptions(),
  ]) async {
    final preparation = _preparation(
      await _$work,
      dependencies.deviceLibrary.library,
    );
    return switch (preparation?.inputOf(item)) {
      final input? => PublishSource.prepare(
        input,
        AttachPreparation.intentOf(item, options),
      ),
      null => null,
    };
  }

  /// Sends [item] with [caption] as a new message of the chat; false when the
  /// plan refuses it, which the user is told. Completes once it is journaled.
  Future<bool> sendNew(AttachItem item, RichText caption) async {
    final plan = planSend(
      SendRequest(
        items: [item],
        caption: caption,
        options: const SendOptions(),
      ),
      attachPolicy,
      limits.copyWith(captionLength: _captionLimit),
    );
    switch (plan) {
      case SendPlan$Rejected(:final rejection):
        bulletins.show(
          ChatBulletins.notSent(rejection, ChatBulletinStrings.demo),
        );
        return false;
      case SendPlan$Ready():
        final source = await sourceOf(item);
        await sendPlanned?.call(
          plan.sends,
          bodies: ChatAttachMessages.of(plan),
          prepared: const {},
          sources: {item.id: ?source},
          // From the editor, which has no place in the chat to fly from.
          origins: [
            for (final send in plan.sends)
              send is PlannedSend$Text ? const [] : const [null],
          ],
        );
        return true;
    }
  }

  int get _captionLimit =>
      capabilities?.capabilities.value.limits.captionLength ??
      limits.captionLength;

  Future<AttachDraftSession?> _draftOf(AttachEdits edits) async {
    final key = chatKey?.call();
    if (key == null) return null;
    try {
      return await edits.openDraft(key);
    } on Object {
      // The store cannot be written: the picks are not kept, no more.
      return null;
    }
  }

  // The kept items whose source is gone.
  Future<Set<AttachItemId>> _lost(List<AttachItem> items) async {
    final assets = {
      for (final item in items)
        if (item.source case AttachSource$Library(:final assetId))
          item.id: LibraryAssetId(assetId),
    };
    final library = dependencies.deviceLibrary.library;
    final missing = switch (library) {
      _ when assets.isEmpty => const <LibraryAssetId>{},
      final library? => await library.missing(assets.values),
      null => assets.values.toSet(),
    };
    Future<bool> isThere(AttachItem item) async => switch (item.source) {
      AttachSource$Library(:final assetId) => !missing.contains(
        LibraryAssetId(assetId),
      ),
      AttachSource$Captured(:final localKey) => switch (MediaKey.tryParse(
        localKey,
      )) {
        final MediaKey$Local key => await _hasCapture(key),
        _ => false,
      },
      AttachSource$File(:final path) => await $isLocalFile(path),
      AttachSource$Blob() || AttachSource$Pasted() => false,
    };
    return {
      for (final item in items)
        if (!await isThere(item)) item.id,
    };
  }

  Future<bool> _hasCapture(MediaKey$Local key) async {
    final file = await _capturedFile(key);
    await file?.release();
    return file != null;
  }

  Future<CapturedFile?> _capturedFile(MediaKey$Local key) async {
    final lease = await dependencies.captureCache.store.leaseFile(
      CaptureCache.cacheKeyOf(key),
    );
    return switch (lease) {
      final lease? => (path: lease.path, release: () async => lease.release()),
      null => null,
    };
  }

  // Lets the open's edits go once [sending] journaled what was sent: until
  // then nothing else may name a file of theirs.
  void _end(_AttachOpen? open, {Future<void>? sending, bool isSent = false}) {
    if (open == null) return;
    final ending = _$ending = _letGo(open, sending, isSent: isSent);
    unawaited(
      ending.whenComplete(() {
        if (identical(_$ending, ending)) _$ending = null;
      }),
    );
  }

  // Never fails: the next open waits for it.
  static Future<void> _letGo(
    _AttachOpen open,
    Future<void>? sending, {
    required bool isSent,
  }) async {
    try {
      await sending;
    } on Object catch (error, stackTrace) {
      // Not everything went: the draft stays.
      Zone.current.handleUncaughtError(error, stackTrace);
      await open.editor?.dispose();
      return;
    }
    await (isSent ? open.draft?.handOver() : open.draft?.discard());
    await open.editor?.dispose();
  }

  late final Future<FileIntake> _$intake = PlatformIntake.fileIntake();
  late final Future<String> _$work = workDirectory();
  // The app's one: the pipeline draws the box's pictures from it.
  IntakeItems get _$items => dependencies.deviceLibrary.picked;
  ConfirmBoxController? _$box;
  List<IntakeFile>? _$joining;
  bool _keyboardWasUp = false;
  BuildContext? _$context;

  /// Whether a confirm box is up (one at a time: later routes add to it).
  final ValueNotifier<bool> boxOpen = ValueNotifier(false);

  /// The platform's drop source, on a family that picks through the box.
  late final DropSource? dropSource = policy.confirmBox == null
      ? null
      : _drops();

  // The open box's own: a drag is told to the region over the others.
  late final DropSource? _$boxDrops = _drops();

  /// The attach work folder, where prepared items and camera shots are
  /// written, made when it is not there; empty where there are no files
  /// (the web).
  ///
  /// Made here because the platform encoders write into it and make no
  /// folder: on a fresh install every library photo failed its
  /// preparation as unreadable on iOS, where nothing else had made it.
  static Future<String> workDirectory() async =>
      await $madeCacheDirectory('attach') ?? '';

  /// Where the editor's excerpts of a video in a chosen quality are while they
  /// are shown; null where there are no files. Whatever writes there makes it.
  static Future<String?> excerptDirectory() => $appCacheDirectory('excerpts');

  SendOptionStore get _store =>
      SendOptionStore(dependencies.keyValueStore, policy: attachPolicy);

  /// The attach button. A press while the sheet (or the file picker) is
  /// opening or open does nothing: the sheet is modal, and the time before
  /// it shows must not open a second.
  ///
  /// With [replacing] what is picked goes into a sent message instead.
  Future<void> open(
    BuildContext context, {
    AttachReplacement? replacing,
  }) async {
    if (_$opening) return;
    _$opening = true;
    try {
      _$context = context;
      if (picker case final pick?) {
        final skin = DemoEditorSkin.of(context);
        final outcome = await pick(context);
        return await _finish(
          outcome,
          library: dependencies.deviceLibrary.library,
          open: replacing == null
              ? null
              : await _begin(skin, replacing: replacing),
        );
      }
      if (policy.confirmBox != null) {
        final files = await (await _$intake).pickFiles();
        if (files.isEmpty || !context.mounted) return;
        return await openBox(context, files, replacing: replacing);
      }
      await _openSheet(context, replacing: replacing);
    } finally {
      _$opening = false;
    }
  }

  // Whether an open (the sheet, or the picker before the box) runs.
  var _$opening = false;

  Future<void> _openSheet(
    BuildContext context, {
    AttachReplacement? replacing,
  }) async {
    final (intake, directory, open) = await (
      _$intake,
      _$work,
      _begin(DemoEditorSkin.of(context), replacing: replacing),
    ).wait;
    if (!context.mounted) {
      // Nobody saw the draft: it stays.
      unawaited(open.editor?.dispose());
      return;
    }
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
        selection: open.selection,
        editor: open.editor,
        host: this,
        capabilities: replacing?.capabilities ?? capabilities,
        opening: AttachSheetOpening(
          keyboardWasUp: keyboardUp?.call() ?? composer.hasFocus,
        ),
        initialCaption: open.caption,
        optionStore: replacing == null ? _store : null,
        pages: AttachPageRegistry([
          if (library != null && (replacing?.offersMedia ?? true))
            GalleryPage.create(
              library: library,
              label: 'Галерея',
              icon: const Icon(Icons.photo_library_outlined),
              players: dependencies.deviceLibrary.players,
              viewerTitle: chatTitle,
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
          if (library == null || (replacing?.offersFiles ?? true))
            FilesPage.create(
              intake: intake,
              library: library,
              items: _$items,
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
    await _finish(outcome, library: library, open: open);
  }

  /// Opens the confirm box with [files], or adds them to the open one. With
  /// [replacing] the box brings a sent message the first of them, or [item],
  /// which keeps its edits.
  Future<void> openBox(
    BuildContext context,
    List<IntakeFile> files, {
    bool? asFiles,
    AttachReplacement? replacing,
    AttachItem? item,
  }) async {
    _$context = context;
    if (_$box case final box? when box.isOpen) {
      box.addFiles(files);
      return;
    }
    // Files dropped while the box is opening join it.
    if (_$joining case final joining?) {
      joining.addAll(files);
      return;
    }
    final joining = _$joining = [...files];
    final FileIntake intake;
    final String directory;
    final _AttachOpen open;
    try {
      (intake, directory, open) = await (
        _$intake,
        _$work,
        _begin(DemoEditorSkin.of(context), replacing: replacing, item: item),
      ).wait;
    } finally {
      _$joining = null;
    }
    if (!context.mounted) {
      unawaited(open.editor?.dispose());
      return;
    }
    final box = _$box = ConfirmBoxController(
      policy: policy,
      selection: open.selection,
      editor: open.editor,
      capabilities: replacing?.capabilities ?? capabilities,
      intake: intake,
      host: this,
      initialCaption: open.caption,
      store: replacing == null ? _store : null,
      asFiles: (replacing?.asFile ?? false) || (asFiles ?? false)
          ? true
          : asFiles,
      items: _$items,
      isReplacing: replacing != null,
      saveDenial: switch (replacing?.denial) {
        final denial? => (item, {required asFile}) => switch (denial(
          item,
          asFile: asFile,
        )) {
          final words? => (_) => words,
          null => null,
        },
        null => null,
      },
      preparation: _preparation(directory, null),
      readFacts: AttachFactsReader(probe: transcoder.probe).read,
      dropSource: _$boxDrops,
      onDropRefused: (reason, _) => bulletins.show(
        ChatDropBulletins.refused(reason, ChatDropStrings.demo, isBox: true),
      ),
      hintStore: dependencies.keyValueStore,
    )..addFiles(joining);
    if (replacing?.spoiler ?? false) {
      for (final item in box.selection.items) {
        box.selection.update(item.id, (item) => item.copyWith(spoiler: true));
      }
    }
    boxOpen.value = true;
    final outcome = await ConfirmBox.show(
      context,
      controller: box,
      slots: ChatBoxAlbum.slotsOf(context, media, family: policy),
      onGone: box.dispose,
    );
    boxOpen.value = false;
    _$box = null;
    await _finish(outcome, open: open);
  }

  AttachPreparation? _preparation(String directory, MediaLibrary? library) =>
      preparationIn(
        directory,
        library: library,
        items: _$items,
        captures: dependencies.captureCache,
        edits: dependencies.attachEdits.files.directory,
      );

  /// The app's media preparation, writing into [directory] (the attach
  /// work folder, [workDirectory]): the platform's preparer, two items at
  /// a time, library assets read from [library], picked files' blobs from
  /// [items], camera shots from their files in [captures] and edited photos
  /// from theirs in [edits], a missing one made by [remakeEdited]. Null without a folder (the web), where nothing
  /// is prepared.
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
    EditFiles? edits,
    RemakeEditedFile? remakeEdited,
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
      edits: edits,
      remakeEdited: remakeEdited,
      concurrency: 2,
      thumbnailFile: thumbnailFile,
    );
  }

  Future<void> _finish(
    AttachOutcome outcome, {
    MediaLibrary? library,
    _AttachOpen? open,
  }) async {
    switch (outcome) {
      case AttachOutcome$Cancelled(:final caption):
        if (open?.replacing case final replacing?) {
          replacing.onCancelled?.call(caption);
          return _end(open);
        }
        // The caption edited is the chat's text now; unchanged, the field
        // is left as it is.
        if (caption != composer.richText) composer.restore(caption);
        _end(open);
      case AttachOutcome$Send(:final request, :final prepared):
        final replacing = open?.replacing;
        // The text went with the media: the chat's field empties. An edit's
        // ends with the edit.
        if (replacing == null && !request.caption.isEmpty) composer.clear();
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
          replacing?.onCancelled?.call(request.caption);
          // Not sent: the draft stays, and the next open brings it back.
          unawaited(open?.editor?.dispose());
          return;
        }
        var outputs = prepared;
        var sources = const <AttachItemId, PublishSource>{};
        // The box prepares all but the edited videos, whose jobs do.
        final waiting = [
          for (final item in request.items)
            if (outputs.isEmpty ||
                (!outputs.containsKey(item.id) &&
                    AttachEditResults.isPreparedWithEdits(item)))
              item,
        ];
        if (waiting.isNotEmpty) {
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
                for (final item in waiting)
                  if (preparation.inputOf(item) case final input?)
                    item.id: PublishSource.prepare(
                      input,
                      AttachPreparation.intentOf(item, request.options),
                    ),
              };
            } else {
              outputs = {
                ...outputs,
                ...await preparation.prepareAll(
                  SendRequest(
                    items: waiting,
                    caption: request.caption,
                    options: request.options,
                  ),
                ),
              };
            }
          }
        }
        final ready = plan as SendPlan$Ready;
        if (replacing != null) {
          if (ready.sends case [final PlannedSend$Single only]) {
            replacing.commit(
              only,
              prepared: outputs[only.item.id],
              source: sources[only.item.id],
            );
          }
          return _end(open, isSent: true);
        }
        final bodies = ChatAttachMessages.of(
          ready,
          prepared: outputs,
          documents: dependencies.sentDocuments,
        );
        if (sendPlanned case final sendPlan?) {
          final sending = sendPlan(
            ready.sends,
            bodies: bodies,
            prepared: outputs,
            sources: sources,
            origins: [
              for (final planned in ready.sends) outcome.originsOf(planned),
            ],
          );
          _end(open, sending: sending, isSent: true);
          return;
        }
        for (final text in bodies) {
          await send(text);
        }
        _end(open, isSent: true);
      case AttachOutcome$Custom():
        _end(open);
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
    final isReplacing = _$replacing != null;
    _keyboardWasUp = opening.keyboardWasUp && !isReplacing;
    _chatHold?.call();
    _chatHold = holdChatPlayback?.call();
    _panelForKeyboard = !isReplacing && (yieldKeyboard?.call() ?? false);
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
  RichClipboard get captionClipboard => dependencies.clipboard;

  @override
  Future<List<IntakeFile>> filesOfPasted(List<PastedMedia> media) async {
    final files = await PastedFiles.ofAll(media);
    if (files.length < media.length) {
      bulletins.show(
        ChatDropBulletins.refused(DropRefusal.unreadable, ChatDropStrings.demo),
      );
    }
    return files;
  }

  @override
  AttachCaptionPopup? createCaptionPopup(ComposerController caption) =>
      switch (_$context) {
        final context? when context.mounted => BoxEmojiPopup(
          dependencies: dependencies,
          caption: caption,
          view: View.of(context),
        ),
        _ => null,
      };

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
      AttachInteraction$VideoRefused(reason: AttachVideoRefusal.notAllowed) =>
        demoChromeStrings.attach.captureVideoNotAllowed,
      AttachInteraction$VideoRefused(reason: AttachVideoRefusal.microphone) =>
        demoChromeStrings.attach.captureMicrophoneDenied,
      AttachInteraction$OneSendRefused() =>
        'В медленном режиме можно отправить один альбом',
      AttachInteraction$EditNotOpened() => 'Не удалось открыть файл',
      AttachInteraction$EditNotFinished() => 'Изменения не сохранены',
      AttachInteraction$EditsLost(items: 1) => 'Правки фото не сохранились',
      AttachInteraction$EditsLost() => 'Правки некоторых фото не сохранились',
      AttachInteraction$MotionLost(:final loss) => DemoEditorSkin.motionLost(
        loss,
      ),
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

/// One open of the picker: what it picks into, and what keeps and edits it.
/// Without a lasting folder for the edits there is no [editor] and no
/// [draft].
final class _AttachOpen {
  const _AttachOpen({
    required this.selection,
    required this.caption,
    this.editor,
    this.draft,
    this.replacing,
  });

  final AttachSelection selection;

  /// What the caption starts as.
  final RichText caption;
  final AttachEditor? editor;
  final AttachDraftSession? draft;
  final AttachReplacement? replacing;
}
