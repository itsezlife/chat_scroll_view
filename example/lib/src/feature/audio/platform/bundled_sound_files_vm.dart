import 'dart:io';

import 'package:flutter/services.dart';
import 'package:mpx_player/mpx_player.dart';

/// The asset at [assetPath] of [bundle], copied into [folder] (one of the
/// system's temporary folder unless given): no platform player opens a file of
/// the bundle.
Future<PlayerSource> $bundledSource(
  String assetPath, {
  required String mimeType,
  required AssetBundle bundle,
  String? folder,
}) async {
  final directory = Directory(
    folder ?? '${Directory.systemTemp.path}/bundled-sounds',
  );
  await directory.create(recursive: true);
  final file = File('${directory.path}/${assetPath.split('/').last}');
  final bytes = await bundle.load(assetPath);
  await file.writeAsBytes(
    bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    flush: true,
  );
  return PlayerSource.local(file.uri, mimeType: mimeType);
}
