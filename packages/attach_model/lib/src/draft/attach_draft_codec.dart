import 'dart:convert';

import 'package:attach_model/src/draft/attach_draft.dart';
import 'package:attach_model/src/item/attach_item.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// A draft as its record holds it: some recipes in files of their own.
@immutable
final class AttachDraftRecord {
  /// The record of [draft], with the recipes of [recipeFiles] outside it.
  const AttachDraftRecord(this.draft, {this.recipeFiles = const {}});

  /// The draft. Read back from a record, an item named by [recipeFiles] has
  /// edits with an empty recipe, until the store fills it from the file.
  final AttachDraft draft;

  /// Where the recipes kept outside the record are, by item.
  final Map<AttachItemId, EditFile> recipeFiles;

  /// Every file the record names.
  Set<EditFile> get files => {
    ...recipeFiles.values,
    for (final item in draft.items) ...?item.edits?.files,
  };
}

/// [AttachDraftRecord] ↔ the JSON text of an attach draft's record.
///
/// ## Format
///
/// Keys whose value is absent, false or empty are left out, except where
/// noted.
///
/// | Object | Keys |
/// |---|---|
/// | the draft | `items` (always); `caption` |
/// | an item | `id`, `source`, `kind` (always); `facts`, `spoiler`, `timer`, `caption`, `edits`, `derived` |
/// | `source` | `type` (`library`, `file`, `blob`, `captured`, `pasted`), `value` |
/// | `facts` | `byteSize`, `width` and `height`, `durationUs`, `mimeType`, `name`, `modifiedUs`, `modifiedUtc` |
/// | `edits` | `recipe` or `recipeFile` (one of them always), `settings`, `files`, `overlay`, `motion` |
/// | `derived` | `localKey`, `thumbnailKey`, `coverKey`, `kind`, `width` and `height`, `durationUs`, `byteSize`, `muted`, `animated` |
///
/// - `recipe`, `settings` and `motion` are the editor's bytes in base64, never
///   looked into. `recipeFile` names the file that holds the recipe instead.
/// - `timer` is `once` or the microseconds after opening; every key ending in
///   `Us` is microseconds too.
/// - A caption is `RichText.toJson`'s form, a kind its enum name, a file its
///   plain name.
///
/// ## Decoding
///
/// All or nothing. A missing required key, a value of the wrong type or out
/// of range, an unknown kind or source and a file name with a path in it each
/// throw a [FormatException] whose message names the field and never holds
/// its value. The record's version is the key-value store's, so an unknown
/// key is not a newer format; it is ignored.
final class AttachDraftCodec extends Codec<AttachDraftRecord, String> {
  /// The codec.
  const AttachDraftCodec();

  @override
  Converter<AttachDraftRecord, String> get encoder => const _Encoder();

  @override
  Converter<String, AttachDraftRecord> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String items = 'items';
  static const String caption = 'caption';

  // An item.
  static const String id = 'id';
  static const String source = 'source';
  static const String kind = 'kind';
  static const String facts = 'facts';
  static const String spoiler = 'spoiler';
  static const String timer = 'timer';
  static const String edits = 'edits';
  static const String derived = 'derived';

  // A source.
  static const String type = 'type';
  static const String value = 'value';

  // Facts and the derived output.
  static const String byteSize = 'byteSize';
  static const String width = 'width';
  static const String height = 'height';
  static const String durationUs = 'durationUs';
  static const String mimeType = 'mimeType';
  static const String name = 'name';
  static const String modifiedUs = 'modifiedUs';
  static const String modifiedUtc = 'modifiedUtc';
  static const String localKey = 'localKey';
  static const String thumbnailKey = 'thumbnailKey';
  static const String coverKey = 'coverKey';
  static const String muted = 'muted';
  static const String animated = 'animated';

  // Edits.
  static const String recipe = 'recipe';
  static const String recipeFile = 'recipeFile';
  static const String settings = 'settings';
  static const String files = 'files';
  static const String overlay = 'overlay';
  static const String motion = 'motion';
}

/// The `type` names of a source.
abstract final class _Source {
  static const String library = 'library';
  static const String file = 'file';
  static const String blob = 'blob';
  static const String captured = 'captured';
  static const String pasted = 'pasted';
}

/// The last moment a [DateTime] holds, either side of the epoch.
const int _maxEpochUs = 8640000000000000000;

/// The `timer` of an item seen once.
const String _once = 'once';

final class _Encoder extends Converter<AttachDraftRecord, String> {
  const _Encoder();

  @override
  String convert(AttachDraftRecord input) => jsonEncode({
    _Key.items: [
      for (final item in input.draft.items)
        _item(item, input.recipeFiles[item.id]),
    ],
    if (!input.draft.caption.isEmpty)
      _Key.caption: input.draft.caption.toJson(),
  });

