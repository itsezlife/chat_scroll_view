# Changelog

All notable changes to `composer_editable` are documented in this file. The
format is loosely based on [Keep a Changelog](https://keepachangelog.com/); this
package is pre-1.0.

## [Unreleased]

### Added (a hook for the field's feedback)

- `ExtendedFieldCues.play`: what plays a long press on a word and a moved
  handle (`ExtendedFieldCue`), stock's calls by default. Divergence N.

### Changed (a horizontal touch drag over a caret is not the field's)

- On Android and iOS a horizontal touch drag that starts on the field over a caret no longer belongs to the field at the touch slop: a horizontal drag around the field (a page's back swipe) takes it, and the field moves its caret by the drag only when nothing else does. Over a selection the field claims the drag at once on both platforms, as Android stock did. Stock Android moved the caret on any such drag; a host whose field sits inside a horizontal drag of its own now gets that drag. Divergence M in `DIVERGENCES.md`.

### Added (the text actions query, once for every field)

- `ProcessTextQueryCache`: a binary messenger over the platform's that answers the text processing actions query from its first reply, for every text field of the app, stock `EditableText`s included (they query on every mount, on the UI thread on Android). Queries in flight together share one call; a failed call is asked again; every other message passes through. A host installs it as its binding's messenger.

### Breaking

- The handle motion duration is `kHandleMotionDuration`; the former constant
  named after another client is gone.
- The magnifier's settle rate is `kMagnifierSettleMs`, named by its role; the
  per-axis aliases are `kMagnifierXSettleMs` and `kMagnifierYSettleMs`. The
  former constants are gone (the per-axis ones were internal and never
  exported).
- Local names in `text_selection.dart` changed to `focalY` and
  `magnifierCaretRect`; they are not API.
