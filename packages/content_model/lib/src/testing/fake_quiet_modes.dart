import 'package:content_model/content_model.dart';
import 'package:listen/listen.dart';

/// A [QuietModes] for tests, whose system is the test: [report].
final class FakeQuietModes implements QuietModes {
  /// Starts with none.
  FakeQuietModes();

  final ValueNotifier<Set<QuietMode>> _$active = ValueNotifier(const {});

  /// The system says that exactly [modes] hold.
  void report(Set<QuietMode> modes) {
    final before = _$active.value;
    if (before.length == modes.length && before.containsAll(modes)) return;
    _$active.value = Set.unmodifiable(modes);
  }

  @override
  ValueListenable<Set<QuietMode>> get active => _$active;

  /// Releases [active].
  void dispose() => _$active.dispose();
}
