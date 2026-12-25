import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:content_assets/content_assets.dart' show MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show AssetBundle, MethodChannel, MissingPluginException, PlatformException;
import 'package:mpx_core/mpx_core.dart'
    show
        AssetTransfer,
        ContentFileLease,
        FetchedBytes,
        FetchedContent,
        FetchedFile,
        MediaKey,
        TrackedTransfers,
        TransferOrigin;
import 'package:mpx_library/mpx_library.dart';

/// The example's diagnostics ops for saving media (category `save`).
///
/// The menus, the viewer action and the feedback add theirs here; the
/// saver's own events are mpx's (`mpx_library`'s `SaveOp`), bridged into the
/// journal with the rest of the media side.
enum ChatSaveOp implements DiagnosticOp {
  /// The composition root made its saver (info; warning when the define
  /// could not be read): `transfers` whether `saveContent` can download
  /// through tracked transfers, `subfolder` whether the host names a
  /// sub-folder, `define` the Apple save define (`on`, `off`, `notNeeded`
  /// elsewhere, `unknown` when the read failed, with the failure's
  /// `errorType` and, for a platform error, its `errorCode`).
  saverWired,

  /// The maintainer saved the demo item from the save debug panel (info):
  /// `destination`, with the save job as `jobId`; at warning, with the
  /// error's `errorType` and no job, when the demo item could not be read.
  debugSave,

  /// The platform did not say where saves to Downloads land (warning, with
  /// the failure's `errorType` and, for a platform error, its `errorCode`):
  /// that folder is not offered as a place to pick files from.
  folderUnknown,

  /// A menu or the selection bar offers a save entry (debug): the items'
  /// `kind` (`mixed` for several kinds), the `platform`, the entry's
  /// `destination` and the `batch` (`single`, `album`, `selection`).
  entriesOffered,

  /// A save entry the items would have is not offered (info): `why`
  /// (`protection`, `linkPreviewPart`) and whether it went `live`, from an
  /// entry offered before (the selection bar).
  entriesHidden,

  /// A save entry started its job (info): the `source` (`menu`, `album`,
  /// `selection`, `viewer`, `tap`), the number of `items` and the `destination`,
  /// with the job as `jobId`; a single item also names its item and media
  /// key.
  saveStarted,

  /// A tap on a save entry was dropped by the input guard (debug): `ms`
  /// since the tap that started the job.
  saveDropped,

  /// A save that protection denies reached the host anyway (info): `path`
  /// (`staleMenu`, `viewer`); the chat's denial feedback reports
  /// `capabilities` / `denied` beside it.
  saveDenied,

  /// A save job's feedback showed (debug): the `form` (`progressDialog`,
  /// `savedBulletin`, `failedBulletin`) and the `ms` since the job started;
  /// a failure also names its `reason`, the failure the user was `told`
  /// (`ChatSaveFailure`) and the saver's `code`. The job is the `jobId`.
  feedbackShown,

  /// A save or an open of the user's own item asked for the file it was
  /// sent as (debug; the item's media key correlates): `from` is `sent`
  /// (that file is read), `gone` (it was deleted) or `noneSent` (its
  /// preparation ended with none), the last two reading the item's source;
  /// `waitedMs` when the read waited for the item's preparation. At
  /// warning with `from: notKept` and the `errorType` when the file could
  /// not be kept past this run.
  ownItemRead,

  /// The user cancelled a save job from its progress dialog (debug): `from`
  /// (`dialog`, `back`), the `ms` since the job started and the job's
  /// `percent` done. The job is the `jobId`.
  feedbackCancelled,
}

/// Makes the app's one [MediaSaver] over the composition's [transfers]
/// (null where no transfer engine is composed).
typedef MediaSaverStarter = MediaSaver Function({TrackedTransfers? transfers});

/// The example's choices around its [MediaSaver]: the platform saver, the
/// sub-folder its saves go into, and the report of what was wired.
abstract final class ChatSaveWiring {
  /// The sub-folder of Downloads (and, on Android, of the gallery's
  /// collections) the example's saves go into: the host's name, not the
  /// package's.
  static const String subfolder = 'Chat Scroll View';

  /// The example's Downloads destination, in its [subfolder].
  static const SaveDestination downloads = SaveDestination.downloads(
    subfolder: subfolder,
  );

  static const MethodChannel _paths = MethodChannel(
    'chat_scroll_view_example/paths',
  );

