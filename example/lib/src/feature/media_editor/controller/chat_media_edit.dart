import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/pasted_files.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/attach_replacement.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/sent_media_finish.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/app_editor_skin.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia, TrackedTransfers;
import 'package:mpx_library/mpx_library.dart' show IntakeFile;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// What the bar of an edit offers beside the text now.
@immutable
final class ChatMediaEditOffer {
  /// An offer; the default is a text no media may join.
  const ChatMediaEditOffer({
    this.holds,
    this.replaces = false,
    this.edits = false,
    this.item,
    this.hides = false,
    this.timeLeft,
  });

  /// The kind of the media under the edit; null for a text.
  final MediaKind? holds;

  /// Whether a file may take its place, or join the text.
  final bool replaces;

  /// Whether the media opens in the editor.
  final bool edits;

  /// The media under the edit as it would be saved, its spoiler with it; null
  /// for a text.
  final MediaItem? item;

  /// Whether it may go behind a spoiler, or come from behind it.
  final bool hides;

  /// How long the edit can still be saved, where that is shown.
  final Duration? timeLeft;

  @override
  bool operator ==(Object other) =>
      other is ChatMediaEditOffer &&
      other.holds == holds &&
      other.replaces == replaces &&
      other.edits == edits &&
      other.item == item &&
      other.hides == hides &&
      other.timeLeft == timeLeft;

  @override
  int get hashCode =>
      Object.hash(holds, replaces, edits, item, hides, timeLeft);

  @override
  String toString() =>
      'ChatMediaEditOffer(holds: $holds, replaces: $replaces, edits: $edits, '
      'item: $item, hides: $hides, timeLeft: $timeLeft)';
}

/// The **media** half of an edit: which of a sent message's media may change
/// now, the ways to change it, and the change itself.
///
/// The text half is the input set's ([ComposerSession.beginEdit]); the two end
/// together, as one edit. Everything here asks the chat's [MessageEditPolicy]
/// twice: as an entry shows ([offer], [offersViewerEdit]) and at Done, since a
/// right, the window or the message may go while a picker or the editor is up.
/// What is denied is not offered; what the user tried all the same (a file
/// pasted or dropped, a Done too late) is told with its reason on the surface
/// they see.
///
/// One change at a time: while a picker or the editor is opening or up, every
/// other entry does nothing.
///
/// The message's file is held from the entry on: the outbox deletes no
/// replaced file while the editor is up, and a file a publish job still reads
/// is let go once that job has ended. A new message made of it gets a file of
/// its own, which goes with that message.
final class ChatMediaEdit {
  /// The media edits of one chat.
  ChatMediaEdit({
    required this.input,
    required this.attach,
    required this.rights,
    required this.policy,
    required this.outbox,
    required this.factsOf,
    required this.transfers,
    required this.bulletins,
    required this.l10n,
    this.now = DateTime.now,
  }) {
    input.editing.addListener(_refresh);
    rights.capabilities.addListener(_refresh);
  }

  /// The chat's input set, whose edit this belongs to.
  final ComposerSession input;

  /// The chat's attach host: the pickers and the editor.
  final ChatAttach attach;

  /// The chat's rights, and how a denial is told.
  final ChatCapabilitiesBinding rights;

  /// The platform's rules.
  final MessageEditPolicy policy;

  /// The chat's outbox, or null for a chat without one, which takes no media.
  final OutboxChat? outbox;

  /// What the policy needs to know of a message, for one of its items.
  final EditableMessage Function(ChatMessage$User message, MediaItem? item)
  factsOf;

  /// Where a content's file is on the device; null without an engine.
  final TrackedTransfers? transfers;

  /// The app's surfaces: what is told here shows on the topmost.
  final BulletinSurfaces bulletins;

  /// The app's texts, read for each: the language may change while the chat
  /// is open.
  final AppLocalizations Function() l10n;

  /// The words of an edit.
  ChatEditStrings get strings => ChatEditStrings.of(l10n());

  /// The clock of the window.
  final DateTime Function() now;

