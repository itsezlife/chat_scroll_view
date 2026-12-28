import 'package:chat_capabilities/src/capability/capability.dart';
import 'package:chat_capabilities/src/chat_capabilities.dart';
import 'package:chat_capabilities/src/editing/editable_message.dart';
import 'package:chat_capabilities/src/flags/media_kind.dart';
import 'package:chat_capabilities/src/flags/protection_flags.dart';
import 'package:meta/meta.dart';

/// When a [MessageEditPolicy] is asked.
enum EditMoment {
  /// An edit is about to open, or its entry to be shown.
  open,

  /// An edit that is open is about to be saved. Every right is asked again;
  /// only the window differs ([MessageEditPolicy.saveGrace]).
  save,
}

/// Where the user opens a message's own picture in the editor from.
enum EditorEntry {
  /// The bar over the input row while the message is edited, or the
  /// message's menu.
  bar,

  /// The full screen viewer.
  viewer,
}

/// Whether one sent message may be edited, and why not: the one place that
/// decides it, for every entry and again on save.
///
/// It answers from the chat's [ChatCapabilities], the message's facts and the
/// caller's clock, with a preset per platform:
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | [saveGrace] | 5 min | the server | the server | the server |
/// | [countdownFrom] | 5 min | none | 5 min | none |
/// | [editorKinds] | photo, video | photo, video, animation | photo | photo, video, animation |
/// | [viewerKinds] | photo | photo | none | photo, video, animation |
/// | [viewerOpensProtected] | no | no | no | yes |
/// | [needsDownload] | yes | yes | yes | no |
///
/// A browser takes [web] at every width and with every input.
///
/// An entry that is denied is not shown. The reason is for what the user did
/// try: a file picked, pasted or dropped, the editor opened without a file, a
/// save after a right went.
@immutable
final class MessageEditPolicy {
  /// A policy with these values; see the class table for the presets'.
  const MessageEditPolicy({
    required this.saveGrace,
    required this.countdownFrom,
    required this.editorKinds,
    required this.viewerKinds,
    required this.viewerOpensProtected,
    required this.needsDownload,
  });

  /// Android.
  static const android = MessageEditPolicy(
    saveGrace: Duration(minutes: 5),
    countdownFrom: Duration(minutes: 5),
    editorKinds: {MediaKind.photo, MediaKind.video},
    viewerKinds: {MediaKind.photo},
    viewerOpensProtected: false,
    needsDownload: true,
  );

  /// iOS.
  static const ios = MessageEditPolicy(
    saveGrace: null,
    countdownFrom: null,
    editorKinds: {MediaKind.photo, MediaKind.video, MediaKind.animation},
    viewerKinds: {MediaKind.photo},
    viewerOpensProtected: false,
    needsDownload: true,
  );

  /// A desktop window.
  static const desktop = MessageEditPolicy(
    saveGrace: null,
    countdownFrom: Duration(minutes: 5),
    editorKinds: {MediaKind.photo},
    viewerKinds: {},
    viewerOpensProtected: false,
    needsDownload: true,
  );

  /// A browser tab, at any width.
  static const web = MessageEditPolicy(
    saveGrace: null,
    countdownFrom: null,
    editorKinds: {MediaKind.photo, MediaKind.video, MediaKind.animation},
    viewerKinds: {MediaKind.photo, MediaKind.video, MediaKind.animation},
    viewerOpensProtected: true,
    needsDownload: false,
  );

  /// How long after the window an edit that is open may still be saved; null
  /// when a save is never refused for its time here and the server decides.
  final Duration? saveGrace;

  /// The [timeToSave] from which the time left is shown; null when it never
  /// is.
  final Duration? countdownFrom;

  /// The kinds the editor opens from [EditorEntry.bar].
  final Set<MediaKind> editorKinds;

  /// The kinds the editor opens from [EditorEntry.viewer].
  final Set<MediaKind> viewerKinds;

  /// Whether the viewer opens the editor on content that may not be saved.
  final bool viewerOpensProtected;

  /// Whether the editor needs the message's file on the device; false where
  /// the caller fetches it when asked.
  final bool needsDownload;

  /// Whether the text of [message], or its caption, may be edited.
  Capability textEdit(
    ChatCapabilities chat,
    EditableMessage message, {
    required DateTime now,
    EditMoment moment = EditMoment.open,
  }) => _outcome(
    _messageReason(chat, message, chat.editing.text, now: now, moment: moment),
  );

  /// Whether a file of [kind] may take the place of the media of [message],
  /// or be added to its text.
  ///
  /// [kind] is the kind the file is sent as: a video muted into an animation
  /// is an animation.
  Capability replacement(
    ChatCapabilities chat,
    EditableMessage message, {
    required MediaKind kind,
    required DateTime now,
    EditMoment moment = EditMoment.open,
  }) => _outcome(
    _mediaReason(chat, message, now: now, moment: moment) ??
        switch (kind) {
          MediaKind.voice ||
          MediaKind.roundVideo => _reasonOf(EditObstacle.contentFixed),
          _ when message.isInAlbum && !_albumTakes(message.content, kind) =>
            _reasonOf(EditObstacle.albumKind),
          _ => chat.sending.media.reasonFor(kind),
        },
  );

