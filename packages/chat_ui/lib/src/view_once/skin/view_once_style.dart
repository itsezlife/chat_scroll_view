import 'package:chat_ui/src/view_once/view_once_policy.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:message_media/message_media.dart'
    show
        MediaCountdownRingLook,
        MediaRoundRowPolicy,
        MediaSparkFade,
        MediaSparkLook;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_ui/mpx_ui.dart' show ViewerFlightCorners, ViewerPolicy;

/// How a view-once surface looks and moves: every size, colour, curve and
/// time of it, one preset per platform.
///
/// | Part | [android] | [ios] | [desktop] |
/// | --- | --- | --- | --- |
/// | Behind | the chat, blurred | the chat, blurred and dimmed | the same, darker |
/// | A voice message goes | towards the middle | to the middle | the same |
/// | A round video | grows to most of the width | grows to the width | stays as large |
/// | The waveform | drains from its end | the same | the same |
/// | The control | a flame in a ring that empties | the same | the same |
/// | Spent | to dust where it is | the same | fades |
/// | Not spent | back to its row | the same | fades |
///
/// A browser opens none by its policy; a host that lets it has the desktop's.
///
/// ```dart
/// final style = ViewOnceStyle.android.copyWith(
///   button: const ViewOnceButtonLook(bottom: 32),
/// );
/// ```
@immutable
final class ViewOnceStyle {
  /// A look of the given parts.
  const ViewOnceStyle({
    this.backdrop = const ViewOnceBackdropLook(),
    this.motion = const ViewOnceMotion(),
    this.roundMotion,
    this.pictureMotion,
    this.place = const ViewOnceSpot(),
    this.round = const ViewOnceRoundLook(),
    this.voice = const ViewOnceVoiceLook(),
    this.hint = const ViewOnceHintLook(),
    this.seal = const ViewOnceSealLook(),
    this.button = const ViewOnceButtonLook(),
    this.dust = const ViewOnceDustLook(),
    this.dropsStartedSecond = false,
  });