  final ValueNotifier<ChatMediaEditOffer?> _offer = ValueNotifier(null);
  final IntakeItems _items = IntakeItems();
  ChatDataSource? _messages;
  Timer? _timer;
  bool _isBusy = false;
  bool _isDisposed = false;
  // The spoiler of the media under the edit where it is not the message's.
  ({int message, MediaItemId item, bool spoiler})? _hiding;

  /// What the bar offers; null while no message is edited.
  ValueListenable<ChatMediaEditOffer?> get offer => _offer;

  /// Whether a picker or the editor of an edit is opening or up.
  bool get isBusy => _isBusy;

  /// Follows the messages of [source], which the edits are of.
  void bindMessages(ChatDataSource source) {
    if (_isDisposed || identical(source, _messages)) return;
    _messages?.removeMutationListener(_onMutation);
    _messages = source..addMutationListener(_onMutation);
    _refresh();
  }

  void _onMutation(Object _) => _refresh();

  // --- What may change ------------------------------------------------------

  ChatMessage$User? _messageOf(int id) => switch (_messages?.getMessage(id)) {
    final ChatMessage$User message => message,
    _ => null,
  };

  static MediaItem? _itemIn(ChatMessage$User message, MediaItemId? id) =>
      switch (id) {
        null => message.media.firstOrNull,
        final id => message.media.where((item) => item.id == id).firstOrNull,
      };

  // The message being edited and the item the edit is of.
  _Subject? get _subject {
    final target = input.editing.value;
    if (target == null) return null;
    final message = _messageOf(target.id);
    if (message == null) return null;
    final item = _itemIn(message, target.item) ?? message.media.firstOrNull;
    return _Subject(message, item);
  }

  bool get _takesMedia => outbox?.takesMedia ?? false;

  DenialReason? _replacementReason(
    _Subject subject,
    MediaKind kind, {
    EditMoment moment = EditMoment.open,
  }) {
    if (!_takesMedia) {
      return const DenialReason.notEditable(EditObstacle.contentFixed);
    }
    return policy
        .replacement(
          rights.value,
          factsOf(subject.message, subject.item),
          kind: kind,
          now: now(),
          moment: moment,
        )
        .reason;
  }

  Capability _mediaEdit(
    _Subject subject, {
    required bool isDownloaded,
    EditorEntry entry = EditorEntry.bar,
  }) => _takesMedia && attach.canEditSent && subject.item != null
      ? policy.mediaEdit(
          rights.value,
          factsOf(subject.message, subject.item),
          isDownloaded: isDownloaded,
          now: now(),
          entry: entry,
        )
      : const Capability.denied(
          DenialReason.notEditable(EditObstacle.contentFixed),
        );

  void _refresh() {
    if (_isDisposed) return;
    _timer?.cancel();
    _timer = null;
    final subject = _subject;
    if (_hiding?.message != subject?.message.id) _hiding = null;
    if (subject == null) {
      _offer.value = null;
      return;
    }
    final facts = factsOf(subject.message, subject.item);
    _offer.value = ChatMediaEditOffer(
      holds: subject.item == null ? null : facts.content.kind,
      replaces: MediaKind.values.any(
        (kind) => _replacementReason(subject, kind) == null,
      ),
      // One not on the device is offered; the press tells that it is not.
      edits: _mediaEdit(subject, isDownloaded: true).isAllowed,
      item: switch (subject.item) {
        final item? => MessageEditItem.hiding(
          item,
          spoiler: _isHidden(subject),
        ),
        null => null,
      },
      hides: _mayHide(subject),
      timeLeft: _timeLeft(facts),
    );
  }

  // --- The spoiler ----------------------------------------------------------

  bool _isHidden(_Subject subject) => switch ((subject.item, _hiding)) {
    (final item?, final hiding?) when hiding.item == item.id => hiding.spoiler,
    (final item, _) => item?.spoiler ?? false,
  };

  bool _mayHide(_Subject subject) =>
      _takesMedia &&
      const [
        MediaItemKind.photo,
        MediaItemKind.video,
        MediaItemKind.animation,
      ].contains(subject.item?.kind) &&
      policy
          .textEdit(rights.value, factsOf(subject.message, null), now: now())
          .isAllowed;

