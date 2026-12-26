/// Opt-in test and demo support for `chrome_foundation`: English and Russian
/// [ChromeStrings] presets, a snapshot helper for completeness checks,
/// [expectChromeText], which fails on text in the fallback style, and the cue
/// sink's fake and contract.
///
/// Production code never imports this library; the packages ship no
/// translation, so a host fills `ChromeStrings` from its own localisation.
library;

export 'src/testing/chrome_cue_sink_contract.dart';
export 'src/testing/chrome_strings_presets.dart';
export 'src/testing/chrome_strings_snapshot.dart';
export 'src/testing/chrome_text_check.dart';
export 'src/testing/recording_chrome_cue_sink.dart';
export 'src/testing/stroke_glyph_pixels.dart';
