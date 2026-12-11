import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// One banner shown by an [InAppNoticeController]: its [notice], and a
/// [serial] that tells a replacement apart from the banner it replaced
/// (even one of the same message).
@immutable
final class InAppNotice {
  /// The [serial]th banner, of [notice].
  const InAppNotice(this.serial, this.notice);

  /// Counts the banners shown, from 1.
  final int serial;

  /// What the banner shows.
  final MessageNotice notice;

  @override
  bool operator ==(Object other) =>
      other is InAppNotice && other.serial == serial && other.notice == notice;

  @override
  int get hashCode => Object.hash(serial, notice);

  @override
  String toString() => 'InAppNotice($serial, $notice)';
}

/// The in-app notice banner's behaviour, with no widget: which banner
/// shows, for how long, and what a tap does.
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | none | [show] n | n shows; [duration] starts |
/// | b shows | [show] n (any chat) | n replaces b; [duration] starts again |
/// | b shows | [duration] passes | none |
/// | b shows | [hold] (a drag began) | the timer stops |
/// | b held | [release] (let go in place) | [duration] starts again, whole |
/// | b shows | [dismiss] (swiped up) | none |
/// | b shows | [open] (tapped, pulled down) | none; [onOpen] hears b's notice once |
/// | b opened | [open] again (a tap during its exit) | nothing |
/// | b shows | [chatVisible] of b's chat | none |
///
/// One banner at a time: a newer notice replaces the one on show whatever
/// its chat; the skin animates the old one out as the new one comes in.
///
/// A listener hears each change of [value] once; adding the same listener
/// twice adds it once. After [dispose] every call is a silent no-op.
final class InAppNoticeController implements ValueListenable<InAppNotice?> {
  /// A controller whose banners show for [duration] (the notification
  /// policy's `bannerDuration`); [onOpen] opens a banner's chat.
  InAppNoticeController({
    this.duration = const Duration(seconds: 5),
    this.onOpen,
  });

  /// How long a banner shows untouched.
  final Duration duration;

  /// Opens the chat of a banner the user tapped or pulled down.
  final void Function(MessageNotice notice)? onOpen;

  InAppNotice? _$value;
  final List<VoidCallback> _$listeners = [];
  int _$serial = 0;
  Timer? _$timer;
  bool _$disposed = false;

  @override
  InAppNotice? get value => _$value;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  @override
  void addListener(VoidCallback listener) {
    if (_$disposed || _$listeners.contains(listener)) return;
    _$listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) => _$listeners.remove(listener);

  /// Whether the banner's timer is stopped by a touch.
  bool get isHeld => _$value != null && _$timer == null;

  /// Shows [notice], replacing the banner on show.
  void show(MessageNotice notice) {
    if (_$disposed) return;
    _set(InAppNotice(++_$serial, notice));
    _arm();
  }

  /// Takes the banner away, if one shows.
  void dismiss() {
    if (_$disposed || _$value == null) return;
    _set(null);
  }

  /// Opens the banner's chat and takes it away. Answers whether it did:
  /// a banner opens once, so a second tap while it leaves does nothing.
  bool open() {
    final shown = _$value;
    if (_$disposed || shown == null) return false;
    _set(null);
    onOpen?.call(shown.notice);
    return true;
  }

  /// Stops the timer while the user drags the banner.
  void hold() {
    _$timer?.cancel();
    _$timer = null;
  }

  /// The user let the banner go in place: it shows [duration] again.
  void release() {
    if (_$disposed || _$value == null) return;
    _arm();
  }

  /// The chat open and visible is now [chat]: its banner goes, the user is
  /// looking at it.
  void chatVisible(CachedChatId? chat) {
    if (chat != null && _$value?.notice.chat == chat) dismiss();
  }

  void _set(InAppNotice? next) {
    _$timer?.cancel();
    _$timer = null;
    _$value = next;
    for (final listener in List.of(_$listeners, growable: false)) {
      listener();
    }
  }

  void _arm() {
    _$timer?.cancel();
    _$timer = Timer(duration, () {
      _$timer = null;
      dismiss();
    });
  }

  /// Stops the timer and forgets the listeners; the banner state stays.
  void dispose() {
    _$disposed = true;
    _$timer?.cancel();
    _$timer = null;
    _$listeners.clear();
  }
}
