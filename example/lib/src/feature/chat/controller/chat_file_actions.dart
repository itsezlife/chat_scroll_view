import 'dart:async';

import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show ContentFileLease, MediaKey;
import 'package:mpx_library/mpx_library.dart';
import 'package:share_plus/share_plus.dart';

/// The example's diagnostics ops for the file actions (category `media`):
/// opening a file with the system, sharing it, showing it in its folder.
///
/// The opener's own events are mpx's (`FileOpenOp`, category `open`),
/// bridged into the journal with the rest of the media side.
enum ChatFileOp implements DiagnosticOp {
  /// A tap opened a file (info): `mime` (its top type), with the item as
  /// `mediaItemId` and its key as `mediaKey`.
  openStarted,

  /// The file is not on the device: the open started its download instead
  /// (info). The row's status control shows it; a tap once it is whole
  /// opens it.
  openDownloading,

  /// An open ended (debug; warning unless `opened`): `result`, and the `ms`
  /// since the tap.
  openEnded,

  /// A tap was dropped by the input guard (debug): `action` and the `ms`
  /// since the tap that started it.
  actionDropped,

  /// A share of a file ended (info; warning when it failed): `outcome`
  /// (`shared`, `notLocal`, `failed`), with the failure's `errorType`.
  shared,

  /// Show in Folder ended (info; warning unless `opened`): `result`.
  revealed,
}

/// What the file actions say, in the demo's language or in English.
@immutable
final class ChatFileStrings {
  /// A set of every text.
  const ChatFileStrings({
    required String Function(String mimeType) noHandler,
    required this.missing,
    required this.openFailed,
    required this.shareFailed,
  }) : _noHandler = noHandler;

  /// The English texts.
  static const ChatFileStrings english = ChatFileStrings(
    noHandler: _englishNoHandler,
    missing: 'The file is no longer on this device.',
    openFailed: "Couldn't open the file.",
    shareFailed: "Couldn't share the file.",
  );

  /// The demo's Russian.
  static const ChatFileStrings russian = ChatFileStrings(
    noHandler: _russianNoHandler,
    missing: 'Файла больше нет на этом устройстве.',
    openFailed: 'Не удалось открыть файл.',
    shareFailed: 'Не удалось поделиться файлом.',
  );

  /// The set the demo shows.
  static const ChatFileStrings demo = russian;

  final String Function(String mimeType) _noHandler;

  /// The file is gone from the device.
  final String missing;

  /// An open failed for any other reason.
  final String openFailed;

  /// A share failed.
  final String shareFailed;

  /// No app on the device opens files of [mimeType].
  String noHandler(String mimeType) => _noHandler(mimeType);

  static String _englishNoHandler(String mimeType) =>
      "No app on this device opens files of type '$mimeType'. "
      'Install one to open it.';

  static String _russianNoHandler(String mimeType) =>
      'На устройстве нет приложения для файлов типа «$mimeType». '
      'Установите его, чтобы открыть файл.';
}

/// Shares the file at [path] (a [mimeType] file the user knows as [name])
/// through the platform's share sheet; completes once the sheet closed.
typedef ChatFileShare =
    Future<void> Function(
      String path, {
      required String name,
      required String mimeType,
    });

/// The app's [ChatFileShare]s.
abstract final class ChatFileShares {
  /// The platform's share sheet, over the file in place under [name].
  static Future<void> shareSheet(
    String path, {
    required String name,
    required String mimeType,
  }) => SharePlus.instance.share(
    ShareParams(
      files: [XFile(path, mimeType: mimeType, name: name)],
      fileNameOverrides: [name],
    ),
  );
}

