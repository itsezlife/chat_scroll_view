import 'dart:io';

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' show ContentKey;
import 'package:flutter/services.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_player/mpx_player.dart';

/// Where a native player reads the clips whose file is in the app bundle:
/// each is copied once from the bundle into a folder and played from there in
/// place ([PlayerSource.local]); other content has no source here.
///
/// It stands in for the backend a real host streams its videos from: the
/// bundle is no file a platform player can open, so the bytes land in one
/// first. Native platforms only (it writes files).
final class BundledVideoSources {
  /// The clips [fileOf] names a file of [bundle] for (the root bundle by
  /// default), copied into [folder] (the system's temporary folder by
  /// default).
  BundledVideoSources({
    required Future<String?> Function(ContentKey key) fileOf,
    Directory? folder,
    AssetBundle? bundle,
  }) : _fileOf = fileOf,
       _folder = folder,
       _bundle = bundle ?? rootBundle;

  final Future<String?> Function(ContentKey key) _fileOf;
  final Directory? _folder;
  final AssetBundle _bundle;
  final Map<String, Future<File>> _$copies = {};

  // What a platform player opens; the looped stickers are not its.
  static const String _clip = '.mp4';

  /// The sources of [key]: one local file for a bundled clip, none for any
  /// other key.
  Future<List<PlayerSource>> of(MediaKey key) async {
    final path = switch (key.contentKey) {
      final contentKey? => await _fileOf(contentKey),
      null => null,
    };
    if (path == null || !path.endsWith(_clip)) return const [];
    final file = await (_$copies[path] ??= _copy(path));
    return [PlayerSource.local(file.uri)];
  }

  Future<File> _copy(String path) async {
    final folder =
        _folder ?? Directory('${Directory.systemTemp.path}/demo-video');
    await folder.create(recursive: true);
    final file = File('${folder.path}/${path.split('/').last}');
    final bytes = await _bundle.load(path);
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file;
  }
}