  /// Puts the media under the edit behind a spoiler, or takes it from behind
  /// it. Saved with the text.
  void toggleSpoiler() {
    final subject = _subject;
    if (_isBusy || !(_offer.value?.hides ?? false)) return;
    if (subject case _Subject(:final item?)) {
      final spoiler = !_isHidden(subject);
      _hiding = spoiler == item.spoiler
          ? null
          : (message: subject.message.id, item: item.id, spoiler: spoiler);
      _refresh();
    }
  }

  /// The spoilers the edit of the message [id] changes, by item; none leaves
  /// the text alone to save.
  Map<MediaItemId, bool> spoilersOf(int id) => switch (_hiding) {
    final hiding? when hiding.message == id => {hiding.item: hiding.spoiler},
    _ => const {},
  };

  // The time shown, and the next look at it.
  Duration? _timeLeft(EditableMessage facts) {
    final left = policy.timeToSave(rights.value, facts, now: now());
    if (left == null || left <= Duration.zero) return null;
    final shownFrom = policy.countdownFrom;
    final isShown = shownFrom != null && left <= shownFrom;
    // While it is not shown the offers still end with the window, the grace
    // before the end.
    final window = left - (policy.saveGrace ?? Duration.zero);
    final waits = [
      if (isShown) const Duration(seconds: 1),
      if (shownFrom != null && left > shownFrom) left - shownFrom,
      if (window > Duration.zero) window,
    ];
    if (waits.isNotEmpty) {
      final next = waits.reduce((a, b) => a < b ? a : b);
      _timer = Timer(next + const Duration(milliseconds: 1), _refresh);
    }
    return isShown ? left : null;
  }

  /// Whether the viewer offers to edit [item] of the message [id].
  bool offersViewerEdit(int id, MediaItem item) => switch (_messageOf(id)) {
    final message? => _mediaEdit(
      _Subject(message, item),
      isDownloaded: true,
      entry: EditorEntry.viewer,
    ).isAllowed,
    null => false,
  };

  /// Whether the text of the message [id] may be saved now; tells why not.
  bool maySaveText(int id) {
    final message = _messageOf(id);
    // The edit of a message that is gone ends with it.
    if (message == null) return true;
    final reason = policy
        .textEdit(
          rights.value,
          factsOf(message, null),
          now: now(),
          moment: EditMoment.save,
        )
        .reason;
    if (reason == null) return true;
    _deny(CapabilityAction.editText, reason, CapabilityConsumer.composer);
    return false;
  }

  // --- The ways to change it ------------------------------------------------

  /// Opens the platform's picker for what takes the place of the media under
  /// the edit, or joins its text.
  Future<void> replace(BuildContext context) => _once(() async {
    final subject = _subject;
    if (subject == null || !(_offer.value?.replaces ?? false)) return;
    await attach.open(context, replacing: _replacementOf(subject));
  });

  /// Takes a file pasted or dropped while a message is edited: true when one
  /// is, and the file was taken or its refusal told. It goes on as a pick
  /// does, in the confirm box, [asFile] as a file. Several [files] are refused
  /// whole: none of them is more the one meant than another.
  Future<bool> take(
    BuildContext context,
    List<IntakeFile> files, {
    bool? asFile,
  }) async {
    if (input.editing.value == null) return false;
    await _once(() async {
      final subject = _subject;
      if (subject == null || files.isEmpty) return;
      if (files.length > 1) return _tell(strings.onlyOneFile);
      final takesMedia = !(asFile ?? false) && _offersMedia(subject);
      final kind = _items
          .itemOf(files.first, asMedia: takesMedia)
          .effectiveKind
          .mediaKind;
      if (_replacementReason(subject, kind) case final reason?) {
        return _deny(
          _actionOf(reason, kind),
          reason,
          CapabilityConsumer.composer,
        );
      }
      await attach.openBox(
        context,
        [files.first],
        asFiles: asFile,
        replacing: _replacementOf(subject),
      );
    });
    return true;
  }

