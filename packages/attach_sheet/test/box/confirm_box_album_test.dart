import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:attach_sheet/src/box/confirm_box_album.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

/// `a` over the whole width, `b` and `c` beside each other under it.
const _group = ConfirmBoxGroup(
  places: [
    Rect.fromLTWH(0, 0, 200, 100),
    Rect.fromLTWH(0, 100, 100, 100),
    Rect.fromLTWH(100, 100, 100, 100),
  ],
  height: 200,
);

/// One over the other.
const _stack = ConfirmBoxGroup(
  places: [Rect.fromLTWH(0, 0, 200, 100), Rect.fromLTWH(0, 100, 200, 100)],
  height: 200,
);

List<AttachItemId> _ids(String names) => [
  for (final name in names.split('')) AttachItemId(name),
];

const AttachItemId _a = AttachItemId('a');
const AttachItemId _b = AttachItemId('b');
const AttachItemId _c = AttachItemId('c');

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  late ConfirmBoxAlbum album;

  setUp(() {
    album = ConfirmBoxAlbum(ConfirmBoxGroupStyle.$Desktop)
      ..show(_ids('abc'), _group);
    addTearDown(album.dispose);
  });

  test('the first layout is there at once', () {
    expect(album.isMoving, isFalse);
    expect(album.height, 200);
    expect(album.rectOf(_c), _group.places[2]);
  });

  test('a new layout of the same pictures settles, the height with it', () {
    const other = ConfirmBoxGroup(
      places: [
        Rect.fromLTWH(0, 0, 100, 300),
        Rect.fromLTWH(100, 0, 100, 150),
        Rect.fromLTWH(100, 150, 100, 150),
      ],
      height: 300,
    );
    album.show(_ids('abc'), other);
    expect(album.rectOf(_a), _group.places[0]);
    expect(album.height, 200);
    album.advance(_ms(100));
    expect(album.rectOf(_a), const Rect.fromLTWH(0, 0, 150, 200));
    expect(album.height, 250);
    album.advance(_ms(200));
    expect(album.isMoving, isFalse);
    expect(album.rectOf(_a), other.places[0]);
  });

  test('one added or removed is there at once', () {
    album.show(_ids('ab'), _stack);
    expect(album.isMoving, isFalse);
    expect(album.rectOf(_b), _stack.places[1]);
  });

  test('the lift takes its time, and all share it', () {
    var told = 0;
    album
      ..addListener(() => told++)
      ..grab(_b, const Offset(20, 120));
    expect(album.lift, 0);
    album.advance(_ms(75));
    expect(album.lift, 0.5);
    album.advance(_ms(150));
    expect(album.lift, 1);
    expect(album.isMoving, isFalse);
    expect(album.held, _b);
    expect(album.top, _b);
    expect(told, 3);
  });

  test('the held picture goes with the pointer, both ways', () {
    album
      ..grab(_b, const Offset(20, 120))
      ..move(const Offset(70, 40));
    expect(album.rectOf(_b), const Rect.fromLTWH(50, 20, 100, 100));
  });

  group('the place a drop takes', () {
    // Held, the middle of it, the order that comes of it.
    final cases = <(String, AttachItemId, Offset, String)>[
      ('over itself', _b, const Offset(60, 160), 'abc'),
      ('past the middle of the next', _b, const Offset(160, 150), 'acb'),
      ('before the middle of the next', _b, const Offset(120, 150), 'abc'),
      (
        'the one alone in its row, its upper half',
        _b,
        const Offset(20, 20),
        'bac',
      ),
      ('its lower half', _c, const Offset(20, 80), 'acb'),
      ('down onto the start of a row', _a, const Offset(20, 150), 'abc'),
      ('down past the first of a row', _a, const Offset(80, 150), 'bac'),
      ('outside, to the nearest', _a, const Offset(400, 400), 'bca'),
    ];
    for (final (name, held, at, order) in cases) {
      test(name, () {
        final ids = _ids('abc');
        album
          ..grab(held, album.rectOf(held).center)
          ..move(at);
        final moved = album.drop();
        if (moved != null) {
          expect(ids[moved.from], held);
          ids.insert(moved.to, ids.removeAt(moved.from));
        }
        expect(ids, _ids(order));
      });
    }

    test('two over each other change places up and down', () {
      album
        ..show(_ids('ab'), _stack)
        ..grab(_a, const Offset(100, 50))
        ..move(const Offset(100, 160));
      expect(album.drop(), (from: 0, to: 1));
    });
  });

  test('the two beside the gap go apart, and back as it moves on', () {
    album
      ..grab(_a, const Offset(100, 50))
      ..advance(_ms(150))
      ..move(const Offset(80, 150))
      ..advance(_ms(300));
    // `a` goes between them.
    expect(album.rectOf(_b), _group.places[1].translate(-5, 0));
    expect(album.rectOf(_c), _group.places[2].translate(5, 0));
    album
      ..move(const Offset(100, 50))
      ..advance(_ms(375));
    expect(album.rectOf(_b), _group.places[1].translate(-2.5, 0));
    album.advance(_ms(450));
    expect(album.rectOf(_b), _group.places[1]);
  });

  test('a drop settles from under the pointer into the new order', () {
    album
      ..grab(_c, const Offset(150, 150))
      ..advance(_ms(150))
      ..move(const Offset(100, 20))
      ..advance(_ms(300));
    final held = album.rectOf(_c);
    expect(album.drop(), (from: 2, to: 0));
    album.show(_ids('cab'), _group);
    expect(album.held, isNull);
    expect(album.top, _c);
    expect(album.rectOf(_c), held);
    album.advance(_ms(400));
    expect(album.rectOf(_c), Rect.lerp(held, _group.places[0], 0.5));
    album.advance(_ms(500));
    expect(album.rectOf(_c), _group.places[0]);
    expect(album.rectOf(_b), _group.places[2]);
    expect(album.lift, 0);
    expect(album.isMoving, isFalse);
  });

  test('caught on its way, it goes on from where it is', () {
    album
      ..grab(_c, const Offset(150, 150))
      ..advance(_ms(150))
      ..move(const Offset(100, 20))
      ..drop();
    album
      ..show(_ids('cab'), _group)
      ..advance(_ms(250));
    final onItsWay = album.rectOf(_c);
    final other = album.rectOf(_a);
    final lift = album.lift;
    expect(lift, inExclusiveRange(0, 1));
    album.grab(_c, onItsWay.center);
    expect(album.rectOf(_c).center, onItsWay.center);
    expect(album.rectOf(_c).size, onItsWay.size);
    expect(album.rectOf(_a), other);
    expect(album.lift, lift);
    // Still growing to its new size, with the pointer in its middle.
    album.advance(_ms(500));
    expect(album.rectOf(_c).size, _group.places[0].size);
    expect(
      (album.rectOf(_c).center - onItsWay.center).distance,
      lessThan(0.001),
    );
  });

  test('taken away, it goes back', () {
    album
      ..grab(_c, const Offset(150, 150))
      ..move(const Offset(20, 20))
      ..release()
      ..advance(_ms(200));
    expect(album.rectOf(_c), _group.places[2]);
    expect(album.drop(), isNull);
  });

  test('the held one removed, the rest have their places', () {
    album
      ..grab(_c, const Offset(150, 150))
      ..advance(_ms(150))
      ..show(_ids('ab'), _stack);
    expect(album.held, isNull);
    expect(album.rectOf(_a), _stack.places[0]);
    album.advance(_ms(300));
    expect(album.lift, 0);
  });

  test('without motion everything is there at once', () {
    album
      ..style = ConfirmBoxGroupStyle.$Desktop.withSpeed(
        ChromeMotionSpeed.instant,
      )
      ..grab(_c, const Offset(150, 150));
    expect(album.lift, 1);
    album
      ..move(const Offset(20, 20))
      ..drop();
    album.show(_ids('cab'), _group);
    expect(album.isMoving, isFalse);
    expect(album.rectOf(_c), _group.places[0]);
    expect(album.lift, 0);
  });

  test('another motion is taken from the style', () {
    album
      ..style = ConfirmBoxGroupStyle.$Desktop.copyWith(
        lift: const MotionSpec(Duration(seconds: 1), Curves.linear),
      )
      ..grab(_c, const Offset(150, 150))
      ..advance(_ms(500));
    expect(album.lift, 0.5);
  });
}
