/// The record behind the stores that answer from memory and write behind.
///
/// **Seam:** `WriteBehindRecord` over a key-value store in memory.
library;

import 'dart:async';

import 'dart:convert';

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  late FakeKeyValueStore storage;
  late RecordingDiagnostics events;
  setUp(() {
    storage = FakeKeyValueStore();
    events = RecordingDiagnostics.install();
  });

  Future<void> put(String text, {int version = 1}) =>
      storage.write('names', 'all', StoredValue(text, version: version));

  String? stored() => storage.entries['names:all']?.value;

  test('a change before the read is written with what was kept', () async {
    await put('["old"]');
    final names = _Names();
    unawaited(names.add('new'));
    await names.record.load(storage);
    expect(names.all, ['old', 'new']);
    expect(stored(), '["old","new"]');
  });

  test('a read alone writes nothing', () async {
    await put('["old"]');
    final before = storage.writeCount;
    await _Names().record.load(storage);
    expect(storage.writeCount, before);
  });

  test('changes in one go are one write, and its future is done once it is '
      'written', () async {
    final names = _Names();
    await names.record.load(storage);
    unawaited(names.add('a'));
    unawaited(names.add('b'));
    expect(storage.writeCount, 0);
    await names.add('c');
    expect(storage.writeCount, 1);
    expect(stored(), '["a","b","c"]');
  });

  test('a write that failed is told, and made up for by the next', () async {
    final names = _Names();
    await names.record.load(storage);
    final failure = storage.failure = Exception('full');
    await names.add('a');
    expect(
      events.events.single,
      isChatEvent(
        level: ChatEventLevel.warning,
        op: WriteBehindRecordOp.writeFailed,
        fields: {'namespace': 'names', 'key': 'all'},
        error: failure,
      ),
    );
    expect(events.events.single.stackTrace, isNotNull);
    storage.failure = null;
    await names.add('b');
    expect(stored(), '["a","b"]');
  });

  test('a storage that could not be read loses nothing it holds: it is read '
      'before the next write', () async {
    await put('["old"]');
    storage.failure = Exception('busy');
    final names = _Names();
    await names.record.load(storage);
    expect(events.whereOp(WriteBehindRecordOp.readFailed), hasLength(1));
    storage.failure = null;
    await names.add('new');
    expect(names.all, ['old', 'new']);
    expect(stored(), '["old","new"]');
  });

  test('a record that does not decode is told without its text, and is as '
      'none', () async {
    await put('["a secret');
    final names = _Names();
    await names.record.load(storage);
    expect(names.all, isEmpty);
    final event = events.whereOp(WriteBehindRecordOp.decodeFailed).single;
    expect('${event.error}', isNot(contains('secret')));
    await names.add('a');
    expect(stored(), '["a"]');
  });

  test('a record of another version is as none', () async {
    await put('["old"]', version: 7);
    final names = _Names();
    await names.record.load(storage);
    expect(names.all, isEmpty);
    expect(events.events, isEmpty);
  });

  test("another owner's record is removed", () async {
    await put('["theirs"]');
    final names = _Names(isOurs: (kept) => !kept.contains('theirs'));
    await names.record.load(storage);
    expect(names.all, isEmpty);
    expect(stored(), isNull);
  });

  test("the errors of a record of the user's words are told by their type "
      'alone', () async {
    storage.failure = Exception('could not write "a secret"');
    await _Names(holdsUserText: true).record.load(storage);
    expect('${events.events.single.error}', isNot(contains('secret')));
  });
}

final class _Names {
  _Names({bool Function(List<String>)? isOurs, bool holdsUserText = false}) {
    record = WriteBehindRecord(
      namespace: 'names',
      key: 'all',
      version: 1,
      codec: const _NamesCodec(),
      current: () => all,
      merge: (kept) => all.insertAll(0, kept),
      isOurs: isOurs,
      holdsUserText: holdsUserText,
    );
  }

  late final WriteBehindRecord<List<String>> record;
  final List<String> all = [];

  Future<void> add(String name) {
    all.add(name);
    return record.changed();
  }
}

final class _NamesCodec extends Codec<List<String>, String> {
  const _NamesCodec();

  @override
  Converter<List<String>, String> get encoder => const _Encoder();

  @override
  Converter<String, List<String>> get decoder => const _Decoder();
}

final class _Encoder extends Converter<List<String>, String> {
  const _Encoder();

  @override
  String convert(List<String> input) => jsonEncode(input);
}

final class _Decoder extends Converter<String, List<String>> {
  const _Decoder();

  @override
  List<String> convert(String input) => [
    for (final name in jsonDecode(input) as List<Object?>) '$name',
  ];
}
