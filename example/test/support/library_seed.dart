import 'dart:convert' show jsonEncode;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';

import 'backend_library_fake.dart';

/// The bundled packs and reactions as what a Supabase project is seeded with:
/// the rows ([sql]) and the files to upload ([files]).
///
/// Made here and not by a script of `tool/`: the fixtures import Flutter,
/// which `dart run` has not.
abstract final class LibrarySeed {
  /// Where the app bundle's paths start; a file's path in the bucket is the
  /// rest.
  static const String _assets = 'assets/';

  static String _pathOf(BundledItem item) =>
      item.assetPath.substring(_assets.length);

  /// `seeds/content_library_files.tsv`: the bundle's path, the bucket's, the
  /// type.
  static String get files => [
    for (final item in BundledPacks.items)
      [
        item.assetPath,
        _pathOf(item),
        switch (item.assetPath.split('.').last) {
          'webp' => 'image/webp',
          'png' => 'image/png',
          'gif' => 'image/gif',
          'json' => 'application/json',
          'webm' => 'video/webm',
          'mp4' => 'video/mp4',
          final other => throw StateError('No type for .$other'),
        },
      ].join('\t'),
    '',
  ].join('\n');

  /// `seeds/content_library.sql`. Run again it brings the rows up to date.
  static String get sql {
    final packs = BundledPacks.packs;
    final places = <ContentKey, int>{
      for (final pack in packs)
        for (final (place, item) in pack.items.indexed) item.key: place,
    };
    final ids = packs.map((pack) => _text(pack.id.value)).join(', ');
    final reactions = BundledReactions.all.order;
    return '''
-- The demo packs and the reactions: rows of the content library.
-- Generated from the app's fixtures; do not edit
-- (test/backend/supabase/library_seed_test.dart says how).
--
-- Safe to run again. The files the items name are uploaded apart
-- (seeds/upload_content_library.sh); an item without its file is listed and
-- has none.

insert into public.content_packs (id, kind, title, cover, official, default_rank) values
${[
      for (final (rank, pack) in packs.indexed) '  (${[_text(pack.id.value), _text(pack.kind.value), _text(pack.title), _text(pack.cover?.encoded), pack.official, rank].join(', ')})',
    ].join(',\n')}
on conflict (id) do update set
  kind = excluded.kind,
  title = excluded.title,
  cover = excluded.cover,
  official = excluded.official,
  default_rank = excluded.default_rank;

-- An item a pack no longer has leaves it, and frees its place.
update public.content_items set pack_id = null, pack_position = null
where pack_id in ($ids);

insert into public.content_items (
  ${[..._columns.keys, 'pack_position', 'storage_path'].join(', ')}
) values
${[for (final item in BundledPacks.items) '  (${_row(item, places[item.key]).join(', ')})'].join(',\n')}
on conflict (key) do update set
${[
      for (final column in [..._columns.keys.skip(1), 'pack_position', 'storage_path']) '  $column = excluded.$column',
    ].join(',\n')};

-- Everyone there is already has them too; a new user is given them.
select public.give_default_packs();

-- The gone first: one of those left may take its place.
delete from public.available_reactions where reaction not in (
${[for (final reaction in reactions) '  ${_text(reaction.key.encoded)}'].join(',\n')}
);

insert into public.available_reactions (reaction, position) values
${[for (final (place, reaction) in reactions.indexed) '  (${_text(reaction.key.encoded)}, $place)'].join(',\n')}
on conflict (reaction) do update set position = excluded.position;
''';
  }

  // The columns named as the answers name them, and how each is written.
  static const Map<String, String Function(Object? value)> _columns = {
    'key': _text,
    'pack_id': _text,
    'semantic_kind': _text,
    'media_form': _text,
    'animated': _plain,
    'tintable': _plain,
    'locked': _plain,
    'streamable': _plain,
    'width': _plain,
    'height': _plain,
    'byte_size': _plain,
    'duration_ms': _plain,
    'preview': _preview,
    'spoken_name': _text,
    'shortcode': _text,
    'file_name': _text,
    'mime_type': _text,
    'emoji': _text,
  };

  static List<String> _row(BundledItem item, int? place) {
    final json = BackendLibrary$Fake.itemOf(item.descriptor);
    return [
      for (final MapEntry(key: name, value: write) in _columns.entries)
        write(json[name]),
      _plain(place),
      _text(_pathOf(item)),
    ];
  }

  static String _plain(Object? value) => '${value ?? 'null'}';

  static String _text(Object? value) =>
      value == null ? 'null' : "'${'$value'.replaceAll("'", "''")}'";

  static String _preview(Object? value) =>
      value == null ? 'null' : _text(jsonEncode(value));
}