  /// [media] pasted while a message is edited; see [take].
  Future<bool> takePasted(BuildContext context, List<PastedMedia> media) async {
    if (input.editing.value == null || media.isEmpty) return false;
    if (media.length > 1) {
      _tell(strings.onlyOneFile);
      return true;
    }
    final file = await PastedFiles.of(media.first);
    if (file == null) {
      _tell(strings.notReplaced);
      return true;
    }
    if (!context.mounted) return true;
    return take(context, [file]);
  }

  /// Opens the media under the edit in the editor. Done puts the result in
  /// its place with the field's text, or in the box, where the policy has one
  /// for edits, whose Save does. Nothing changed makes no edit and leaves the
  /// bar as it is.
  Future<void> edit(BuildContext context) => _once(() async {
    final subject = _subject;
    if (subject == null || !(_offer.value?.edits ?? false)) return;
    final caption = input.composer.sendableText;
    final over = caption.plain.runes.length - rights.value.limits.captionLength;
    if (over > 0) return _tell(strings.captionTooLong(over));
    await _edit(
      context,
      subject,
      caption: caption,
      consumer: CapabilityConsumer.composer,
    );
  });

  /// Opens [item] of the message [id] in the editor over the viewer; [close]
  /// closes the viewer once the item is another one, or was sent as new.
  Future<void> editFromViewer(
    BuildContext context,
    int id,
    MediaItem item, {
    required Future<void> Function() close,
  }) => _once(() async {
    final message = _messageOf(id);
    if (message == null || !offersViewerEdit(id, item)) return;
    final isMade = await _edit(
      context,
      _Subject(message, item),
      consumer: CapabilityConsumer.viewer,
      entry: EditorEntry.viewer,
    );
    if (isMade) await close();
  });

  Future<void> _once(Future<void> Function() change) async {
    if (_isBusy || _isDisposed) return;
    _isBusy = true;
    try {
      await change();
    } finally {
      _isBusy = false;
    }
  }

  // --- The picker -----------------------------------------------------------

  // Whether the message's place in the chat takes photos and videos at all; a
  // kind the chat bans is still one it takes.
  bool _offersMedia(_Subject subject) => _hasPlaceFor(subject, const [
    MediaKind.photo,
    MediaKind.video,
    MediaKind.animation,
  ]);

  bool _hasPlaceFor(_Subject subject, List<MediaKind> kinds) => kinds.any(
    (kind) => _replacementReason(subject, kind) is! DenialReason$NotEditable,
  );

  // Whether a change of the media goes on in the box, which saves it.
  bool get _editsInBox => attach.policy.confirmBox?.edit != null;

  // Why [kind] cannot be saved in the subject's place now, told by the box.
  String? _saveDenial(_Subject subject, MediaKind kind) {
    final current = _again(subject);
    if (current == null) return strings.messageGone;
    return switch (_replacementReason(current, kind, moment: EditMoment.save)) {
      final reason? => _denyInPlace(
        _NewDenial(_actionOf(reason, kind), reason),
        CapabilityConsumer.picker,
      ),
      null => null,
    };
  }

  AttachReplacement _replacementOf(_Subject subject, {VoidCallback? onMade}) {
    final id = subject.message.id;
    ChatCapabilities narrowed(ChatCapabilities chat) {
      final current = _again(subject) ?? subject;
      final denials = <MediaKind, DenialReason>{
        for (final kind in MediaKind.values)
          kind: ?_replacementReason(current, kind),
      };
      return chat.copyWith(
        // An edit is no send: no slow mode, and the write access is the edit
        // policy's to ask.
        writeAccess: const WriteAccess.canWrite(),
        slowMode: SlowMode.none,
        sending: chat.sending.copyWith(
          media: SendableMedia(
            allowed: MediaKindSet.of([
              for (final kind in MediaKind.values)
                if (!denials.containsKey(kind)) kind,
            ]),
            denials: denials,
          ),
        ),
      );
    }

    return AttachReplacement(
      capabilities: AttachCapabilities(
        capabilities: rights.capabilities.select(narrowed),
        chatId: rights.chatId,
        feedback: rights.feedback,
      ),
      limits: AttachLimits(
        singleSelect: true,
        timerAllowed: false,
        scheduleAllowed: false,
        groupingAllowed: false,
        spoilerAllowed: _editsInBox,
        sendAsFileAllowed: _replacementReason(subject, MediaKind.file) == null,
      ),
      offersMedia: _offersMedia(subject),
      offersFiles: _hasPlaceFor(subject, const [
        MediaKind.file,
        MediaKind.audio,
      ]),
      caption: input.composer.richText,
      spoiler: _editsInBox && _isHidden(subject),
      denial: (item, {required asFile}) => _saveDenial(
        subject,
        asFile ? MediaKind.file : item.effectiveKind.mediaKind,
      ),
      onCancelled: (caption) => input.returnEditText(id, caption),
      commit: (send, {prepared, source}) {
        final caption = send.caption ?? RichText.empty;
        final isMade = _commit(
          subject,
          send.item,
          form: send.form,
          caption: caption,
          prepared: prepared,
          source: source,
          consumer: CapabilityConsumer.picker,
        );
        if (isMade) onMade?.call();
        if (!isMade) input.returnEditText(id, caption);
      },
    );
  }