  /// The kinds [replacement] allows for [message]: what a picker offers while
  /// it is edited. Empty when its media cannot be changed.
  MediaKindSet replacements(
    ChatCapabilities chat,
    EditableMessage message, {
    required DateTime now,
    EditMoment moment = EditMoment.open,
  }) => MediaKindSet.of([
    for (final kind in MediaKind.values)
      if (replacement(
        chat,
        message,
        kind: kind,
        now: now,
        moment: moment,
      ).isAllowed)
        kind,
  ]);

  /// Whether the picture or video of [message] itself may be opened in the
  /// editor from [entry]. [isDownloaded] says whether its file is on the
  /// device.
  ///
  /// The result takes the message's place; before it is saved it is asked as
  /// a [replacement] of the kind it became.
  Capability mediaEdit(
    ChatCapabilities chat,
    EditableMessage message, {
    required bool isDownloaded,
    required DateTime now,
    EditorEntry entry = EditorEntry.bar,
  }) {
    final reason = _mediaReason(
      chat,
      message,
      now: now,
      moment: EditMoment.open,
    );
    if (reason != null) return Capability.denied(reason);
    final kind = message.content.kind;
    if (kind == null) return _outcome(_reasonOf(EditObstacle.contentFixed));
    final denied = chat.sending.media.reasonFor(kind);
    if (denied != null) return Capability.denied(denied);
    final kinds = switch (entry) {
      EditorEntry.bar => editorKinds,
      EditorEntry.viewer => viewerKinds,
    };
    if (!kinds.contains(kind)) {
      return _outcome(_reasonOf(EditObstacle.contentFixed));
    }
    if (entry == EditorEntry.viewer &&
        !viewerOpensProtected &&
        chat.protection
            .forMessage(messageProtected: message.isProtected)
            .contains(ProtectionFlags.save)) {
      return _outcome(_reasonOf(EditObstacle.protectedContent));
    }
    if (needsDownload && !isDownloaded) {
      return _outcome(_reasonOf(EditObstacle.notDownloaded));
    }
    return const Capability.allowed();
  }

  /// The time left to save an edit of [message], [saveGrace] included, down
  /// to zero; null when it has no limit.
  Duration? timeToSave(
    ChatCapabilities chat,
    EditableMessage message, {
    required DateTime now,
  }) {
    final window = chat.editing.window;
    if (window == null || message.isScheduled) return null;
    final left =
        window + (saveGrace ?? Duration.zero) - now.difference(message.sentAt);
    return left.isNegative ? Duration.zero : left;
  }

  // What every question asks first: the message, whose it is, the chat's
  // [right], the window.
  DenialReason? _messageReason(
    ChatCapabilities chat,
    EditableMessage message,
    Capability right, {
    required DateTime now,
    required EditMoment moment,
  }) {
    if (!message.isSent) return _reasonOf(EditObstacle.notSent);
    switch (message.content) {
      case EditableContent.roundVideo ||
          EditableContent.sticker ||
          EditableContent.other:
        return _reasonOf(EditObstacle.contentFixed);
      case EditableContent.text ||
          EditableContent.photo ||
          EditableContent.video ||
          EditableContent.animation ||
          EditableContent.file ||
          EditableContent.audio ||
          EditableContent.voice:
        break;
    }
    if (message.isForwarded) return _reasonOf(EditObstacle.forwarded);
    if (!chat.editing.everyMessage) {
      if (!message.isOwn) return _reasonOf(EditObstacle.notOwn);
      final access = chat.writeAccess;
      if (!access.canWrite) return DenialReason.noWriteAccess(access);
    }
    final denied = right.reason;
    if (denied != null) return denied;
    return _isTimeUp(chat, message, now: now, moment: moment)
        ? _reasonOf(EditObstacle.windowPassed)
        : null;
  }

  DenialReason? _mediaReason(
    ChatCapabilities chat,
    EditableMessage message, {
    required DateTime now,
    required EditMoment moment,
  }) =>
      _messageReason(
        chat,
        message,
        chat.editing.media,
        now: now,
        moment: moment,
      ) ??
      (message.selfDestructs || message.content == EditableContent.voice
          ? _reasonOf(EditObstacle.contentFixed)
          : null);

  bool _isTimeUp(
    ChatCapabilities chat,
    EditableMessage message, {
    required DateTime now,
    required EditMoment moment,
  }) {
    final window = chat.editing.window;
    if (window == null || message.isScheduled) return false;
    final age = now.difference(message.sentAt);
    return switch ((moment, saveGrace)) {
      (EditMoment.open, _) => age >= window,
      (EditMoment.save, final grace?) => age >= window + grace,
      (EditMoment.save, null) => false,
    };
  }

  // Photos and videos share an album, files another, audio a third; text is
  // in none.
  static bool _albumTakes(EditableContent content, MediaKind kind) =>
      switch (content) {
        EditableContent.photo ||
        EditableContent.video ||
        EditableContent.animation =>
          kind == MediaKind.photo || kind == MediaKind.video,
        EditableContent.file => kind == MediaKind.file,
        EditableContent.audio => kind == MediaKind.audio,
        _ => true,
      };

  static DenialReason _reasonOf(EditObstacle obstacle) =>
      DenialReason.notEditable(obstacle);

  static Capability _outcome(DenialReason? reason) => switch (reason) {
    null => const Capability.allowed(),
    final reason => Capability.denied(reason),
  };
}