  /// The preset of [platform].
  static ViewOnceStyle of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop || SoundPlatform.web => desktop,
  };

  /// Android's.
  static const ViewOnceStyle android = ViewOnceStyle(
    pictureMotion: ViewOncePictureMotion(),
    place: ViewOnceSpot(isBetweenBars: true),
    round: ViewOnceRoundLook(
      behind: Color(0xFF000000),
      row: MediaRoundRowPolicy.android,
    ),
    dropsStartedSecond: true,
  );

  /// iOS's.
  static const ViewOnceStyle ios = ViewOnceStyle(
    backdrop: ViewOnceBackdropLook(
      lightTone: (saturation: 0, brightness: 0),
      darkTone: (saturation: 0, brightness: 0),
      lightDim: Color(0x33000A26),
      darkDim: Color(0x99000000),
    ),
    motion: ViewOnceMotion(
      open: Duration(milliseconds: 420),
      openCurve: Cubic(0.33, 0.52, 0.25, 0.99),
      stretch: 1,
      back: Duration(milliseconds: 350),
      spent: Duration(milliseconds: 350),
      spentDelay: Duration(milliseconds: 200),
    ),
    place: ViewOnceSpot(pull: 0),
    round: ViewOnceRoundLook(
      size: ViewOnceRoundSize(most: 404, margin: 2),
      ring: ViewOnceRingLook(
        width: 4,
        inset: 6,
        color: Color(0x99FFFFFF),
        sparks: MediaSparkLook(
          most: 80,
          perStep: 1,
          speed: (min: 12.5, max: 14.5),
          life: (min: 0.25, max: 1.25),
          fades: MediaSparkFade.early,
          size: 1.4,
          alpha: 0.8,
        ),
      ),
    ),
    voice: ViewOnceVoiceLook(
      sparks: MediaSparkLook(
        most: 200,
        spread: (from: -65, to: 35),
        speed: (min: 40, max: 42),
        life: (min: 0.65, max: 1.65),
        fades: MediaSparkFade.early,
        size: 1.4,
      ),
      control: ViewOnceControlLook(
        flame: ViewOnceFlameLook(size: 32, shift: Offset(0, -2)),
        ring: ViewOnceRingLook(
          width: 1.67,
          inset: 2.17,
          color: null,
          sparks: MediaSparkLook(
            most: 90,
            perStep: 1,
            speed: (min: 10, max: 12),
            life: (min: 0.4, max: 1.4),
            fades: MediaSparkFade.early,
            size: 1.3,
          ),
        ),
      ),
    ),
    seal: ViewOnceSealLook(
      sparksFor: ViewOnceSide.incoming,
      countdown: ViewOnceCountdownLook(
        size: 28,
        color: Color(0xFFFFFFFF),
        disc: Color(0x80000000),
        ring: MediaCountdownRingLook.ios(),
        flameShift: Offset.zero,
      ),
    ),
    hint: ViewOnceHintLook(
      textAlign: TextAlign.center,
      fill: Color(0xFF18181A),
      radius: 11,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      maxWidth: 240,
      arrow: Size(20, 8),
      gap: 8,
      roundGap: 8,
      show: Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      showScale: 0.8,
    ),
    button: ViewOnceButtonLook(
      bottom: 10,
      padding: EdgeInsets.symmetric(horizontal: 17),
      height: 36,
      textStyle: TextStyle(fontSize: 17),
      lightFill: Color(0x1AFFFFFF),
      darkFill: Color(0x1AFFFFFF),
      press: null,
    ),
    dust: ViewOnceDustLook(
      most: 14000,
      speed: (min: 42, max: 84),
      life: (min: 0.7, max: 1.5),
      pull: -120,
      sweep: 0.8,
      ramp: 0.2,
      decay: 1,
      tail: 0.3,
    ),
  );

  /// A ring's sparks on a desktop.
  static const MediaSparkLook desktopRingSparks = MediaSparkLook(
    most: 40,
    perStep: 3,
    thins: 12,
    speed: (min: 100, max: 120),
    life: (min: 0.4, max: 0.5),
    fades: MediaSparkFade.early,
    size: 1.66,
  );

  /// A waveform's on a desktop.
  static const MediaSparkLook desktopWaveSparks = MediaSparkLook(
    most: 250,
    spread: (from: -80, to: 120),
    stretch: Offset(1.131, 1.414),
    shift: Offset(0, -0.2),
    speed: (min: 20, max: 34),
    life: (min: 0.42, max: 0.55),
    lift: 0.66,
  );

  /// macOS, Windows and Linux.
  static const ViewOnceStyle desktop = ViewOnceStyle(
    backdrop: ViewOnceBackdropLook(
      downscale: 4,
      blur: 24,
      lightTone: (saturation: 0, brightness: 0),
      darkTone: (saturation: 0, brightness: 0),
      lightDim: Color(0xC0101010),
      darkDim: Color(0x80101010),
    ),
    motion: ViewOnceMotion(
      open: Duration(milliseconds: 200),
      openCurve: Curves.linear,
      stretch: 1,
      back: Duration(milliseconds: 200),
      spent: Duration(milliseconds: 200),
      travels: false,
    ),
    place: ViewOnceSpot(pull: 0, isCentred: true),
    round: ViewOnceRoundLook(
      size: null,
      ring: ViewOnceRingLook(sparks: ViewOnceStyle.desktopRingSparks),
    ),
    voice: ViewOnceVoiceLook(
      sparks: ViewOnceStyle.desktopWaveSparks,
      control: ViewOnceControlLook(
        flame: ViewOnceFlameLook(size: 32),
        ring: ViewOnceRingLook(
          width: 1.66,
          inset: 3,
          color: null,
          sparks: ViewOnceStyle.desktopRingSparks,
        ),
      ),
    ),
    seal: ViewOnceSealLook(
      sparksFor: ViewOnceSide.none,
      countdown: ViewOnceCountdownLook(
        size: 44,
        color: Color(0xFFFFFFFF),
        disc: Color(0x56000000),
        ring: MediaCountdownRingLook(
          inset: 4,
          sparks: ViewOnceStyle.desktopRingSparks,
        ),
        flame: null,
      ),
    ),
    hint: ViewOnceHintLook(
      textAlign: TextAlign.center,
      radius: 4,
      padding: EdgeInsets.fromLTRB(10, 3, 10, 5),
      maxWidth: 200,
      arrow: Size(8, 4),
      gap: 16,
      roundGap: 16,
      isCentred: true,
      show: Duration(milliseconds: 200),
      curve: Curves.linear,
      showScale: 1,
    ),
    button: ViewOnceButtonLook(
      bottom: 14,
      height: 31,
      padding: EdgeInsets.symmetric(horizontal: 16),
      textStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      lightFill: Color(0x54000000),
      darkFill: Color(0x54000000),
      press: null,
    ),
    dust: null,
  );

  /// What is behind the message.
  final ViewOnceBackdropLook backdrop;

  /// How a voice message comes and goes.
  final ViewOnceMotion motion;

  /// How a round video does; null for as a voice message.
  final ViewOnceMotion? roundMotion;

  /// How the viewer of a photo or a video does; null for as any other's.
  final ViewOncePictureMotion? pictureMotion;

  /// How a round video, or a voice message, comes and goes.
  ViewOnceMotion motionOf({required bool isRound}) =>
      isRound ? roundMotion ?? motion : motion;

  /// Where the message goes.
  final ViewOnceSpot place;

  /// The round video.
  final ViewOnceRoundLook round;

  /// The voice message's draining parts.
  final ViewOnceVoiceLook voice;

  /// The words that say it plays once.
  final ViewOnceHintLook hint;

  /// The mark in the viewer of a photo or a video.
  final ViewOnceSealLook seal;

  /// The button that closes it.
  final ViewOnceButtonLook button;

  /// What a spent message crumbles into; null fades it.
  final ViewOnceDustLook? dust;

  /// Whether the time tells what is left down to its last whole second; see
  /// `MediaRowClock.dropsStartedSecond`.
  final bool dropsStartedSecond;

  /// This look with some parts replaced. A look that has no dust, or takes
  /// it away, is made by the constructor.
  ViewOnceStyle copyWith({
    ViewOnceBackdropLook? backdrop,
    ViewOnceMotion? motion,
    ViewOnceMotion? roundMotion,
    ViewOncePictureMotion? pictureMotion,
    ViewOnceSpot? place,
    ViewOnceRoundLook? round,
    ViewOnceVoiceLook? voice,
    ViewOnceHintLook? hint,
    ViewOnceSealLook? seal,
    ViewOnceButtonLook? button,
    ViewOnceDustLook? dust,
    bool? dropsStartedSecond,
  }) => ViewOnceStyle(
    backdrop: backdrop ?? this.backdrop,
    motion: motion ?? this.motion,
    roundMotion: roundMotion ?? this.roundMotion,
    pictureMotion: pictureMotion ?? this.pictureMotion,
    place: place ?? this.place,
    round: round ?? this.round,
    voice: voice ?? this.voice,
    hint: hint ?? this.hint,
    seal: seal ?? this.seal,
    button: button ?? this.button,
    dust: dust ?? this.dust,
    dropsStartedSecond: dropsStartedSecond ?? this.dropsStartedSecond,
  );
}