  // --- The editor -----------------------------------------------------------

  // Whether the item was replaced or sent as new.
  Future<bool> _edit(
    BuildContext context,
    _Subject subject, {
    required CapabilityConsumer consumer,
    RichText? caption,
    EditorEntry entry = EditorEntry.bar,
  }) async {
    final media = subject.item!;
    final kind = factsOf(subject.message, media).content.kind!;
    final chat = outbox!;
    // Before the lease: an edit applied while it is asked for would take the
    // file.
    final letFilesGo = chat.holdFiles();
    _HeldFile? held;
    var isMade = false;
    // Only an edit's job reads the held file; a new message has its own.
    var isRead = false;
    try {
      final file = held = await _fileHeldOf(media);
      if (!context.mounted) return false;
      final allowed = _mediaEdit(
        subject,
        isDownloaded: file != null,
        entry: entry,
      );
      final reason =
          allowed.reason ??
          switch (file) {
            null => const DenialReason.notEditable(EditObstacle.notDownloaded),
            _ => null,
          };
      if (reason != null || file == null) {
        if (file == null) {
          transfers?.download(media.descriptor.key.mediaKey);
        }
        if (reason != null) _deny(_actionOf(reason, kind), reason, consumer);
        return false;
      }
      final item = await _attachItemOf(
        media,
        kind,
        file,
        spoiler: _isHidden(subject),
      );
      if (!context.mounted) return false;
      final finish = SentMediaFinish(
        offersNew: () => _newDenial(kind) is! _NeverNew,
        denyNew: () => switch (_newDenial(kind)) {
          null => null,
          final denial => _denyInPlace(denial, consumer),
        },
      );
      await attach.editSent(
        context,
        item: item,
        limits: AttachLimits(
          fileSizeLimit: rights.value.limits.fileSize,
          allowedKinds: {
            for (final result in AttachKind.values)
              // A photo with something moving comes back as an animation: where
              // that has no place, what moves stands still in the photo.
              if (kind != MediaKind.photo ||
                  result != AttachKind.animation ||
                  _replacementReason(subject, MediaKind.animation) == null)
                result,
          },
        ),
        skin: attach.surfaces.editor.sentSkin(
          AppEditorSkin.of(context),
          finish: finish,
          label: strings.sendAsNew,
        ),
        onDone: (result) async {
          if (finish.asNew) {
            isMade = await _sendNew(
              subject,
              result,
              file: file,
              caption: caption,
              consumer: consumer,
            );
          } else if (result.edits == null) {
            return;
          } else if (_editsInBox && entry == EditorEntry.bar) {
            if (!context.mounted) return;
            await attach.openBox(
              context,
              const [],
              item: result,
              replacing: _replacementOf(
                subject,
                onMade: () => isMade = isRead = true,
              ),
            );
          } else {
            isMade = _commit(
              subject,
              result,
              caption: caption,
              source: await attach.sourceOf(result),
              consumer: consumer,
            );
            isRead = isMade;
          }
        },
      );
      return isMade;
    } finally {
      letFilesGo();
      if (held?.release case final release?) {
        isRead
            ? chat.binding.whenSettled(release, edited: subject.message.id)
            : release();
      }
    }
  }

