import 'dart:async';
import 'dart:io' show File;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/prepare/attach_preparation.dart'
    show AttachPreparation, CapturedFileOf;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';

/// The untouched files behind picked items, lent for as long as an edit reads
/// them.
@internal
final class AttachOriginals {
  /// The originals in [library] and those of [capturedFile]; either is null
  /// where there are none.
  const AttachOriginals({this.library, this.capturedFile});

  /// See [AttachPreparation.library].
  final MediaLibrary? library;

  /// See [AttachPreparation.capturedFile].
  final CapturedFileOf? capturedFile;

  /// The original of [item], until it is released. Throws an
  /// [AttachOriginalMissing] when it is gone, a [LibraryException] when the
  /// library cannot give it, and an [UnsupportedError] for a source no edit
  /// is made from.
  Future<({String path, VoidCallback release})> leaseOf(
    AttachItem item, {
    CancellationToken? cancellation,
  }) async {
    switch (item.source) {
      case AttachSource$File(:final path):
        if (!File(path).existsSync()) throw const AttachOriginalMissing();
        return (path: path, release: () {});
      case AttachSource$Captured(:final localKey):
        final file = switch (MediaKey.tryParse(localKey)) {
          final MediaKey$Local key => await capturedFile?.call(key),
          _ => null,
        };
        if (file == null) throw const AttachOriginalMissing();
        return (path: file.path, release: () => unawaited(file.release()));
      case AttachSource$Library(:final assetId):
        final library = this.library;
        if (library == null) throw const AttachOriginalMissing();
        final lease = await library.original(
          LibraryAssetId(assetId),
          cancellation: cancellation,
        );
        return (path: lease.path, release: () => unawaited(lease.release()));
      case AttachSource$Blob() || AttachSource$Pasted():
        throw UnsupportedError('This source is not read here.');
    }
  }
}

/// The original of an edited item is not on the device any more.
@internal
final class AttachOriginalMissing implements Exception {
  /// The one there is.
  const AttachOriginalMissing();

  @override
  String toString() => 'AttachOriginalMissing';
}
