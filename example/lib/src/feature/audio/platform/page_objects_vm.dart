import 'dart:typed_data';

/// The native hook: whether files are played as objects of the page.
const bool $hasPageObjects = false;

/// The native hook: there is no page.
Uri $pageObject(Uint8List bytes, {required String mimeType}) =>
    throw UnsupportedError('no page');

/// The native hook: nothing was made.
void $releasePageObject(Uri object) {}
