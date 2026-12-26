import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';
import 'package:path_provider/path_provider.dart';

/// The VM hook: the tones in a folder beside the app's own files, which the
/// system does not empty.
ToneFiles $toneFiles() => ToneFiles$Folder(
  () async => Directory.fromUri(
    (await getApplicationSupportDirectory()).uri.resolve('tones/'),
  ),
);

/// The files in one folder, made with the first of them.
final class ToneFiles$Folder implements ToneFiles {
  /// The files in the folder [_folder] names, asked for once.
  ToneFiles$Folder(this._folder);

  final Future<Directory> Function() _folder;
  Future<Directory>? _$folder;

  Future<File> _file(String name) async =>
      File.fromUri((await (_$folder ??= _folder())).uri.resolve(name));

  @override
  Future<void> keep(Uri from, String name) async {
    final file = await _file(name);
    await file.parent.create(recursive: true);
    if (from.data case final data?) {
      await file.writeAsBytes(data.contentAsBytes(), flush: true);
    } else {
      await File.fromUri(from).copy(file.path);
    }
  }

  @override
  Future<Uri?> find(String name) async {
    final file = await _file(name);
    return file.existsSync() ? file.uri : null;
  }

  @override
  Future<void> drop(String name) async {
    final file = await _file(name);
    if (file.existsSync()) await file.delete();
  }
}