/// How much more vivid and how much brighter a blurred chat is, each a
/// fraction of the whole.
typedef ViewOnceTone = ({double saturation, double brightness});

/// The chat behind the message: a small, blurred still of it, and a dim.
@immutable
final class ViewOnceBackdropLook {
  /// A still 1/[downscale] as large, blurred by [blur] of its pixels.
  const ViewOnceBackdropLook({
    this.downscale = 14,
    this.blur = 14,
    this.lightTone = (saturation: 0.25, brightness: -0.04),
    this.darkTone = (saturation: 0.05, brightness: -0.02),
    this.lightDim = const Color(0x00000000),
    this.darkDim = const Color(0x00000000),
    this.bare = const Color(0xCC000000),
  });

  /// How much smaller the still is than the window.
  final double downscale;

  /// The blur's radius, in the still's pixels.
  final int blur;

  /// The still's tone in a light theme.
  final ViewOnceTone lightTone;

  /// The still's tone in a dark theme.
  final ViewOnceTone darkTone;

  /// Over the still in a light theme.
  final Color lightDim;

  /// Over the still in a dark theme.
  final Color darkDim;

  /// What is behind the message where the host has no
  /// `BackdropSnapshotSource` around its navigator.
  final Color bare;

  /// The still's tone in a theme of [brightness].
  ViewOnceTone toneOf(Brightness brightness) => switch (brightness) {
    Brightness.light => lightTone,
    Brightness.dark => darkTone,
  };

