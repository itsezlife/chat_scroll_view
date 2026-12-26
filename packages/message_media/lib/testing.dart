/// A fake of the seam rows read playback through, and the contract an
/// implementation of it keeps.
///
/// Opt-in: production entry points never export these, and production code
/// never imports them.
library;

export 'src/testing/fake_media_item_playback.dart';
export 'src/testing/media_item_playback_contract.dart';