  static Map<String, Object?> _item(AttachItem item, EditFile? recipeFile) => {
    _Key.id: item.id.value,
    _Key.source: _source(item.source),
    _Key.kind: item.kind.name,
    if (item.facts != const AttachFacts()) _Key.facts: _facts(item.facts),
    if (item.spoiler) _Key.spoiler: true,
    _Key.timer: ?switch (item.timer) {
      null => null,
      AttachTimer(:final after?) => after.inMicroseconds,
      AttachTimer() => _once,
    },
    _Key.caption: ?item.caption?.toJson(),
    if (item.edits case final edits?) _Key.edits: _edits(edits, recipeFile),
    if (item.derived case final derived?) _Key.derived: _derived(derived),
  };

  static Map<String, Object?> _source(AttachSource source) {
    final (type, value) = switch (source) {
      AttachSource$Library(:final assetId) => (_Source.library, assetId),
      AttachSource$File(:final path) => (_Source.file, path),
      AttachSource$Blob(:final handle) => (_Source.blob, handle),
      AttachSource$Captured(:final localKey) => (_Source.captured, localKey),
      AttachSource$Pasted(:final localKey) => (_Source.pasted, localKey),
    };
    return {_Key.type: type, _Key.value: value};
  }

  static Map<String, Object?> _facts(AttachFacts facts) => {
    _Key.byteSize: ?facts.byteSize,
    ..._dimensions(facts.dimensions),
    _Key.durationUs: ?facts.duration?.inMicroseconds,
    _Key.mimeType: ?facts.mimeType,
    _Key.name: ?facts.name,
    if (facts.modified case final modified?) ...{
      _Key.modifiedUs: modified.microsecondsSinceEpoch,
      if (modified.isUtc) _Key.modifiedUtc: true,
    },
  };

  static Map<String, Object?> _dimensions(AttachDimensions? dimensions) => {
    _Key.width: ?dimensions?.width,
    _Key.height: ?dimensions?.height,
  };

  static Map<String, Object?> _edits(ItemEdits edits, EditFile? recipeFile) => {
    if (recipeFile != null)
      _Key.recipeFile: recipeFile.name
    else
      _Key.recipe: base64Encode(edits.recipe),
    if (edits.settings case final settings?)
      _Key.settings: base64Encode(settings),
    if (edits.files.isNotEmpty)
      _Key.files: [for (final file in edits.files) file.name],
    _Key.overlay: ?edits.overlay?.name,
    if (edits.motion case final motion?) _Key.motion: base64Encode(motion),
  };

  static Map<String, Object?> _derived(DerivedOutput derived) => {
    _Key.localKey: ?derived.localKey,
    _Key.thumbnailKey: ?derived.thumbnailKey,
    _Key.coverKey: ?derived.coverKey,
    _Key.kind: ?derived.kind?.name,
    ..._dimensions(derived.dimensions),
    _Key.durationUs: ?derived.duration?.inMicroseconds,
    _Key.byteSize: ?derived.byteSize,
    if (derived.muted) _Key.muted: true,
    if (derived.animated) _Key.animated: true,
  };
}

final class _Decoder extends Converter<String, AttachDraftRecord> {
  const _Decoder();