  /// What lies over the still in a theme of [brightness].
  Color dimOf(Brightness brightness) => switch (brightness) {
    Brightness.light => lightDim,
    Brightness.dark => darkDim,
  };
}

/// How the surface comes and goes. Under an instant motion speed it does
/// neither, and has no sparks and no dust.
@immutable
final class ViewOnceMotion {
  /// Times and curves of the given values.
  const ViewOnceMotion({
    this.open = const Duration(milliseconds: 520),
    this.openCurve = const Cubic(0.23, 1, 0.32, 1),
    this.stretch = 1.5,
    this.back = const Duration(milliseconds: 330),
    this.backCurve = const Cubic(0.23, 1, 0.32, 1),
    this.spent = const Duration(milliseconds: 520),
    this.spentDelay = Duration.zero,
    this.travels = true,
    this.drainOpen = Curves.easeOut,
    this.drainBack = Curves.easeIn,
    this.drainHaste = 1.25,
  });

  /// The way in.
  final Duration open;

  /// How it goes in.
  final Curve openCurve;

  /// How much longer than [open] the ring of a round video takes.
  final double stretch;

  /// The way back to the row.
  final Duration back;

  /// How it goes back.
  final Curve backCurve;

  /// How long what is around a spent message takes to go.
  final Duration spent;

  /// How long it waits before.
  final Duration spentDelay;

  /// Whether the message comes from its row and goes back to it, or fades in
  /// its place.
  final bool travels;

  /// How the waveform and the control turn into their draining form.
  final Curve drainOpen;

  /// How they turn back.
  final Curve drainBack;

  /// How much faster than the way they do.
  final double drainHaste;
}

/// How the viewer of a photo or a video that goes once it is opened comes out
/// of its cell and goes back: the picture's place, its corners, what its row
/// draws over it, the ground and the bars, all on one time.
@immutable
final class ViewOncePictureMotion {
  /// Times and a curve of the given values.
  const ViewOncePictureMotion({
    this.open = const Duration(milliseconds: 250),
    this.back = const Duration(milliseconds: 250),
    this.spent = const Duration(milliseconds: 250),
    // 1 - (1 - t)^2.
    this.curve = Curves.decelerate,
  });

  /// The way in.
  final Duration open;

  /// The way back to the cell.
  final Duration back;

  /// The way out of the window of one that is spent.
  final Duration spent;

  /// How it goes, there and back.
  final Curve curve;

  /// [viewer] with this motion.
  ViewerPolicy over(ViewerPolicy viewer) => viewer.copyWith(
    openDuration: open,
    closeDuration: back,
    slideOffDuration: spent,
    openCurve: curve,
    flightCorners: ViewerFlightCorners.interpolated,
  );
}

/// Where in the window the message goes.
@immutable
final class ViewOnceSpot {
  /// The row's middle, kept [band] of the window from its ends, and of its
  /// way from the window's middle [pull].
  const ViewOnceSpot({
    this.band = 0.3,
    this.pull = 0.78,
    this.isCentred = false,
    this.isBetweenBars = false,
  });