/// The file actions of a chat, headless: open a file with the system, share
/// it, show it in its folder.
///
/// - **Open** (a tap on a file row, not on a photo's or a video's): a file
///   on the device is handed to the system ([FileOpener]); one that is not
///   starts its download, which the row's status control shows, as a tap on
///   a file not downloaded does. The keyboard closes first: another app or
///   a preview takes the screen, and nothing gives the keyboard back.
/// - **Share**: the file through the platform's share sheet.
/// - **Show in Folder** (desktops): the file where a save of this run put
///   it ([follow]); offered only once there is one ([canReveal]).
/// - The file is read from where the device holds it ([lease]): the user's
///   own items from their local files, the rest from the transfer engine's
///   cache; the lease is given back once the system has it.
/// - A failure shows a bulletin on the topmost live surface (the menu or the
///   viewer it came from may be gone): no app for the type, the file gone,
///   anything else.
/// - A burst of taps on one action of one item runs it once: the same item
///   and action are dropped for [guardWindow] after they started.
///
/// One per chat screen, disposed with it.
final class ChatFileActions {
  /// The file actions of the chat [chatId].
  ChatFileActions({
    required this.chatId,
    required FileOpener opener,
    required Future<ContentFileLease?> Function(MediaKey key) lease,
    required BulletinSurfaces bulletins,
    ChatFileShare? share,
    void Function(MediaKey key)? download,
    VoidCallback? closeKeyboard,
    this.strings = ChatFileStrings.demo,
    DateTime Function()? now,
  }) : _opener = opener,
       _lease = lease,
       _bulletins = bulletins,
       _share = share,
       _download = download,
       _closeKeyboard = closeKeyboard,
       _now = now ?? DateTime.now;

  /// How long the same action on the same item ignores further taps.
  static const Duration guardWindow = Duration(milliseconds: 600);

  /// The chat the events name.
  final ChatId chatId;

  /// The words of the bulletins.
  final ChatFileStrings strings;

  final FileOpener _opener;
  final Future<ContentFileLease?> Function(MediaKey key) _lease;
  final BulletinSurfaces _bulletins;
  final ChatFileShare? _share;
  final void Function(MediaKey key)? _download;
  final VoidCallback? _closeKeyboard;
  final DateTime Function() _now;

  // The guarded actions by action and item: when each started, and the
  // timer that lifts its guard (a timer, so the window runs on fake time).
  final Map<String, (DateTime, Timer)> _$guards = {};
  // Where a save of this run put each content, for Show in Folder.
  final Map<MediaKey, String> _$saved = {};
  bool _$disposed = false;

  // --- Open ---

  /// Opens the file [item] of the message [messageId] with the system;
  /// answers how it ended, or null when the tap was dropped (the guard, after
  /// [dispose]), or when the file is not local and its download started.
  Future<FileOpenResult?> open(int messageId, MediaItem item) async {
    final correlation = _correlationOf(messageId, item);
    if (!_admit('open', item, correlation)) return null;
    final started = _now();
    final mimeType = _mimeOf(item);
    _emit(
      ChatEventLevel.info,
      ChatFileOp.openStarted,
      correlation,
      () => {'mime': _topType(mimeType)},
    );
    _closeKeyboard?.call();
    final lease = await _lease(item.descriptor.key.mediaKey);
    if (lease == null) {
      _download?.call(item.descriptor.key.mediaKey);
      _emit(
        ChatEventLevel.info,
        ChatFileOp.openDownloading,
        correlation,
        () => {},
      );
      return null;
    }
    final FileOpenResult result;
    try {
      result = await _opener.open(
        lease.path,
        name: _nameOf(item, mimeType),
        mimeType: mimeType,
      );
    } finally {
      // The opener has made its own copy, or the system holds the file.
      unawaited(lease.release());
    }
    _emit(
      result == FileOpenResult.opened
          ? ChatEventLevel.debug
          : ChatEventLevel.warning,
      ChatFileOp.openEnded,
      correlation,
      () => {
        'result': result.name,
        'ms': _now().difference(started).inMilliseconds,
      },
    );
    if (!_$disposed) {
      switch (result) {
        case FileOpenResult.opened:
          break;
        case FileOpenResult.noHandler:
          _bulletins.show(ChatBulletins.error(strings.noHandler(mimeType)));
        case FileOpenResult.missing:
          _bulletins.show(ChatBulletins.error(strings.missing));
        case FileOpenResult.unavailable:
          _bulletins.show(ChatBulletins.error(strings.openFailed));
      }
    }
    return result;
  }

  // --- Share ---

  /// Whether this host can share a file at all.
  bool get canShare => _share != null;

