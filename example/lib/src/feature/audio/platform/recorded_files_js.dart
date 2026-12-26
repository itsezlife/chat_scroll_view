import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// The web hook: whether a recording outlives the run that made it. It is the
/// page's own object.
const bool $recordingsLast = false;

/// The web hook: a page has no folder.
Future<String?> $recordingsFolder() async => null;

/// The web hook: the recorder names its own object; [name] is only a name.
String $recordingPath(String? folder, String name) => name;

/// The web hook: how many bytes the recording at the object URL [path] has; 0
/// when the page has let go of it.
Future<int> $recordingSize(String path) async {
  try {
    final answer = await web.window.fetch(path.toJS).toDart;
    return (await answer.blob().toDart).size;
  } on Object {
    return 0;
  }
}