  /// How much of the window's height at either end is not for its middle.
  final double band;

  /// How much of its distance from the middle it keeps: 0 is the middle, 1
  /// its own place.
  final double pull;

  /// Whether it goes to the middle across the window too.
  final bool isCentred;

  /// Whether the middle is that of what the system's bars leave of the
  /// window, for a round video as well; else it is the window's own.
  final bool isBetweenBars;
}

/// How large a round video grows.
@immutable
final class ViewOnceRoundSize {
  /// [share] of the window's shorter side less [margin], [most] at most.
  const ViewOnceRoundSize({
    this.most = double.infinity,
    this.margin = 0,
    this.share = 1,
  });

  /// The most, before [share].
  final double most;

  /// What stays free of the window.
  final double margin;

  /// How much of it the circle is.
  final double share;

  /// The circle's diameter in [window].
  double diameterIn(Size window) =>
      (window.shortestSide - margin).clamp(0.0, most) * share;
}

/// The round video.
@immutable
final class ViewOnceRoundLook {
  /// A circle that grows to [size], or stays as large as its row's.
  const ViewOnceRoundLook({
    this.size = const ViewOnceRoundSize(most: 360, share: 0.92),
    this.ring = const ViewOnceRingLook(
      width: 3.33,
      inset: 7,
      color: Color(0xB2FFFFFF),
      within: 0,
      sparks: MediaSparkLook(
        most: 120,
        perStep: 3,
        steps: 80,
        thins: 12,
        speed: (min: 53.3, max: 88.9),
        life: (min: 0.6, max: 0.8),
        fades: MediaSparkFade.early,
        size: 2.8,
        trails: true,
      ),
    ),
    this.pictureIn = const Duration(milliseconds: 120),
    this.behind,
    this.row,
  });

  /// How large it grows; null keeps the row's size.
  final ViewOnceRoundSize? size;

  /// What is left of it, around its edge.
  final ViewOnceRingLook ring;

  /// How long the moving picture takes to come over the still one, where it
  /// does not show through a hole.
  final Duration pictureIn;

  /// What shows through the hole that opens in the still picture until the
  /// moving one is there; null opens none, and the moving one fades in.
  final Color? behind;

  /// The rules of a round video's row whose time stands at the circle's foot
  /// (`ViewOnceRoundLine`); null shows none.
  final MediaRoundRowPolicy? row;
}

/// A ring that empties as the item plays: it starts at the top, goes against
/// the clock and burns down to where it started.
@immutable
final class ViewOnceRingLook {
  /// A ring [width] thick, its middle [inset] inside its circle's edge.
  const ViewOnceRingLook({
    this.width = 3.33,
    this.inset = 7,
    this.color = const Color(0xB2FFFFFF),
    this.cap = StrokeCap.round,
    this.within,
    this.sparks,
  });

  /// How thick it is.
  final double width;

  /// How far inside the circle.
  final double inset;

  /// Its colour; null for that of the control's icon.
  final Color? color;

  /// How the ring ends.
  final StrokeCap cap;

  /// How far outside its box the ring and its sparks may show, the box taken
  /// as a square; null for anywhere.
  final double? within;

  /// What flies off its end; null for nothing.
  final MediaSparkLook? sparks;
}

/// The parts of a voice message that drain as it plays.
@immutable
final class ViewOnceVoiceLook {
  /// A waveform that drains, and a [control] that counts down.
  const ViewOnceVoiceLook({
    this.drains = true,
    this.sparks = const MediaSparkLook(
      most: 250,
      spread: (from: -80, to: 120),
      stretch: Offset(1.131, 1.414),
      shift: Offset(0, -0.2),
      speed: (min: 20, max: 34),
      life: (min: 0.42, max: 0.55),
      lift: 2,
      cap: StrokeCap.butt,
    ),
    this.sparksUntil = 0.99,
    this.control = const ViewOnceControlLook(),
  });

  /// Whether what was played goes from the waveform; otherwise it is the
  /// host's own.
  final bool drains;

