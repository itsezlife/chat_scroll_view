import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/debug/attach_send_op.dart';
import 'package:attach_sheet/src/edit/attach_edit_results.dart';
import 'package:attach_sheet/src/edit/attach_sent_edits.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/prepare/preparation_run.dart';
import 'package:content_model/content_model.dart'
    show ChatCorrelation, ChatDiagnostics, ChatEventCategory, ChatEventLevel;
import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart'
    show
        MediaKey,
        MediaKey$Local,
        PreparationEdits,
        PreparationFailed,
        PreparationHandle,
        PreparationInput,
        PreparationIntent,
        PreparedMedia,
        RecipeAssetId;
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

/// Prepares one source file for an intent.
typedef PrepareFile =
    Future<PreparedMedia> Function(
      PreparationInput input,
      PreparationIntent intent,
    );

/// Starts to prepare one source file for an intent, telling how far it is and
/// stopping when asked; [AttachPreparation.withPreparer] runs `mpx_capture`'s
/// `MediaPreparer`.
typedef StartPreparing =
    PreparationHandle Function(
      PreparationInput input,
      PreparationIntent intent,
    );

/// A capture's file, leased from the capture cache: its [path] while the
/// lease holds, and [release] to let it go.
typedef CapturedFile = ({String path, Future<void> Function() release});

/// Sees that the rendered [file] of an edited photo is there, making it again
/// when it is not (`AttachSentEdits.make`).
typedef RemakeEditedFile =
    Future<AttachEditRemake> Function(RecipeAssetId file);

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
///
/// ## Edited items
///
/// An edited photo is prepared from the file its edit made. An edited video is
/// prepared from its source with the edits ([PreparationInput.edits]), in the
/// one pass that compresses it, whatever the send options say; the lease is
/// held for all of it. A photo with something moving over it is made into a
/// video the same way, from its edit's own files alone. A photo's file that is gone is made again where it can
/// be ([remakeEdited]). The files of an edit are looked for where they are now
/// ([editedFile]): an input read back after a restart may name a folder that
/// has moved. Neither ever goes as it was picked: what cannot be read or
/// applied fails the item.
final class AttachPreparation {
  /// A preparation running [prepare], which tells no progress.
  AttachPreparation({
    required PrepareFile prepare,
    PrepareFile? prepareRendered,
    MediaLibrary? library,
    IntakeItems? items,
    CapturedFileOf? capturedFile,
    String? Function(RecipeAssetId file)? editedFile,
    RemakeEditedFile? remakeEdited,
    String? outputDirectory,
    int concurrency = 10,
  }) : this.started(
         start: (input, intent) =>
             PreparationRun((run) => prepare(input, intent)),
         startRendered: switch (prepareRendered) {
           final prepare? => (input, intent) => PreparationRun(
             (run) => prepare(input, intent),
           ),
           null => null,
         },
         library: library,
         items: items,
         capturedFile: capturedFile,
         editedFile: editedFile,
         remakeEdited: remakeEdited,
         outputDirectory: outputDirectory,
         concurrency: concurrency,
       );

  /// A preparation running [start], whose progress and cancel are the item's.
  AttachPreparation.started({
    required this.start,
    this.startRendered,
    this.library,
    this.items,
    this.capturedFile,
    this.editedFile,
    this.remakeEdited,
    this.outputDirectory,
    this.concurrency = 10,
  });

  /// A preparation over [preparer] under [policy]. With [thumbnailFile] a
  /// thumbnail the preparer makes is written beside the output too
  /// (`PreparedMedia.thumbnailPath`), for a journal that keeps the prepared
  /// item past a restart (a publish job's). [edits] holds the files of the
  /// edited items.
  factory AttachPreparation.withPreparer(
    MediaPreparer preparer,
    PreparationPolicy policy, {
    MediaLibrary? library,
    IntakeItems? items,
    CaptureCache? captures,
    EditFiles? edits,
    RemakeEditedFile? remakeEdited,
    int concurrency = 10,
    bool thumbnailFile = false,
  }) {
    final rendered = PreparationPolicy(
      stills: _keepsRendered,
      thumbnail: policy.thumbnail,
      video: policy.video,
      concurrency: policy.concurrency,
      videoConcurrency: policy.videoConcurrency,
    );
    StartPreparing under(PreparationPolicy policy) =>
        (input, intent) => PreparationJobHandle(
          preparer.prepare(input, intent, policy, thumbnailFile: thumbnailFile),
        );
    return AttachPreparation.started(
      start: under(policy),
      startRendered: under(rendered),
      library: library,
      items: items,
      capturedFile: switch (captures) {
        final cache? => capturedIn(cache),
        null => null,
      },
      editedFile: edits?.pathOf,
      remakeEdited: remakeEdited,
      outputDirectory: preparer.outputDirectory,
      concurrency: concurrency,
    );
  }