  @override
  AttachDraftRecord convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException {
      // The parser's own message quotes the text, which is the user's.
      throw const FormatException('An attach draft is not JSON');
    }
    if (json is! Map<String, Object?>) {
      throw const FormatException('An attach draft is not an object');
    }
    final recipeFiles = <AttachItemId, EditFile>{};
    return AttachDraftRecord(
      AttachDraft(
        items: [
          for (final item in _list(json, _Key.items) ?? _missing(_Key.items))
            _item(item, recipeFiles),
        ],
        caption: _caption(json) ?? RichText.empty,
      ),
      recipeFiles: recipeFiles,
    );
  }

  static AttachItem _item(
    Object? json,
    Map<AttachItemId, EditFile> recipeFiles,
  ) {
    if (json is! Map<String, Object?>) _bad(_Key.items);
    final id = AttachItemId(_need(_string(json, _Key.id), _Key.id));
    return AttachItem(
      id: id,
      source: _source(_need(_map(json, _Key.source), _Key.source)),
      kind: _need(_kind(json), _Key.kind),
      facts: switch (_map(json, _Key.facts)) {
        final facts? => _facts(facts),
        null => const AttachFacts(),
      },
      spoiler: _bool(json, _Key.spoiler),
      timer: switch (json[_Key.timer]) {
        null => null,
        _once => const AttachTimer.once(),
        final int us when us >= 0 => AttachTimer.after(
          Duration(microseconds: us),
        ),
        _ => _bad(_Key.timer),
      },
      caption: _caption(json),
      edits: switch (_map(json, _Key.edits)) {
        final edits? => _edits(edits, id, recipeFiles),
        null => null,
      },
      derived: switch (_map(json, _Key.derived)) {
        final derived? => DerivedOutput(
          localKey: _string(derived, _Key.localKey),
          thumbnailKey: _string(derived, _Key.thumbnailKey),
          coverKey: _string(derived, _Key.coverKey),
          kind: _kind(derived),
          dimensions: _dimensions(derived),
          duration: _duration(derived),
          byteSize: _count(derived, _Key.byteSize),
          muted: _bool(derived, _Key.muted),
          animated: _bool(derived, _Key.animated),
        ),
        null => null,
      },
    );
  }

  static AttachSource _source(Map<String, Object?> json) {
    final value = _need(_string(json, _Key.value), _Key.value);
    return switch (json[_Key.type]) {
      _Source.library => AttachSource.library(value),
      _Source.file => AttachSource.file(value),
      _Source.blob => AttachSource.blob(value),
      _Source.captured => AttachSource.captured(value),
      _Source.pasted => AttachSource.pasted(value),
      _ => _bad(_Key.type),
    };
  }

  static AttachFacts _facts(Map<String, Object?> json) => AttachFacts(
    byteSize: _count(json, _Key.byteSize),
    dimensions: _dimensions(json),
    duration: _duration(json),
    mimeType: _string(json, _Key.mimeType),
    name: _string(json, _Key.name),
    modified: switch (json[_Key.modifiedUs]) {
      null => null,
      final int us when us.abs() <= _maxEpochUs =>
        DateTime.fromMicrosecondsSinceEpoch(
          us,
          isUtc: _bool(json, _Key.modifiedUtc),
        ),
      _ => _bad(_Key.modifiedUs),
    },
  );

  static ItemEdits _edits(
    Map<String, Object?> json,
    AttachItemId id,
    Map<AttachItemId, EditFile> recipeFiles,
  ) {
    final recipe = _bytes(json, _Key.recipe);
    if (_string(json, _Key.recipeFile) case final name?) {
      recipeFiles[id] = _file(name, _Key.recipeFile);
    } else if (recipe == null) {
      _missing(_Key.recipe);
    }
    return ItemEdits(
      recipe: recipe ?? const [],
      settings: _bytes(json, _Key.settings),
      files: [
        for (final name in _list(json, _Key.files) ?? const <Object?>[])
          _file(name, _Key.files),
      ],
      overlay: switch (json[_Key.overlay]) {
        final name? => _file(name, _Key.overlay),
        null => null,
      },
      motion: _bytes(json, _Key.motion),
    );
  }

  static EditFile _file(Object? name, String field) =>
      name is String && EditFile.isValid(name) ? EditFile(name) : _bad(field);

  static AttachDimensions? _dimensions(Map<String, Object?> json) =>
      switch ((_count(json, _Key.width), _count(json, _Key.height))) {
        (final width?, final height?) => AttachDimensions(width, height),
        (null, null) => null,
        (null, _) => _missing(_Key.width),
        (_, null) => _missing(_Key.height),
      };

  static Duration? _duration(Map<String, Object?> json) =>
      switch (_count(json, _Key.durationUs)) {
        final us? => Duration(microseconds: us),
        null => null,
      };

  static AttachKind? _kind(Map<String, Object?> json) =>
      switch (_string(json, _Key.kind)) {
        final name? => AttachKind.values.asNameMap()[name] ?? _bad(_Key.kind),
        null => null,
      };

  static RichText? _caption(Map<String, Object?> json) =>
      switch (json[_Key.caption]) {
        null => null,
        final caption => _guard(_Key.caption, () => RichText.fromJson(caption)),
      };

  static List<int>? _bytes(Map<String, Object?> json, String field) =>
      switch (_string(json, field)) {
        final text? => _guard(field, () => base64Decode(text)),
        null => null,
      };

  static String? _string(Map<String, Object?> json, String field) =>
      switch (json[field]) {
        null => null,
        final String text => text,
        _ => _bad(field),
      };

  static int? _count(Map<String, Object?> json, String field) =>
      switch (json[field]) {
        null => null,
        final int value when value >= 0 => value,
        _ => _bad(field),
      };

  static bool _bool(Map<String, Object?> json, String field) =>
      switch (json[field]) {
        null => false,
        final bool value => value,
        _ => _bad(field),
      };

  static Map<String, Object?>? _map(Map<String, Object?> json, String field) =>
      switch (json[field]) {
        null => null,
        final Map<String, Object?> map => map,
        _ => _bad(field),
      };

  static List<Object?>? _list(Map<String, Object?> json, String field) =>
      switch (json[field]) {
        null => null,
        final List<Object?> list => list,
        _ => _bad(field),
      };

  static T _need<T extends Object>(T? value, String field) =>
      value ?? _missing(field);

  /// [read] with its own failure replaced by one that names [field]: a
  /// parser's message quotes the input.
  static T _guard<T>(String field, T Function() read) {
    try {
      return read();
    } on FormatException {
      _bad(field);
    }
  }

  static Never _missing(String field) =>
      throw FormatException('Attach draft field "$field" is missing');

  static Never _bad(String field) =>
      throw FormatException('Attach draft field "$field" is not valid');
}