  /// What flies off the last bar; null for nothing.
  final MediaSparkLook? sparks;

  /// The share of the item from which none do.
  final double sparksUntil;

  /// The play control's draining form; null keeps the host's own.
  final ViewOnceControlLook? control;
}

/// A piece that comes off a flame, rises and shrinks, in a box of one by one.
typedef ViewOnceEmber = ({Duration starts, Duration life, Rect from, Rect to});

/// The flame in the control's ring: one that swells and shrinks from its foot,
/// its tongues licking up, now and then with an ember coming off.
@immutable
final class ViewOnceFlameLook {
  /// A flame [size] wide and high.
  const ViewOnceFlameLook({
    this.size = 30.8,
    this.shift = Offset.zero,
    this.loop = const Duration(milliseconds: 2000),
    this.lick = const Duration(milliseconds: 500),
    this.swells = const [
      (at: 0, wide: 1.098, tall: 0.979),
      (at: 0.042, wide: 1.15, tall: 0.93),
      (at: 0.15, wide: 0.9, tall: 1.1),
      (at: 0.292, wide: 1.18, tall: 0.83),
      (at: 0.417, wide: 0.94, tall: 1.06),
      (at: 0.542, wide: 1.12, tall: 0.9),
      (at: 0.667, wide: 0.92, tall: 1.1),
      (at: 0.792, wide: 1.15, tall: 0.9),
      (at: 0.9, wide: 0.93, tall: 1.08),
      (at: 1, wide: 1.098, tall: 0.979),
    ],
    this.curve = const Cubic(0.3, 0, 0.7, 1),
    this.embers = const [
      (
        starts: Duration(milliseconds: 17),
        life: Duration(milliseconds: 300),
        from: Rect.fromLTWH(0.201, 0.42, 0.07, 0.14),
        to: Rect.fromLTWH(0.245, 0.17, 0.028, 0.045),
      ),
      (
        starts: Duration(milliseconds: 500),
        life: Duration(milliseconds: 233),
        from: Rect.fromLTWH(0.43, 0.11, 0.12, 0.22),
        to: Rect.fromLTWH(0.455, 0.02, 0.03, 0.045),
      ),
      (
        starts: Duration(milliseconds: 1000),
        life: Duration(milliseconds: 417),
        from: Rect.fromLTWH(0.71, 0.5, 0.06, 0.13),
        to: Rect.fromLTWH(0.635, 0.095, 0.02, 0.04),
      ),
    ],
  });

  /// How large the box it moves in is; the flame fills some two thirds.
  final double size;

  /// Where the box's middle is from the control's.
  final Offset shift;

  /// How long until it starts again.
  final Duration loop;

  /// How long its tongues take; the [loop] is some whole number of these.
  final Duration lick;

  /// How wide and tall it is at shares of the loop, from 0 to 1.
  final List<({double at, double wide, double tall})> swells;

  /// How it goes from one to the next.
  final Curve curve;

  /// What comes off it.
  final List<ViewOnceEmber> embers;
}

/// What the play control is while the item plays. While it is held the row's
/// own play glyph stands there: a press goes on with it.
@immutable
final class ViewOnceControlLook {
  /// A [flame], or a [glyph], in a [ring].
  const ViewOnceControlLook({
    this.flame = const ViewOnceFlameLook(),
    this.glyph,
    this.glyphSize = 24,
    this.ring = const ViewOnceRingLook(
      width: 1.66,
      inset: 3,
      color: null,
      cap: StrokeCap.butt,
      within: 1,
      sparks: MediaSparkLook(
        most: 40,
        perStep: 3,
        steps: 80,
        thins: 12,
        speed: (min: 35.6, max: 42.7),
        cap: StrokeCap.butt,
        life: (min: 0.4, max: 0.5),
        fades: MediaSparkFade.early,
        size: 1.66,
      ),
    ),
  });

  /// The flame in the ring while it plays; null for nothing.
  final ViewOnceFlameLook? flame;

