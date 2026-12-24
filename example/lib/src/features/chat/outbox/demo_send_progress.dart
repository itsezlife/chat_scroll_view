import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// The engine's tracked transfers, with how far an edited video's preparation
/// is in what its cells show: the engine tells of an item being prepared only
/// that it waits to send, and a long video would stand still for minutes.
///
/// The ring runs once over both halves of the work, and the bytes beside it
/// with it, of about as many as the job makes:
///
/// | The item | Shown |
/// | --- | --- |
/// | is prepared, its share told | the first half |
/// | is prepared and waits for its upload | half |
/// | uploads | the second half |
/// | uploads after a restart, or was never prepared here | as the engine tells |
/// | anything else (failed, sent, paused) | as the engine tells |
///
/// A cancel is the engine's: it takes the item out of its job, whichever half
/// it is in.
final class DemoSendProgress implements TrackedTransfers {
  /// [_engine] with the progress of the items [madeBytesOf] knows, which are
  /// about as large as it says.
  DemoSendProgress(
    this._engine, {
    required int? Function(MediaKey key) madeBytesOf,
  }) : _madeBytesOf = madeBytesOf;

  final TrackedTransfers _engine;
  final int? Function(MediaKey key) _madeBytesOf;

  // The share of each item prepared in this run, kept through its upload.
  final Map<MediaKey, double> _$shares = {};
  // Those with listeners, and the last one asked for without any.
  final Map<MediaKey, List<_Watch>> _$watches = {};

  /// Reads the shares from [jobs] (the engine's `watchJobs`) until the
  /// subscription is cancelled.
  StreamSubscription<List<PublishJobSnapshot>> follow(
    Stream<List<PublishJobSnapshot>> jobs,
  ) => jobs.listen(_learn);

  void _learn(List<PublishJobSnapshot> jobs) {
    final there = <MediaKey>{};
    final moved = <MediaKey>{};
    for (final job in jobs) {
      for (final item in job.items) {
        there.add(item.key);
        if (item.state case PublishItemState$Preparing(:final fraction)
            when _madeBytesOf(item.key) != null &&
                _$shares[item.key] != fraction) {
          _$shares[item.key] = fraction;
          moved.add(item.key);
        }
      }
    }
    _$shares.removeWhere((key, _) => !there.contains(key));
    for (final key in moved) {
      for (final watch in [...?_$watches[key]]) {
        watch.update();
      }
    }
  }

  AssetTransfer _shown(MediaKey key, AssetTransfer value) {
    final share = _$shares[key];
    if (share == null) return value;
    // The file's size and the guess before it differ: the first half is
    // rounded down and the second up, so the ring never steps back between.
    switch (value) {
      case AssetTransfer$Waiting(upload: true):
        final total = _madeBytesOf(key);
        if (total == null) return value;
        return AssetTransfer.sending((total * share / 2).floor(), total);
      case AssetTransfer$Sending(:final fraction):
        final total = value.total ?? _madeBytesOf(key);
        if (total == null) return value;
        final sent = (total * (1 + (fraction ?? 0)) / 2).ceil();
        return AssetTransfer.sending(sent, total);
      case _:
        return value;
    }
  }

  @override
  ValueListenable<AssetTransfer> watch(MediaKey key) =>
      (_$watches[key] ??= [_Watch(this, key)]).first;

  @override
  void download(MediaKey key, {TransferOrigin origin = TransferOrigin.user}) =>
      _engine.download(key, origin: origin);

  @override
  void cancel(MediaKey key) => _engine.cancel(key);

  @override
  Future<ContentFileLease?> leaseFile(MediaKey key) => _engine.leaseFile(key);

  @override
  Future<Uint8List?> readBytes(MediaKey key) => _engine.readBytes(key);
}

/// One key's value, read live; told of changes while it has listeners.
final class _Watch extends ChangeNotifier
    implements ValueListenable<AssetTransfer> {
  _Watch(this._view, this._key);

  final DemoSendProgress _view;
  final MediaKey _key;
  ValueListenable<AssetTransfer>? _engine;
  AssetTransfer _last = AssetTransfer.none;

  @override
  AssetTransfer get value =>
      _view._shown(_key, (_engine ?? _view._engine.watch(_key)).value);

  void update() {
    if (_engine == null || value == _last) return;
    _last = value;
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    if (!hasListeners) {
      // Taken out when its last listener left.
      final watches = _view._$watches[_key] ??= [];
      if (!watches.contains(this)) watches.add(this);
      _engine = _view._engine.watch(_key)..addListener(update);
      _last = value;
    }
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (hasListeners) return;
    _engine?.removeListener(update);
    _engine = null;
    final watches = _view._$watches[_key]?..remove(this);
    if (watches?.isEmpty ?? false) _view._$watches.remove(_key);
  }
}
