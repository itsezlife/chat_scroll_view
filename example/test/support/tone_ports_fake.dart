import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';

/// The device's tones as a test has them.
final class FakeSystemTones implements SystemTones {
  /// A device with [known].
  FakeSystemTones([this.known = const []]);

  /// The tones [list] answers with.
  List<SystemTone> known;

  /// Thrown by [list] while not null.
  Exception? failure;

  /// The files asked for and not given yet, by the tone's URI.
  final Map<Uri, Completer<Uri?>> asked = {};

  @override
  Future<List<SystemTone>> list() async {
    if (failure case final failure?) throw failure;
    return known;
  }

  @override
  Future<Uri?> bring(SystemTone tone) => (asked[tone.uri] = Completer()).future;

  @override
  Future<Uri?> nameOf(Uri file) async =>
      Uri.parse('content://app/${file.pathSegments.last}');
}

/// The added tones' files, in memory.
final class FakeToneFiles implements ToneFiles {
  /// Each file's name and where it was copied from.
  final Map<String, Uri> kept = {};

  /// Thrown by [keep] while not null.
  Exception? failure;

  @override
  Future<void> keep(Uri from, String name) async {
    if (failure case final failure?) throw failure;
    kept[name] = from;
  }

  @override
  Future<Uri?> find(String name) async =>
      kept.containsKey(name) ? Uri.file('/tones/$name') : null;

  @override
  Future<void> drop(String name) async => kept.remove(name);
}
