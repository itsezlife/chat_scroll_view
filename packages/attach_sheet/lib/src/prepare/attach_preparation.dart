import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_send_op.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:content_model/content_model.dart'
    show ChatCorrelation, ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart'
    show
        MediaKey,
        MediaKey$Local,
        PreparationFailed,
        PreparationInput,
        PreparationIntent,
        PreparedMedia;
import 'package:mpx_library/mpx_library.dart';

/// Prepares one source file for an intent; [AttachPreparation.withPreparer]
/// runs `mpx_capture`'s `MediaPreparer`.
typedef PrepareFile =
    Future<PreparedMedia> Function(
      PreparationInput input,
      PreparationIntent intent,
    );

/// A capture's file, leased from the capture cache: its [path] while the
/// lease holds, and [release] to let it go.
typedef CapturedFile = ({String path, Future<void> Function() release});

/// Leases the file of the capture under [key]; null when the cache holds
/// nothing there or keeps no files.
typedef CapturedFileOf = Future<CapturedFile?> Function(MediaKey$Local key);

/// **Media preparation** for a send: every item of a request prepared by
/// its kind and the send options (photo downscale and JPEG, video preset,
/// files as they are), a few at a time, before the host makes the
/// messages.
///
/// Library assets are read through their originals (a file lease released
/// after); files by their paths; captures through a lease of their file in
/// the capture cache ([capturedFile]); a browser blob through
/// [IntakeItems]. An item whose source cannot be read is left out of the
/// result (the host sends what was prepared and tells the user).
///
/// An item of kind file goes as its original, a library photo or video
/// picked that way too (`AttachItem.asFile`): nothing is scaled or encoded,
/// whatever the send options say, and reading it is all there is to do, so
/// the download of an original the cloud holds is its progress.
///
/// A leased file is given back once its item is prepared, and the lender
/// may delete it then (a library's copy of an original). An output that is
/// the input itself (a video sent as it is) is therefore copied into
/// [outputDirectory] before the lease goes: the upload reads it later, long
/// after the lease.
final class AttachPreparation {
  /// A preparation running [prepare].
  AttachPreparation({
    required this.prepare,
    this.library,
    this.items,
    this.capturedFile,
    this.outputDirectory,
    this.concurrency = 10,
  });

  /// A preparation over [preparer] under [policy]. With [thumbnailFile] a
  /// thumbnail the preparer makes is written beside the output too
  /// (`PreparedMedia.thumbnailPath`), for a journal that keeps the prepared
  /// item past a restart (a publish job's).
  factory AttachPreparation.withPreparer(
    MediaPreparer preparer,
    PreparationPolicy policy, {
    MediaLibrary? library,
    IntakeItems? items,
    CaptureCache? captures,
    int concurrency = 10,
    bool thumbnailFile = false,
  }) => AttachPreparation(
    prepare: (input, intent) => preparer
        .prepare(input, intent, policy, thumbnailFile: thumbnailFile)
        .result,
    library: library,
    items: items,
    capturedFile: switch (captures) {
      final cache? => (key) async {
        final lease = await cache.store.leaseFile(CaptureCache.cacheKeyOf(key));
        if (lease == null) return null;
        return (path: lease.path, release: () async => lease.release());
      },
      null => null,
    },
    outputDirectory: preparer.outputDirectory,
    concurrency: concurrency,
  );

  /// Prepares one file.
  final PrepareFile prepare;

  /// The device library, for library assets.
  final MediaLibrary? library;

  /// The intake files behind file and blob items.
  final IntakeItems? items;

  /// The files of captures, by their local key; null leaves captures out.
  final CapturedFileOf? capturedFile;

  /// Where an output that is a leased input is copied to outlive its
  /// lease: the preparer's output directory, whose files the host deletes
  /// once uploaded. Null where nothing is written (the web): the output is
  /// then the leased file itself.
  final String? outputDirectory;

  /// How many items are prepared at once.
  final int concurrency;

  int _kept = 0;

  /// The intent of [item] under [options].
  static PreparationIntent intentOf(AttachItem item, SendOptions options) {
    if (options.asFiles) return const PreparationIntent.file();
    return switch (item.kind) {
      AttachKind.photo => PreparationIntent.photo(
        highQuality: options.highQuality,
      ),
      AttachKind.video ||
      AttachKind.animation => const PreparationIntent.video(),
      AttachKind.audio || AttachKind.file => const PreparationIntent.file(),
    };
  }

