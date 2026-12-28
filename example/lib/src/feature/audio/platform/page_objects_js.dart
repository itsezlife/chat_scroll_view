import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// The web hook: whether files are played as objects of the page.
const bool $hasPageObjects = true;

/// The web hook: [bytes] as an object the page's player opens, until
/// [$releasePageObject].
Uri $pageObject(Uint8List bytes, {required String mimeType}) => Uri.parse(
  web.URL.createObjectURL(
    web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType)),
  ),
);

/// The web hook: lets go of [object].
void $releasePageObject(Uri object) => web.URL.revokeObjectURL('$object');
