import 'dart:js_interop';
import 'dart:typed_data';

/// The web hook: the bytes of the asset at [path], fetched on demand over HTTP.
///
/// The comment chunks are kept out of the bundle (and the service worker) and
/// served as static files from the `web/comments/` link, so the browser loads
/// only the chunks a chat reaches.
Future<Uint8List> $loadAssetBytes(String path) async {
  final webPath = path.replaceFirst('assets/comments/', 'comments/');
  final response = await _$fetch(webPath.toJS).toDart;
  if (!response.ok) {
    throw Exception(
      'Failed to load asset "$path": '
      'HTTP ${response.status} ${response.statusText.toDart}',
    );
  }
  return (await response.arrayBuffer().toDart).toDart.asUint8List();
}

@JS('fetch')
external JSPromise<_Response> _$fetch(JSString url);

extension type _Response(JSObject _) implements JSObject {
  external bool get ok;
  external int get status;
  external JSString get statusText;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}