  /// Shares the file [item] of the message [messageId] through the share
  /// sheet; a file not on the device is not shared (its save fetches it).
  Future<void> share(int messageId, MediaItem item) async {
    final share = _share;
    final correlation = _correlationOf(messageId, item);
    if (share == null || !_admit('share', item, correlation)) return;
    final lease = await _lease(item.descriptor.key.mediaKey);
    if (lease == null) {
      _emit(
        ChatEventLevel.info,
        ChatFileOp.shared,
        correlation,
        () => {'outcome': 'notLocal'},
      );
      return;
    }
    final mimeType = _mimeOf(item);
    try {
      await share(
        lease.path,
        name: _nameOf(item, mimeType),
        mimeType: mimeType,
      );
      _emit(
        ChatEventLevel.info,
        ChatFileOp.shared,
        correlation,
        () => {'outcome': 'shared'},
      );
    } on Object catch (error, stackTrace) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.media,
        ChatFileOp.shared,
        correlation: correlation,
        stackTrace: stackTrace,
        // The type only: a platform error's message can hold the path.
        fields: () => {
          'outcome': 'failed',
          'errorType': ChatEvent.clip(error.runtimeType.toString()),
        },
      );
      if (!_$disposed) {
        _bulletins.show(ChatBulletins.error(strings.shareFailed));
      }
    } finally {
      unawaited(lease.release());
    }
  }

  // --- Show in Folder ---

  /// Whether Show in Folder can show [item]: the platform has a file
  /// manager to show it in, and a save of this run put the file somewhere.
  bool canReveal(MediaItem item) =>
      _opener.canReveal && _$saved.containsKey(item.descriptor.key.mediaKey);

  /// Shows where a save of this run put [item] of the message [messageId].
  Future<void> reveal(int messageId, MediaItem item) async {
    final correlation = _correlationOf(messageId, item);
    final path = _$saved[item.descriptor.key.mediaKey];
    if (path == null || !_admit('reveal', item, correlation)) return;
    final result = await _opener.reveal(path);
    _emit(
      result == FileOpenResult.opened
          ? ChatEventLevel.info
          : ChatEventLevel.warning,
      ChatFileOp.revealed,
      correlation,
      () => {'result': result.name},
    );
    if (result == FileOpenResult.missing) {
      // Moved or deleted since: Show in Folder goes with it.
      _$saved.remove(item.descriptor.key.mediaKey);
      if (!_$disposed) _bulletins.show(ChatBulletins.error(strings.missing));
    }
  }

  /// Follows [job], a save of [items] (in its order) to [destination], and
  /// keeps where each item saved as a file went: a desktop's saved item is
  /// its path. The gallery keeps no file the file manager shows.
  void follow(SaveJob job, List<MediaItem> items, SaveDestination destination) {
    if (!_opener.canReveal || destination is SaveDestination$Gallery) return;
    unawaited(
      job.results.then((results) {
        for (var i = 0; i < results.length && i < items.length; i++) {
          if (results[i] case SaveResult$Saved(platformRef: final path?)) {
            _$saved[items[i].descriptor.key.mediaKey] = path;
          }
        }
      }),
    );
  }

  // --- Shared ---

  // Whether [action] on [item] may run now: not after [dispose], nor within
  // the guard window of the same action on the same item.
  bool _admit(String action, MediaItem item, ChatCorrelation correlation) {
    if (_$disposed) return false;
    final guard = '$action|${item.descriptor.key.mediaKey.encoded}';
    if (_$guards[guard] case (final started, _)) {
      _emit(
        ChatEventLevel.debug,
        ChatFileOp.actionDropped,
        correlation,
        () => {
          'action': action,
          'ms': _now().difference(started).inMilliseconds,
        },
      );
      return false;
    }
    _$guards[guard] = (
      _now(),
      Timer(guardWindow, () => _$guards.remove(guard)),
    );
    return true;
  }

  ChatCorrelation _correlationOf(int messageId, MediaItem item) =>
      ChatCorrelation(
        chatId: chatId,
        scrollId: '$messageId',
        mediaItemId: item.id.toString(),
        mediaKey: item.descriptor.key.mediaKey.encoded,
      );

  void _emit(
    ChatEventLevel level,
    ChatFileOp op,
    ChatCorrelation correlation,
    Map<String, Object> Function() fields,
  ) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.media,
    op,
    correlation: correlation,
    fields: fields,
  );

  static String _mimeOf(MediaItem item) =>
      item.descriptor.mimeType ?? 'application/octet-stream';

  // The name the user knows; a file sent without one is called by its kind.
  static String _nameOf(MediaItem item, String mimeType) =>
      item.descriptor.fileName ?? 'file';

  static String _topType(String mimeType) =>
      switch (mimeType.split('/').first.trim().toLowerCase()) {
        final top && ('image' || 'video' || 'audio') => top,
        _ => 'other',
      };

  /// Stops the guards and the feedback. Idempotent; an open under way
  /// finishes, silently.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    for (final (_, timer) in _$guards.values) {
      timer.cancel();
    }
    _$guards.clear();
  }
}
