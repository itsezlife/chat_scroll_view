import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_extent.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Keyboard implements SoftKeyboardPort {
  _Keyboard({required this.heightsIncludeSafeArea});

  final events = StreamController<double>.broadcast(sync: true);

  @override
  final bool heightsIncludeSafeArea;

  @override
  Stream<double> get heights => events.stream;

  @override
  Stream<bool> get animatingChanges => const Stream.empty();

  @override
  bool get isAnimating => false;

  @override
  double get restingHeight => 0;

  @override
  Future<void> hide() async {}

  Future<void> close() => events.close();
}

void main() {
  for (final (included, reached) in [(true, 300.0), (false, 324.0)]) {
    test('follows every height, the safe area ${included ? 'in' : 'added to'} '
        'it, and nothing after dispose', () async {
      final keyboard = _Keyboard(heightsIncludeSafeArea: included);
      final extent = SoftKeyboardExtent(keyboard, safeBottom: () => 24);
      final told = <double>[];
      extent.addListener(() => told.add(extent.value));

      keyboard.events
        ..add(300)
        ..add(0);
      expect(told, [reached, 0]);

      extent.dispose();
      expect(keyboard.events.hasListener, isFalse);
      await keyboard.close();
    });
  }
}
