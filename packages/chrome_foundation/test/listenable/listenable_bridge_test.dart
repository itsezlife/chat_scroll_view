import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listen/listen.dart' as listen;
import 'package:chrome_foundation/chrome_foundation.dart';

void main() {
  group('ListenableBridge', () {
    test('forwards adding and removing a listener to its source', () {
      final source = listen.ChangeNotifier();
      addTearDown(source.dispose);
      final bridge = ListenableBridge(source);
      var calls = 0;
      void listener() => calls++;

      bridge.addListener(listener);
      source.notifyListeners();
      bridge.removeListener(listener);
      source.notifyListeners();

      expect(calls, 1);
    });

    test('is equal to another bridge of the same source only', () {
      final source = listen.ChangeNotifier();
      final other = listen.ChangeNotifier();
      addTearDown(source.dispose);
      addTearDown(other.dispose);

      expect(ListenableBridge(source), ListenableBridge(source));
      expect(
        ListenableBridge(source).hashCode,
        ListenableBridge(source).hashCode,
      );
      expect(ListenableBridge(source), isNot(ListenableBridge(other)));
    });

    test('merges with foundation listenables', () {
      final source = listen.ChangeNotifier();
      final local = ChangeNotifier();
      addTearDown(source.dispose);
      addTearDown(local.dispose);
      var calls = 0;

      Listenable.merge([
        ListenableBridge(source),
        local,
      ]).addListener(() => calls++);
      source.notifyListeners();
      local.notifyListeners();

      expect(calls, 2);
    });
  });

  group('ValueListenableBridge', () {
    test('reads the value of its source', () {
      final source = listen.ValueNotifier(1);
      addTearDown(source.dispose);
      final bridge = ValueListenableBridge(source);

      source.value = 2;

      expect(bridge.value, 2);
    });

    test('is equal to another bridge of the same source only', () {
      final source = listen.ValueNotifier(1);
      final other = listen.ValueNotifier(1);
      addTearDown(source.dispose);
      addTearDown(other.dispose);

      expect(ValueListenableBridge(source), ValueListenableBridge(source));
      expect(
        ValueListenableBridge(source),
        isNot(ValueListenableBridge(other)),
      );
    });

    testWidgets('rebuilds a ValueListenableBuilder without resubscribing '
        'when built afresh', (tester) async {
      final source = _CountingNotifier(0);
      addTearDown(source.dispose);

      Widget build() => Directionality(
        textDirection: TextDirection.ltr,
        child: ValueListenableBuilder<int>(
          valueListenable: ValueListenableBridge(source),
          builder: (_, value, _) => Text('$value'),
        ),
      );

      await tester.pumpWidget(build());
      source.value = 1;
      await tester.pump();
      await tester.pumpWidget(build());

      expect(find.text('1'), findsOneWidget);
      expect(source.adds, 1);
    });
  });
}

final class _CountingNotifier extends listen.ValueNotifier<int> {
  _CountingNotifier(super.value);

  int adds = 0;

  @override
  void addListener(listen.VoidCallback listener) {
    adds++;
    super.addListener(listener);
  }
}