  Future<bool> _sendNew(
    _Subject subject,
    AttachItem item, {
    required _HeldFile file,
    required CapabilityConsumer consumer,
    RichText? caption,
  }) async {
    // Asked again: the button's answer is as old as the file took to write.
    if (_newDenial(item.effectiveKind.mediaKind) case final denial?) {
      rights.feedback.onDenied(
        denial.action,
        denial.reason,
        consumer: consumer,
        correlation: _correlation,
      );
      return false;
    }
    // The held file is another message's, or goes with this edit. The new
    // message reads its own for as long as it is there, a retry too; the
    // sweep of the attach folder takes it after that.
    final String? path;
    try {
      path = await _copied(file.path, item.facts.name ?? 'file');
    } on Object {
      _tell(strings.notSent);
      return false;
    }
    if (path == null) {
      _tell(strings.notSent);
      return false;
    }
    var isSent = false;
    try {
      isSent = await attach.sendNew(
        AttachItem(
          id: item.id,
          kind: item.kind,
          source: AttachSource.file(path),
          facts: item.facts,
          edits: item.edits,
          derived: item.derived,
        ),
        caption ?? ChatBodyMarkdown.decodeForEdit(subject.message.content),
      );
    } finally {
      if (!isSent) _delete(path);
    }
    if (isSent && caption != null) input.endEdit(subject.message.id);
    return isSent;
  }

  // Why a new message of [kind] may not be sent now: a send, so the rights to
  // send and slow mode are asked, not the edit policy.
  _NewDenial? _newDenial(MediaKind kind) {
    final chat = rights.value;
    if (!chat.writeAccess.canWrite) {
      return _NeverNew(
        CapabilityAction.sendNow,
        DenialReason.noWriteAccess(chat.writeAccess),
      );
    }
    if (chat.sending.media.reasonFor(kind) case final reason?) {
      return _NeverNew(CapabilityAction.forMediaKind(kind), reason);
    }
    return switch (chat.slowMode) {
      final SlowMode$Active slow when !slow.canSendAt(now()) => _NewDenial(
        CapabilityAction.sendNow,
        slow.remainingAt(now()) > Duration.zero
            ? DenialReason.restricted(until: slow.nextSendAt)
            : const DenialReason.sendPending(),
      ),
      _ => null,
    };
  }

  // Reported as every try is, and told by the surface that is up itself.
  String _denyInPlace(_NewDenial denial, CapabilityConsumer consumer) {
    rights.panelFeedback.onDenied(
      denial.action,
      denial.reason,
      consumer: consumer,
      correlation: _correlation,
    );
    return rights.strings().text(denial.action, denial.reason, now: now());
  }

  // --- Done -----------------------------------------------------------------

  // [subject] as it is now, or null when the message or its item is gone.
  _Subject? _again(_Subject subject) {
    final message = _messageOf(subject.message.id);
    if (message == null) return null;
    final item = subject.item;
    if (item == null) {
      return message.media.length > 1
          ? null
          : _Subject(message, message.media.firstOrNull);
    }
    return switch (_itemIn(message, item.id)) {
      final item? => _Subject(message, item),
      null => null,
    };
  }

  // Makes the edit: [item] in the subject's place with [caption] as the text
  // (null keeps the message's own). False when it was not made, and told why.
  bool _commit(
    _Subject subject,
    AttachItem item, {
    required CapabilityConsumer consumer,
    SendForm form = SendForm.media,
    RichText? caption,
    PreparedMedia? prepared,
    PublishSource? source,
  }) {
    if (_isDisposed) return false;
    final current = _again(subject);
    if (current == null) {
      _tell(strings.messageGone);
      return false;
    }
    final kind = switch (form) {
      SendForm.media => item.effectiveKind.mediaKind,
      SendForm.file => MediaKind.file,
      SendForm.audio => MediaKind.audio,
    };
    if (_replacementReason(current, kind, moment: EditMoment.save)
        case final reason?) {
      _deny(_actionOf(reason, kind), reason, consumer);
      return false;
    }
    final id = current.message.id;
    final outcome = outbox?.replaceMedia(
      id,
      item,
      replacing: current.item?.id,
      body: switch (caption) {
        final caption? => ChatBodyMarkdown.send(caption),
        null => null,
      },
      prepared: prepared,
      source: source,
      form: form,
    );
    if (outcome == null) {
      _tell(strings.notReplaced);
      return false;
    }
    if (caption != null) input.endEdit(id);
    return true;
  }