  /// An icon there instead of the [flame].
  final ChromeIconId? glyph;

  /// How large it is.
  final double glyphSize;

  /// The ring.
  final ViewOnceRingLook ring;
}

/// The words over the message.
@immutable
final class ViewOnceHintLook {
  /// A box of the given measures over the message, pointing at it.
  const ViewOnceHintLook({
    this.fill = const Color(0xE6282828),
    this.color = const Color(0xFFFFFFFF),
    this.textStyle = const TextStyle(fontSize: 14),
    this.nameStyle = const TextStyle(fontWeight: FontWeight.w700),
    this.textAlign = TextAlign.start,
    this.radius = 12,
    this.padding = const EdgeInsets.fromLTRB(15, 8, 15, 8),
    this.maxWidth = 250,
    this.arrow = const Size(14, 6),
    this.arrowAt = 34,
    this.gap = 11,
    this.roundGap = 14.4,
    this.edge = 8,
    this.isCentred = false,
    this.show = const Duration(milliseconds: 350),
    this.curve = const Cubic(0.23, 1, 0.32, 1),
    this.showScale = 0.75,
  });

  /// The box.
  final Color fill;

  /// Its words.
  final Color color;

  /// Laid over the chrome's text.
  final TextStyle textStyle;

  /// Laid over that for the receiver's name.
  final TextStyle nameStyle;

  /// How its lines stand; a round video's are always centred.
  final TextAlign textAlign;

  /// Its corners.
  final double radius;

  /// Around the words.
  final EdgeInsets padding;

  /// The widest it is.
  final double maxWidth;

  /// The arrow's width and height; empty for none.
  final Size arrow;

  /// How far from a voice message's start the arrow points.
  final double arrowAt;

  /// Between the arrow and a voice message.
  final double gap;

  /// Between the arrow and a round video.
  final double roundGap;

  /// What stays free beside the window's edge.
  final double edge;

  /// Whether it stands over the message's middle; a round video's always
  /// does.
  final bool isCentred;

  /// How long it takes to come and to go.
  final Duration show;

  /// How it does.
  final Curve curve;

  /// The size it comes from, about the arrow's tip.
  final double showScale;
}

/// The mark in the bar of a photo's or a video's viewer: a one in a ring, half
/// of it broken.
@immutable
final class ViewOnceSealLook {
  /// A mark [size] wide in [color].
  const ViewOnceSealLook({
    this.size = 26.25,
    this.ringShare = 0.8,
    this.color = const Color(0xFFFFFFFF),
    this.sparks = ViewOnceStyle.desktopRingSparks,
    this.sparksFor = ViewOnceSide.both,
    this.hides = const Duration(milliseconds: 200),
    this.countdown = const ViewOnceCountdownLook(),
  });

  /// The side of the mark's box.
  final double size;

  /// How much of it the ring is wide.
  final double ringShare;

  /// The mark and its sparks.
  final Color color;

  /// The sparks off the ring's top.
  final MediaSparkLook sparks;

  /// Whose items have them.
  final ViewOnceSide sparksFor;

  /// How long the words at it take to go with the viewer's bar, and to come
  /// back.
  final Duration hides;

  /// The mark of what stays for some seconds.
  final ViewOnceCountdownLook countdown;
}

/// The mark in a viewer's bar that counts down the time of a photo or a video
/// that stays for some seconds: a ring that burns down around a flame, or
/// around the seconds left.
@immutable
final class ViewOnceCountdownLook {
  /// A mark [size] wide in [color].
  const ViewOnceCountdownLook({
    this.size = 23,
    this.color = const Color(0xFFE6E6E6),
    this.disc,
    this.ring = const MediaCountdownRingLook(
      inset: 1,
      sparks: MediaSparkLook(
        most: 40,
        perStep: 3,
        thins: 12,
        speed: (min: 35.6, max: 42.7),
        life: (min: 0.4, max: 0.5),
        fades: MediaSparkFade.early,
        size: 1.5,
      ),
    ),
    this.flame = 16,
    this.flameShift = const Offset(0, -1),
    this.seconds = const TextStyle(fontSize: 13),
  });