  /// The files of the captures in [cache].
  static CapturedFileOf capturedIn(CaptureCache cache) => (key) async {
    final lease = await cache.store.leaseFile(CaptureCache.cacheKeyOf(key));
    if (lease == null) return null;
    return (path: lease.path, release: () async => lease.release());
  };

  /// Starts to prepare one file.
  final StartPreparing start;

  /// The device library, for library assets.
  final MediaLibrary? library;

  /// The intake files behind file and blob items.
  final IntakeItems? items;

  /// The files of captures, by their local key; null leaves captures out.
  final CapturedFileOf? capturedFile;

  /// The path of a file of an edit; null leaves edited photos out, and fails
  /// an edited video that has files.
  final String? Function(RecipeAssetId file)? editedFile;

  /// Makes the missing file of an edited photo again; null fails its item as
  /// a lost source.
  final RemakeEditedFile? remakeEdited;

  /// Prepares an edited photo's rendered file, which the editor already made
  /// at the size and quality to send: a second encoding would only cost
  /// detail. [start] when null.
  final StartPreparing? startRendered;

  /// Where an output that is a leased input is copied to outlive its
  /// lease: the preparer's output directory, whose files the host deletes
  /// once uploaded. Null where nothing is written (the web): the output is
  /// then the leased file itself.
  final String? outputDirectory;

  /// How many items are prepared at once.
  final int concurrency;

  // The rule for a photo that is already as it is to be sent: no size, weight
  // or format of the editor's makes it encode again.
  static const StillRule _keepsRendered = StillRule.reencodeWhenNeeded(
    side: 0x7fffffff,
    quality: 87,
    heavyQuality: 87,
    heavyMimeTypes: {},
    heavyBytes: 0x7fffffff,
    acceptedMimeTypes: {'image/jpeg', 'image/png', 'image/webp'},
    maxBytes: 0x7fffffff,
  );

  int _kept = 0;

  // What stands for the source of an item whose edits cannot be read, for
  // [startSource] to fail.
  static const String _unreadableEdits = 'attach-edits:unreadable';

  /// The intent of [item] under [options]. That of an edited video, and of a
  /// photo that becomes one, is a video's even when it is sent as a file: a
  /// file goes as it is, without the edits.
  static PreparationIntent intentOf(AttachItem item, SendOptions options) {
    if (AttachEditResults.isMadeAsVideo(item))
      return const PreparationIntent.video();
    if (options.asFiles) return const PreparationIntent.file();
    return switch (item.effectiveKind) {
      AttachKind.photo => PreparationIntent.photo(
        highQuality: options.highQuality,
      ),
      AttachKind.video ||
      AttachKind.animation => const PreparationIntent.video(),
      AttachKind.audio || AttachKind.file => const PreparationIntent.file(),
    };
  }

  /// The file name [item] is sent under, null when it has none: the source's,
  /// and for an edited item with the ending of what the edit makes (an edited
  /// HEIC goes as a JPEG, an edited video as an MP4).
  static String? fileNameOf(AttachItem item) {
    final name = item.facts.name;
    final file = AttachEditResults.isMadeAsVideo(item)
        ? '.mp4'
        : AttachEditResults.fileOf(item.derived?.localKey)?.value;
    if (name == null || file == null || !file.contains('.')) return name;
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    return '$stem${file.substring(file.lastIndexOf('.'))}';
  }

