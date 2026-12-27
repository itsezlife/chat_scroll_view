import 'package:chat_ui/src/view_once/skin/view_once_control.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/skin/view_once_waveform.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';

/// A host's media policy for a voice message on a view-once surface: the same
/// bubble, its waveform draining, its control counting down, its time told as
/// what is left.
///
/// The host lays the message out and draws it by [over], as its row does:
///
/// ```dart
/// message: (context, once) => VoiceBubble(
///   message,
///   policy: ViewOnceMedia.over(chatPolicy, once.style),
/// ),
/// ```
abstract final class ViewOnceMedia {
  /// [policy] with the parts [style] drains.
  static MessageMediaPolicy over(
    MessageMediaPolicy policy,
    ViewOnceStyle style,
  ) {
    final voice = policy.rows.voice;
    final ViewOnceVoiceLook(:drains, :control) = style.voice;
    return policy.copyWith(
      rows: policy.rows.copyWith(
        voice: voice.copyWith(
          clock: voice.clock.copyWith(
            idle: MediaClockForm.total,
            active: MediaClockForm.remaining,
            dropsStartedSecond: style.dropsStartedSecond,
          ),
          slots: voice.slots.copyWith(
            waveform: drains ? _waveform : null,
            control: control == null ? null : _control,
            onceMark: control == null ? null : _markOver(voice.slots.onceMark),
          ),
        ),
      ),
    );
  }

  static Color _discOf(BuildContext context, MediaCellData data) =>
      data.fileRowColors?.disc ?? ChromeThemeScope.paletteOf(context).accent;

  static MediaVoiceRowPolicy _voiceOf(MediaCellData data) =>
      data.fileStack?.voice ?? data.rows?.voice ?? MediaVoiceRowPolicy.android;

  static Widget _waveform(
    BuildContext context,
    MediaCellData data,
    Widget stock,
  ) {
    final once = ViewOnceScope.of(context);
    final own = ViewOnceWaveform(
      waveform: MediaWaveformHeights.waveformOf(data.item),
      bars: _voiceOf(data).bars,
      look: once.style.voice,
      order: _voiceOf(data).once,
      color: data.fileRowColors?.seekPlayed ?? _discOf(context, data),
      mirrored:
          (data.fileRow?.mirrorsInRtl ?? false) &&
          Directionality.of(context) == TextDirection.rtl,
    );
    return once.slots.waveform?.call(context, once, own) ?? own;
  }

  static Widget _control(
    BuildContext context,
    MediaCellData data,
    Widget stock,
  ) {
    final once = ViewOnceScope.of(context);
    final look = once.style.voice.control;
    if (look == null) return stock;
    final own = ViewOnceControl(
      look: look,
      disc: _discOf(context, data),
      icon: data.fileRowColors?.discIcon ?? const Color(0xFFFFFFFF),
      row: _voiceOf(data).look,
    );
    return once.slots.control?.call(context, once, own) ?? own;
  }

  static MediaVoiceSlotBuilder _markOver(MediaVoiceSlotBuilder? host) =>
      (context, data, stock) => ViewOnceMark(
        mark: _voiceOf(data).look.once,
        child: host?.call(context, data, stock) ?? stock,
      );
}