  /// The side of its box.
  final double size;

  /// The ring and what is in it.
  final Color color;

  /// The disc behind them; null for none.
  final Color? disc;

  /// The ring and its sparks.
  final MediaCountdownRingLook ring;

  /// How large the flame is; null for the seconds left instead of it.
  final double? flame;

  /// How far the flame is off the middle.
  final Offset flameShift;

  /// The seconds, laid over the chrome's text.
  final TextStyle seconds;
}

/// The button that closes the surface.
@immutable
final class ViewOnceButtonLook {
  /// A pill of the given measures at the window's lower edge.
  const ViewOnceButtonLook({
    this.lightFill = const Color(0x2E000000),
    this.darkFill = const Color(0x20FFFFFF),
    this.pressed = const Color(0x22FFFFFF),
    this.color = const Color(0xFFFFFFFF),
    this.textStyle = const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.height,
    this.bottom = 18,
    this.press = const ChromeInkBounce(
      factor: 0.9,
      pressDuration: Duration(milliseconds: 80),
      releaseDuration: Duration(milliseconds: 350),
      releaseCurve: OvershootCurve(1.5),
    ),
  });

  /// The pill in a light theme.
  final Color lightFill;

  /// The pill in a dark theme.
  final Color darkFill;

  /// The ink of a press.
  final Color pressed;

  /// The words.
  final Color color;

  /// Laid over the chrome's text.
  final TextStyle textStyle;

  /// Around the words.
  final EdgeInsets padding;

  /// Its height; null for that of its words.
  final double? height;

  /// From the window's lower safe edge.
  final double bottom;

  /// How it answers a press; null for its ink alone.
  final ChromeInkScale? press;

  /// The pill in a theme of [brightness].
  Color fillOf(Brightness brightness) => switch (brightness) {
    Brightness.light => lightFill,
    Brightness.dark => darkFill,
  };
}

/// The dust a spent message crumbles into: its picture in small squares, each
/// on a way of its own. It crumbles from its start to its end.
@immutable
final class ViewOnceDustLook {
  /// Squares of the given flight.
  const ViewOnceDustLook({
    this.least = 1.5,
    this.most = 50000,
    this.speed = (min: 26, max: 52),
    this.life = (min: 0.61, max: 1.3),
    this.pull = -65,
    this.sweep = 0.6,
    this.early = 0.1,
    this.ramp = 0.2,
    this.decay = 1.2,
    this.tail = 0.55,
  });

  /// The smallest side of a square.
  final double least;

  /// The most squares there are; a large message has larger ones.
  final int most;

  /// How fast one flies off, in logical pixels a second.
  final ({double min, double max}) speed;

  /// How long one lives, in seconds.
  final ({double min, double max}) life;

  /// How fast they turn downwards, in logical pixels a second squared; less
  /// than 0 is up.
  final double pull;

  /// How many seconds later than the start the end begins.
  final double sweep;

  /// How many seconds before the message goes the first ones have begun.
  final double early;

  /// How long one takes to come loose, in seconds.
  final double ramp;

  /// How much of its life a second takes.
  final double decay;

  /// The last seconds of its life, in which it goes out.
  final double tail;
}

/// How a surface that is [ViewOnceState$Leaving] goes away.
enum ViewOnceLeave {
  /// Back to its row.
  toRow,

  /// It crumbles where it is.
  toDust,

  /// It fades where it is.
  fades;

  /// How [state] goes by [style], with its row on the screen or not.
  static ViewOnceLeave of(
    ViewOnceState$Leaving state,
    ViewOnceStyle style, {
    required bool hasRow,
  }) {
    if (state.isSpent) return style.dust == null ? fades : toDust;
    if (state.end == ViewOnceEnd.gone || !hasRow) return fades;
    return style.motion.travels ? toRow : fades;
  }
}
