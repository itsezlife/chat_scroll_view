/// The bounded map behind the stores that keep their newest entries.
library;

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  List<String> kept(LatestMap<String, int> map) => [
    for (final MapEntry(:key, :value) in map.entries) '$key$value',
  ];

  test('the entry kept longest ago makes room; one kept again is new', () {
    final map = LatestMap<String, int>(limit: 2)
      ..keep('a', 1)
      ..keep('b', 1)
      ..keep('a', 2)
      ..keep('c', 1);
    expect(kept(map), ['a2', 'c1']);
    expect(map['b'], isNull);
    expect(map.forget('a'), 2);
    expect(map.forget('a'), isNull);
    expect(kept(map), ['c1']);
  });

  test('older entries go under those here, and are the first to make room', () {
    final map = LatestMap<String, int>(limit: 3)
      ..keep('b', 9)
      ..keep('d', 9)
      ..addOlder({'a': 1, 'b': 1, 'c': 1}.entries);
    expect(kept(map), ['c1', 'b9', 'd9']);
  });
}