  /// Prepares every item of [request], reporting the share done to
  /// [onProgress]; completes with the outputs by item.
  ///
  /// With [leavesEditedVideos] those, and the photos that become one, are not
  /// prepared here and not among the outputs: applying an edit takes long, and a
  /// host that prepares in its publish jobs shows it, and can stop it, on the
  /// message ([inputOf], [startSource]).
  Future<Map<AttachItemId, PreparedMedia>> prepareAll(
    SendRequest request, {
    ValueChanged<double>? onProgress,
    bool leavesEditedVideos = false,
  }) async {
    final items = [
      for (final item in request.items)
        if (!leavesEditedVideos || !AttachEditResults.isMadeAsVideo(item)) item,
    ];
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
  ///
  /// An edited photo is prepared from its rendered file, named by the derived
  /// output's key, never from its source. An edited video's input is its source
  /// with the edits; one whose edits cannot be read has an input that fails
  /// (`PreparationFailed.unsupportedEdits`).
  PreparationInput? inputOf(AttachItem item) {
    if (item.derived?.localKey case final rendered?) {
      return PreparationInput(rendered);
    }
    final source = _sourceOf(item);
    final edits = item.edits;
    if (source == null || edits == null) return source;
    try {
      return PreparationInput(
        source.path,
        mimeType: source.mimeType,
        byteSize: source.byteSize,
        edits: AttachEditResults.preparationOf(
          edits,
          directory: _editDirectory ?? '',
          still: item.derived?.thumbnailKey,
        ),
      );
    } on FormatException {
      return const PreparationInput(_unreadableEdits);
    }
  }

  // Where the files of edits are now; null when there is no such folder.
  String? get _editDirectory {
    const name = 'name';
    final path = editedFile?.call(RecipeAssetId(name));
    return path?.substring(0, path.length - name.length - 1);
  }

  PreparationInput? _sourceOf(AttachItem item) {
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
  /// item, a blob) handed to [start] as it is. Null when the source
  /// cannot be read: no [library] for a library asset, or the library no
  /// longer lends it. [onProgress] hears [startSource]'s progress.
  Future<PreparedMedia?> prepareInput(
    PreparationInput input,
    PreparationIntent intent, {
    ValueChanged<double>? onProgress,
  }) async {
    final handle = startSource(input, intent);
    void tell() => onProgress?.call(handle.progress.value);
    handle.progress.addListener(tell);
    try {
      return await handle.result;
    } on PreparationFailed catch (error) {
      if (error.cause case _SourceUnread()) return null;
      rethrow;
    } finally {
      handle.progress.removeListener(tell);
    }
  }

  /// [prepareInput] for a caller that must say why: a library source that
  /// cannot be read fails with a [PreparationFailed] whose code names why,
  /// `sourceLost` (the library no longer holds the asset, or access no
  /// longer covers it), `network` (a cloud-held original did not
  /// download) or `unavailable` (no [library]; or an edited video whose asset
  /// is lost, which no other file replaces). A failure of the preparation
  /// itself comes through as it is.
  Future<PreparedMedia> prepareSource(
    PreparationInput input,
    PreparationIntent intent,
  ) => startSource(input, intent).result;

  /// As [prepareSource], with its progress and a cancel: that stops the work,
  /// deletes what was written and gives the source's lease back.
  ///
  /// The progress of a library original sent as a file is how much of it has
  /// come from the cloud: it is 1 only with the result, and one on the device
  /// tells nothing before. Media tells its encoding, not the download before it.
  PreparationHandle startSource(
    PreparationInput input,
    PreparationIntent intent,
  ) => PreparationRun((run) => _prepareSource(run, _rooted(input), intent));

  // [input] with its edits' files where they are now.
  PreparationInput _rooted(PreparationInput input) {
    if (input.path == _unreadableEdits) {
      throw const PreparationFailed(PreparationFailed.unsupportedEdits);
    }
    final edits = input.edits;
    if (edits == null || edits.files.isEmpty) return input;
    final directory = _editDirectory;
    if (directory == null) {
      throw const PreparationFailed(PreparationFailed.missingFile);
    }
    return PreparationInput(
      input.path,
      mimeType: input.mimeType,
      byteSize: input.byteSize,
      edits: PreparationEdits(
        recipe: edits.recipe,
        settings: edits.settings,
        overlay: edits.overlay,
        motion: edits.motion,
        still: edits.still,
        directory: directory,
      ),
    );
  }

  Future<PreparedMedia> _prepareSource(
    PreparationRun run,
    PreparationInput input,
    PreparationIntent intent,
  ) async {
    // It is made from the edit's own picture: the original need not be here.
    if (input.edits?.motion?.picture != null) {
      _resolved('edited', 'asIs');
      return run.follow(() => start(input, intent));
    }
    final key = MediaKey.tryParse(input.path);
    if (key != null) {
      if (EditedKeys.read(key) case final file?) {
        return _prepareEdited(run, file, intent);
      }
      if (LibraryKeys.read(key) case LibraryKeyTarget(
        :final asset,
        isThumbnail: false,
      )) {
        return _prepareLibrary(run, asset, input, intent);
      }
      if ((key, capturedFile) case (final MediaKey$Local key, final leaseOf?)) {
        final file = await leaseOf(key);
        _resolved('capture', file == null ? 'missing' : 'leased', key: key);
        if (file != null) return _prepareLeased(run, input, intent, file);
        // Not in the capture cache: a pasted item's key, read as it is;
        // a capture's bytes let go before its job read them fail there.
        return run.follow(() => start(input, intent));
      }
    }
    _resolved('other', 'asIs');
    return run.follow(() => start(input, intent));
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

  Future<PreparedMedia> _prepareEdited(
    PreparationRun run,
    RecipeAssetId file,
    PreparationIntent intent,
  ) async {
    final path = editedFile?.call(file);
    if (path == null || !File(path).existsSync()) {
      final remade = path == null
          ? AttachEditRemake.lost
          : await remakeEdited?.call(file) ?? AttachEditRemake.lost;
      if (remade != AttachEditRemake.made) {
        _resolved('edited', 'missing');
        // Never the original in its place: the user sent the edited one.
        throw PreparationFailed(
          remade == AttachEditRemake.lost ? 'sourceLost' : 'unavailable',
          cause: const _SourceUnread(),
        );
      }
      _resolved('edited', 'remade');
    } else {
      _resolved('edited', 'asIs');
    }
    return run.follow(
      () => (startRendered ?? start)(PreparationInput(path!), intent),
    );
  }

  Future<PreparedMedia> _prepareLibrary(
    PreparationRun run,
    LibraryAssetId asset,
    PreparationInput input,
    PreparationIntent intent,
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
        cancellation: run.cancellation,
        // Media is encoded after its download, which tells the progress.
        onProgress: intent == const PreparationIntent.file()
            ? (received, total) {
                if (total != null && received > 0 && received < total) {
                  run.report(received / total);
                }
              }
            : null,
      );
    } on LibraryException catch (error) {
      // The codes the outbox reads as a lost source and as the network.
      final (result, code) = switch (error) {
        // A lost source is asked for again, and another file has no edits.
        LibraryAssetUnavailable() when input.edits != null => (
          'missing',
          'unavailable',
        ),
        LibraryAssetUnavailable() => ('missing', 'sourceLost'),
        LibraryDownloadFailed() => ('downloadFailed', 'network'),
      };
      _resolved('library', result);
      throw PreparationFailed(code, cause: const _SourceUnread());
    }
    _resolved('library', 'leased');
    try {
      return await _keptPastLease(
        await run.follow(
          () => start(
            PreparationInput(
              lease.path,
              mimeType: lease.mimeType,
              edits: input.edits,
            ),
            intent,
          ),
        ),
        lease.path,
      );
    } finally {
      await lease.release();
    }
  }

  Future<PreparedMedia> _prepareLeased(
    PreparationRun run,
    PreparationInput input,
    PreparationIntent intent,
    CapturedFile file,
  ) async {
    try {
      return await _keptPastLease(
        await run.follow(
          () => start(
            PreparationInput(
              file.path,
              mimeType: input.mimeType,
              byteSize: input.byteSize,
              edits: input.edits,
            ),
            intent,
          ),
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
