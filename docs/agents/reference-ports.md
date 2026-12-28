# Porting a reference animation, gesture or drawn surface

When a surface moves, follows a gesture, or is drawn per frame in the reference
(its draw pass or an animator's update computes positions, scales, alphas,
radii and clips from progress values), port that computation line by line. Do
not rebuild it from a list of constants: a rebuilt surface comes out close but
off.

Static screens do not need this; ordinary widgets from the reference's metrics
are enough there.

## The steps

1. **A frame function in pure Dart.** Its inputs are the values the reference's
   code reads (progress, pull offset, sizes, item count). Its output is one
   plain value with every rect, scale, alpha, radius and clip of that frame.
   Keep the reference's order of computation and its intermediate values one to
   one, its curves included: no framework default easing in place of the
   reference's interpolator.
2. **The widget only paints the frame.** A render object, a custom multi-child
   layout or a painter places the existing child widgets by the returned
   values. No implicit animation and no layout widget decides a position the
   reference computes. Hit testing reads the same rects.
3. **The repo's architecture stays around the function, not inside it.**
   Constants enter from the style and the theme tokens, with the reference's
   values as the default preset. Time and gesture state enter from the headless
   controller or session. A deliberate deviation (press feedback, the chrome's
   own surfaces) stays, and the feature's ADR records it.
4. **A line map** (our function to the reference's file and line ranges) lives
   in the feature's `.scratch/` folder. Code, tests, READMEs and CHANGELOGs
   never name the reference or its files.
5. **Table tests of the frame function.** For chosen inputs (rest, each
   threshold, quarter steps of each progress) assert values derived by hand
   from the reference's code.
6. **Acceptance is a recording, not a test.** Record our build on a phone, cut
   frames at the same crop and rate as a recording of the reference on the same
   phone, compare them side by side, and measure what is painted (pixels
   divided by the density): a layout box in the code is not the painted size.
   Ask the maintainer for the reference recording of the same gestures before
   starting.

## What this cannot carry over

The reference's artwork and effect files (licence), its theme colours and its
fonts. Those are matched by the recording.

## On a device

A port's implementer may use a connected phone for the example app only:
install over the existing app, record the screen, send input. Never uninstall
the app, clear its data, or run an integration test there without asking: each
wipes the example's data.
