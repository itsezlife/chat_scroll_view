import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart'
    show
        MediaKey,
        MediaKey$Local,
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

  /// A preparation over [preparer] under [policy].
  factory AttachPreparation.withPreparer(
    MediaPreparer preparer,
    PreparationPolicy policy, {
    MediaLibrary? library,
    IntakeItems? items,
    CaptureCache? captures,
    int concurrency = 10,
  }) => AttachPreparation(
    prepare: (input, intent) => preparer.prepare(input, intent, policy).result,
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
    var finished = 0;
    var next = 0;
    Future<void> worker() async {
      while (next < items.length) {
        final item = items[next++];
        try {
          final prepared = await _prepareOne(item, request.options);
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
        finished++;
        onProgress?.call(finished / items.length);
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
  ) async {
    final intent = intentOf(item, options);
    switch (item.source) {
      case AttachSource$Library(:final assetId):
        final library = this.library;
        if (library == null) return null;
        final lease = await library.original(LibraryAssetId(assetId));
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
      case AttachSource$Captured(:final localKey):
        final (key, leaseOf) = (MediaKey.tryParse(localKey), capturedFile);
        if ((key, leaseOf) case (final MediaKey$Local key, final leaseOf?)) {
          return _prepareCaptured(item, intent, await leaseOf(key));
        }
        return null;
      case AttachSource$File(:final path):
        return prepare(
          PreparationInput(
            path,
            mimeType: item.facts.mimeType,
            byteSize: item.facts.byteSize,
          ),
          intent,
        );
      case AttachSource$Blob():
        final file = items?.fileOf(item.id);
        if (file case IntakeFile(source: IntakeSource$Blob(:final handle))) {
          return prepare(
            PreparationInput(
              '$handle',
              mimeType: file.mimeType,
              byteSize: file.size,
            ),
            intent,
          );
        }
        return null;
      case AttachSource$Pasted(:final localKey):
        return prepare(PreparationInput(localKey), intent);
    }
  }

  Future<PreparedMedia?> _prepareCaptured(
    AttachItem item,
    PreparationIntent intent,
    CapturedFile? file,
  ) async {
    if (file == null) return null;
    try {
      return await _keptPastLease(
        await prepare(
          PreparationInput(
            file.path,
            mimeType: item.facts.mimeType,
            byteSize: item.facts.byteSize,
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