  /// Where the example's saves to Downloads land on Android, whether or not
  /// anything was saved yet; null elsewhere, and when the platform does not
  /// say, which is reported ([ChatSaveOp.folderUnknown]).
  static Future<String?> savesFolder() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return switch (await _paths.invokeMethod<String>('downloadsDir')) {
        final downloads? => '$downloads/$subfolder',
        null => null,
      };
    } on MissingPluginException catch (error, stackTrace) {
      _folderUnknown(error, stackTrace);
    } on PlatformException catch (error, stackTrace) {
      _folderUnknown(error, stackTrace);
    }
    return null;
  }

  static void _folderUnknown(Object error, StackTrace stackTrace) =>
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.save,
        ChatSaveOp.folderUnknown,
        stackTrace: stackTrace,
        fields: () => _failureFields(error),
      );

  // The error's type and code: a platform error's message is native text that
  // can hold a path.
  static Map<String, Object> _failureFields(Object error) => {
    'errorType': ChatEvent.clip(error.runtimeType.toString()),
    if (error case PlatformException(:final code))
      'errorCode': ChatEvent.clip(code),
  };

  /// The platform's saver, downloading what is not local through
  /// [transfers] first.
  static MediaSaver platform({TrackedTransfers? transfers}) =>
      PlatformMediaSaver(transfers: transfers);

  /// [engine] as the saver (and the file opener) reads it: each of
  /// [sources] answers for the content it holds on the device first, the
  /// engine for the rest.
  ///
  /// The engine lends only what it cached. The user's own outgoing items
  /// live in their local files, the sent documents where they were picked,
  /// the bundled content inside the app's package: asked to save one, the
  /// saver found no file to lease, downloaded (the engine ends at once, with
  /// nothing), tried once more and failed `noLease`. A source's file is lent
  /// as it is (its release gives the source's own lease back, never deletes
  /// it); its bytes answer `readBytes`, which the saver reads when no file
  /// is lent.
  static TrackedTransfers withLocal(
    TrackedTransfers engine, {
    required List<LocalContentSource> sources,
  }) => _LocalTransfers(engine, sources);

  /// The content the app bundles (its demo documents and photos), read
  /// through [bundle]: [pathOf] names a bundled key's asset, null for any
  /// other key. Bundled files are small, so they are read whole.
  static LocalContentSource bundled({
    required AssetBundle bundle,
    required String? Function(ContentKey key) pathOf,
  }) => _BundledContent(bundle, pathOf);

  /// Reports [ChatSaveOp.saverWired] for [saver]; [transfers] says whether
  /// the composition handed it tracked transfers.
  ///
  /// On Apple the save code compiles only under the host's `MPX_LIBRARY_SAVE`
  /// condition, which Dart cannot see: the gallery's access tells. It is
  /// read, never asked for, so the report shows no prompt. Elsewhere there
  /// is no define, and nothing is read.
  static Future<void> report(
    MediaSaver saver, {
    required bool transfers,
  }) async {
    final apple = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => !kIsWeb,
      _ => false,
    };
    var define = 'notNeeded';
    Object? failure;
    StackTrace? failureStack;
    if (apple) {
      try {
        final access = await saver.access(const SaveDestination.gallery());
        define = access == SaveAccess.unavailable ? 'off' : 'on';
      } on Object catch (error, stackTrace) {
        define = 'unknown';
        failure = error;
        failureStack = stackTrace;
      }
    }
    ChatDiagnostics.current.emit(
      failure == null ? ChatEventLevel.info : ChatEventLevel.warning,
      ChatEventCategory.save,
      ChatSaveOp.saverWired,
      stackTrace: failureStack,
      fields: () => {
        'transfers': transfers,
        'subfolder': subfolder.isNotEmpty,
        'define': define,
        if (failure case final failure?) ..._failureFields(failure),
      },
    );
  }
}

/// [ChatSaveWiring.withLocal]: the sources' content first, every other call
/// the engine's.
final class _LocalTransfers implements TrackedTransfers {
  _LocalTransfers(this._engine, this._sources);

  final TrackedTransfers _engine;
  final List<LocalContentSource> _sources;

  // The first source holding [key]'s content; the rest are not asked.
  Future<FetchedContent?> _localOf(MediaKey key) async {
    for (final source in _sources) {
      if (await source.localContentOf(key) case final content?) return content;
    }
    return null;
  }

  @override
  void download(MediaKey key, {TransferOrigin origin = TransferOrigin.user}) =>
      _engine.download(key, origin: origin);

  @override
  ValueListenable<AssetTransfer> watch(MediaKey key) => _engine.watch(key);

  @override
  void cancel(MediaKey key) => _engine.cancel(key);

  @override
  Future<ContentFileLease?> leaseFile(MediaKey key) async {
    switch (await _localOf(key)) {
      case final FetchedFile file:
        return ContentFileLease(
          path: file.path,
          onRelease: () async => file.release(),
        );
      // Held in memory (the bundle), or read as it plays: no file to lend;
      // `readBytes` answers what is whole.
      case final content?:
        content.release();
        return null;
      case null:
        return _engine.leaseFile(key);
    }
  }

  @override
  Future<Uint8List?> readBytes(MediaKey key) async {
    switch (await _localOf(key)) {
      case FetchedBytes(:final bytes):
        return bytes;
      case final content?:
        content.release();
        return null;
      case null:
        return _engine.readBytes(key);
    }
  }
}

/// [ChatSaveWiring.bundled]: a bundled key's asset, read whole.
final class _BundledContent implements LocalContentSource {
  _BundledContent(this._bundle, this._pathOf);

  final AssetBundle _bundle;
  final String? Function(ContentKey key) _pathOf;

  @override
  Future<FetchedContent?> localContentOf(MediaKey key) async {
    final path = switch (key.contentKey) {
      final contentKey? => _pathOf(contentKey),
      null => null,
    };
    if (path == null) return null;
    final data = await _bundle.load(path);
    return FetchedContent.bytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }
}
