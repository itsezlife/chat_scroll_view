import 'dart:async';
import 'dart:typed_data';

import 'package:attach_sheet/attach_sheet.dart' show AttachWorkFiles;
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_library/mpx_library.dart' show IntakeFile, IntakeSource;

/// What was pasted, as the files a drop would bring.
abstract final class PastedFiles {
  /// The file of [media]; null when its bytes cannot be kept.
  static Future<IntakeFile?> of(PastedMedia media) async {
    switch (media) {
      case PastedMedia$File(:final path, :final mimeType):
        if (!await $isLocalFile(path)) return null;
        return IntakeFile(
          source: IntakeSource.path(path),
          name: AttachWorkFiles.nameOf(path),
          size: await $localFileSize(path),
          mimeType: mimeType,
        );
      case PastedMedia$Bytes(:final bytes, :final mimeType):
        final name =
            media.name ?? 'pasted.${mimeType.split('/').last.split('+').first}';
        final source = switch ($fileHandle(
          bytes,
          name: name,
          mimeType: mimeType,
        )) {
          final handle? => IntakeSource.blob(handle),
          null => switch (await write(bytes, name)) {
            final path? => IntakeSource.path(path),
            null => null,
          },
        };
        return source == null
            ? null
            : IntakeFile(
                source: source,
                name: name,
                size: bytes.length,
                mimeType: mimeType,
              );
    }
  }

  /// The files of all [media] that can be read, in order.
  static Future<List<IntakeFile>> ofAll(List<PastedMedia> media) async => [
    for (final one in media) ?await of(one),
  ];

  /// Writes [bytes] as a new file [name]d so in the attach folder: a cache,
  /// whose files the system may take once nothing reads them. Null where there
  /// is no folder.
  static Future<String?> write(Uint8List bytes, String name) async {
    final path = await newPath(name);
    if (path == null) return null;
    try {
      await $writeLocalFile(path, bytes);
      return path;
    } on Object {
      return null;
    }
  }

  /// A path of its own for a file [name]d so in the attach folder; null where
  /// there is none.
  static Future<String?> newPath(String name) async {
    final folder = await ChatAttach.workDirectory();
    if (folder.isEmpty) return null;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    return '$folder/edit-$stamp-${AttachWorkFiles.nameOf(name)}';
  }
}