  /// Prepares every item of [request], reporting the share done to
  /// [onProgress]; completes with the outputs by item.
  Future<Map<AttachItemId, PreparedMedia>> prepareAll(
    SendRequest request, {
    ValueChanged<double>? onProgress,
  }) async {
    final items = request.items;
    final done = <AttachItemId, PreparedMedia>{};
    final shares = List<double>.filled(items.length, 0);
    void report(int index, double share) {
      if (share <= shares[index]) return;
      shares[index] = share;
      onProgress?.call(shares.fold<double>(0, (a, b) => a + b) / items.length);
    }

    var next = 0;
    Future<void> worker() async {
      while (next < items.length) {
        final index = next++;
        final item = items[index];
        try {
          final prepared = await _prepareOne(
            item,
            request.options,
            (share) => report(index, share),
          );
          if (prepared != null) done[item.id] = prepared;
        } on Object catch (error, stack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'attach_sheet',
              context: ErrorDescription('preparing ${item.id} to send'),
            ),
          );
        }
        report(index, 1);
      }
    }

    await Future.wait([
      for (var i = 0; i < math.min(concurrency, items.length); i++) worker(),
    ]);
    return done;
  }

  Future<PreparedMedia?> _prepareOne(
    AttachItem item,
    SendOptions options,
    ValueChanged<double> onProgress,
  ) async => switch (inputOf(item)) {
    final input? => prepareInput(
      input,
      intentOf(item, options),
      onProgress: onProgress,
    ),
    null => null,
  };

  /// What [item] is prepared from, named without reading it: a library
  /// asset by its media key (`LibraryKeys`), a capture or a pasted item by
  /// its local key, a file by its path, a browser blob by its handle (null
  /// for a blob [items] does not hold). [prepareInput] reads it; a publish
  /// job keeps it in its journal and prepares it later, through
  /// [AttachMediaPreparation].
  PreparationInput? inputOf(AttachItem item) {
    final facts = item.facts;
    return switch (item.source) {
      AttachSource$Library(:final assetId) => PreparationInput(
        LibraryKeys.keyOf(LibraryAssetId(assetId)).encoded,
        mimeType: facts.mimeType,
        byteSize: facts.byteSize,
      ),
      AttachSource$Captured(:final localKey) => PreparationInput(
        localKey,
        mimeType: facts.mimeType,
        byteSize: facts.byteSize,
      ),
      AttachSource$Pasted(:final localKey) => PreparationInput(localKey),
      AttachSource$File(:final path) => PreparationInput(
        path,
        mimeType: facts.mimeType,
        byteSize: facts.byteSize,
      ),
      AttachSource$Blob() => switch (items?.fileOf(item.id)) {
        IntakeFile(
          source: IntakeSource$Blob(:final handle),
          :final mimeType,
          :final size,
        ) =>
          PreparationInput('$handle', mimeType: mimeType, byteSize: size),
        _ => null,
      },
    };
  }

  /// Prepares the item [input] names ([inputOf]) as [intent] says: a
  /// library asset through a lease of its original, a capture the cache
  /// holds through a lease of its file, anything else (a file, a pasted
  /// item, a blob) handed to [prepare] as it is. Null when the source
  /// cannot be read: no [library] for a library asset, or the library no
  /// longer lends it. [onProgress] is [prepareSource]'s.
  Future<PreparedMedia?> prepareInput(
    PreparationInput input,
    PreparationIntent intent, {
    ValueChanged<double>? onProgress,
  }) async {
    try {
      return await prepareSource(input, intent, onProgress: onProgress);
    } on PreparationFailed catch (error) {
      if (error.cause case _SourceUnread()) return null;
      rethrow;
    }
  }

  /// [prepareInput] for a caller that must say why: a library source that
  /// cannot be read fails with a [PreparationFailed] whose code names why,
  /// `sourceLost` (the library no longer holds the asset, or access no
  /// longer covers it), `network` (a cloud-held original did not
  /// download) or `unavailable` (no [library]). A failure of [prepare]
  /// itself comes through as it is.
  ///
  /// [onProgress] hears how much of a library original sent as a file has
  /// come from the cloud, between 0 and 1 and never 1: the item is whole
  /// with the result. One on the device tells nothing, nor does media, whose
  /// encoding comes after the download.
  Future<PreparedMedia> prepareSource(
    PreparationInput input,
    PreparationIntent intent, {
    ValueChanged<double>? onProgress,
  }) async {
    final key = MediaKey.tryParse(input.path);
    if (key != null) {
      if (LibraryKeys.read(key) case LibraryKeyTarget(
        :final asset,
        isThumbnail: false,
      )) {
        return _prepareLibrary(asset, intent, onProgress);
      }
      if ((key, capturedFile) case (final MediaKey$Local key, final leaseOf?)) {
        final file = await leaseOf(key);
        _resolved('capture', file == null ? 'missing' : 'leased', key: key);
        if (file != null) return _prepareLeased(input, intent, file);
        // Not in the capture cache: a pasted item's key, read as it is;
        // a capture's bytes let go before its job read them fail there.
        return prepare(input, intent);
      }
    }
    _resolved('other', 'asIs');
    return prepare(input, intent);
  }

  // Reports where an item's source was read from for its preparation.
  static void _resolved(String source, String result, {MediaKey? key}) {
    final gone = switch (result) {
      'missing' || 'downloadFailed' || 'noLibrary' => true,
      _ => false,
    };
    ChatDiagnostics.current.emit(
      gone ? ChatEventLevel.warning : ChatEventLevel.debug,
      ChatEventCategory.attach,
      AttachSendOp.sourceResolved,
      correlation: switch (key) {
        final MediaKey$Local key => ChatCorrelation(mediaKey: key.encoded),
        _ => ChatCorrelation.none,
      },
      fields: () => {'source': source, 'result': result},
    );
  }

  Future<PreparedMedia> _prepareLibrary(
    LibraryAssetId asset,
    PreparationIntent intent,
    ValueChanged<double>? onProgress,
  ) async {
    final library = this.library;
    if (library == null) {
      _resolved('library', 'noLibrary');
      throw const PreparationFailed('unavailable', cause: _SourceUnread());
    }
    final LibraryFileLease lease;
    try {
      lease = await library.original(
        asset,
        onProgress: switch (onProgress) {
          final tell? when intent == const PreparationIntent.file() =>
            (received, total) {
              if (total != null && received > 0 && received < total) {
                tell(received / total);
              }
            },
          _ => null,
        },
      );
    } on LibraryException catch (error) {
      // The codes the outbox reads as a lost source and as the network.
      final (result, code) = switch (error) {
        LibraryAssetUnavailable() => ('missing', 'sourceLost'),
        LibraryDownloadFailed() => ('downloadFailed', 'network'),
      };
      _resolved('library', result);
      throw PreparationFailed(code, cause: const _SourceUnread());
    }
    _resolved('library', 'leased');
    try {
      return await _keptPastLease(
        await prepare(
          PreparationInput(lease.path, mimeType: lease.mimeType),
          intent,
        ),
        lease.path,
      );
    } finally {
      await lease.release();
    }
  }

  Future<PreparedMedia> _prepareLeased(
    PreparationInput input,
    PreparationIntent intent,
    CapturedFile file,
  ) async {
    try {
      return await _keptPastLease(
        await prepare(
          PreparationInput(
            file.path,
            mimeType: input.mimeType,
            byteSize: input.byteSize,
          ),
          intent,
        ),
        file.path,
      );
    } finally {
      await file.release();
    }
  }

  // An output that is the leased file at [leased] would be gone with the
  // lease, and its upload would fail at open with the source lost: it is
  // copied into the output directory first, a written output from then on
  // (the host deletes it once uploaded, as any other). A copy, not a move:
  // the lender owns the file, and it may be the platform's own.
  Future<PreparedMedia> _keptPastLease(
    PreparedMedia prepared,
    String leased,
  ) async {
    final directory = outputDirectory;
    if (directory == null || !prepared.isOriginal || prepared.path != leased) {
      return prepared;
    }
    final dot = leased.lastIndexOf('.');
    final extension = dot > leased.lastIndexOf('/')
        ? leased.substring(dot)
        : '';
    // The host may name a folder it never made, and the platform may empty
    // a cache folder while the app runs: a copy into a missing folder fails.
    await Directory(directory).create(recursive: true);
    final kept = await File(leased).copy(
      '$directory/kept-${DateTime.now().microsecondsSinceEpoch}-'
      '${_kept++}$extension',
    );
    return PreparedMedia(
      kind: prepared.kind,
      path: kept.path,
      isOriginal: false,
      byteSize: prepared.byteSize,
      mimeType: prepared.mimeType,
      dimensions: prepared.dimensions,
      duration: prepared.duration,
      thumbnailPath: prepared.thumbnailPath,
      thumbnail: prepared.thumbnail,
      thumbnailDimensions: prepared.thumbnailDimensions,
      hasAudio: prepared.hasAudio,
      animated: prepared.animated,
      bytes: prepared.bytes,
    );
  }
}

// Marks a failure of reading an item's source, as against one of preparing
// what was read: [AttachPreparation.prepareInput] answers null for it.
final class _SourceUnread {
  const _SourceUnread();
}
