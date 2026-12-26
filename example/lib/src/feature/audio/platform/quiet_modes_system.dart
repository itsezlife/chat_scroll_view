import 'package:content_model/content_model.dart' show QuietMode, QuietModes;
import 'package:flutter/services.dart';
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;

/// The quiet modes the app's own runner reports as the system tells it, for as
/// long as the app runs.
///
/// Only the macOS runner has the channel. It reports [QuietMode.locked]: the
/// system tells an app of nothing else without an entitlement.
final class QuietModes$System implements QuietModes {
  /// Listens from now on; none hold until the runner says so.
  QuietModes$System() {
    _channel.receiveBroadcastStream().listen(
      _report,
      onError: (Object error, StackTrace stackTrace) =>
          l.w('The quiet modes are not told: $error', stackTrace),
    );
  }

  static const EventChannel _channel = EventChannel(
    'chat_scroll_view_example/quiet_modes',
  );

  final listen.ValueNotifier<Set<QuietMode>> _$active = listen.ValueNotifier(
    const {},
  );

  @override
  listen.ValueListenable<Set<QuietMode>> get active => _$active;

  void _report(Object? names) {
    final before = _$active.value;
    final now = {
      for (final name in names as List<Object?>)
        ?QuietMode.values.asNameMap()[name],
    };
    if (before.length == now.length && before.containsAll(now)) return;
    _$active.value = Set.unmodifiable(now);
  }
}