  // --- Files ----------------------------------------------------------------

  // The file of [media] on this device, held; null when it is not here.
  Future<_HeldFile?> _fileHeldOf(MediaItem media) async {
    final key = media.descriptor.key.mediaKey;
    final transfers = this.transfers;
    if (transfers == null) return null;
    if (await transfers.leaseFile(key) case final lease?) {
      return (path: lease.path, release: () => unawaited(lease.release()));
    }
    final bytes = await transfers.readBytes(key);
    if (bytes == null) return null;
    final path = await PastedFiles.write(bytes, _nameOf(media));
    return switch (path) {
      final path? => (path: path, release: () => _delete(path)),
      null => null,
    };
  }

  static void _delete(String path) => unawaited($deleteLocalFile(path));

  // The file at [from] once more, in the attach folder.
  static Future<String?> _copied(String from, String name) async {
    final path = await PastedFiles.newPath(name);
    if (path != null) await $copyLocalFile(from, path);
    return path;
  }

  static String _nameOf(MediaItem media) =>
      media.descriptor.fileName ??
      switch (media.kind) {
        MediaItemKind.photo => 'photo.jpg',
        MediaItemKind.video || MediaItemKind.animation => 'video.mp4',
        _ => 'file',
      };

  static Future<AttachItem> _attachItemOf(
    MediaItem media,
    MediaKind kind,
    _HeldFile file, {
    required bool spoiler,
  }) async {
    final descriptor = media.descriptor;
    return AttachItem(
      id: AttachItemId('sent:${media.id}'),
      kind: kind.attachKind!,
      source: AttachSource.file(file.path),
      spoiler: spoiler,
      facts: AttachFacts(
        name: _nameOf(media),
        mimeType: descriptor.mimeType,
        duration: descriptor.duration,
        dimensions: switch (descriptor.size) {
          final size? => AttachDimensions(
            size.width.round(),
            size.height.round(),
          ),
          null => null,
        },
      ),
    );
  }

  // --- Telling --------------------------------------------------------------

  ChatCorrelation get _correlation => ChatCorrelation(chatId: rights.chatId);

  // A right of the chat's is named by the kind it denies; the message's own
  // limits by the edit.
  static CapabilityAction _actionOf(DenialReason reason, MediaKind kind) =>
      switch (reason) {
        DenialReason$NotEditable() ||
        DenialReason$NoWriteAccess() => CapabilityAction.editMedia,
        _ => CapabilityAction.forMediaKind(kind),
      };

  void _deny(
    CapabilityAction action,
    DenialReason reason,
    CapabilityConsumer consumer,
  ) => rights.feedback.onDenied(
    action,
    reason,
    consumer: consumer,
    correlation: _correlation,
  );

  void _tell(String text) => bulletins.show(ChatBulletins.notice(text));

  /// Stops following; what is up ends without a change.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _timer?.cancel();
    input.editing.removeListener(_refresh);
    rights.capabilities.removeListener(_refresh);
    _messages?.removeMutationListener(_onMutation);
    _offer.dispose();
  }
}

typedef _HeldFile = ({String path, VoidCallback release});

// A message and the item of it an edit is of; none for a text.
final class _Subject {
  const _Subject(this.message, this.item);

  final ChatMessage$User message;
  final MediaItem? item;
}

base class _NewDenial {
  const _NewDenial(this.action, this.reason);

  final CapabilityAction action;
  final DenialReason reason;
}

// Not for now: the chat takes no such message from the user.
final class _NeverNew extends _NewDenial {
  const _NeverNew(super.action, super.reason);
}
