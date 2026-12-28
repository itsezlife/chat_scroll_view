import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show rootBundle;

/// The content library of a `BackendServer$Fake`: what the functions of the
/// migration `20261226000000_content_library.sql` answer, key for key, and
/// the files of Storage's bucket `library`.
///
/// Empty until filled, as a project migrated and not seeded is.
final class BackendLibrary$Fake {
  /// The packs there are, all of them the signed-in user's, in order.
  List<Pack> packs = const [];

  /// Every piece of content; its [BundledItem.assetPath] is its path in the
  /// bucket, and a file is there when the app bundle has it.
  List<BundledItem> items = const [];

  /// The reactions there are, in order.
  List<Reaction> reactions = const [];

  /// Whether the project has the migration: without it no function is found
  /// and there is no bucket.
  bool deployed = true;

  /// How long an answer takes.
  Duration latency = Duration.zero;

  /// Whether Storage answers a range; without it the whole file comes.
  bool servesRanges = true;

  /// The files put in the bucket by a test, by path.
  final Map<String, Uint8List> files = {};

  /// The functions of the library.
  static const Set<String> functions = {
    'get_installed_packs',
    'get_pack',
    'get_pack_contents',
    'search_content',
    'describe_content',
    'get_content_file',
    'get_available_reactions',
  };

  /// What [function] answers.
  Future<Object?> answer(String function, Map<String, Object?> params) async {
    if (!deployed) {
      throw BackendFailure.busy(
        'PGRST202: Could not find the function public.$function',
      );
    }
    final limit = params['p_limit'] as int?;
    final cursor = params['p_cursor'] as String?;
    switch (function) {
      case 'get_installed_packs':
        final (page, next) = _page(packs, limit!, cursor);
        return <String, dynamic>{
          'packs': [
            for (final pack in page)
              <String, dynamic>{'id': pack.id.value, 'title': pack.title},
          ],
          'next_cursor': next,
        };
      case 'get_pack':
        final pack = _packOf(params['p_pack_id']! as String);
        return pack == null
            ? null
            : <String, dynamic>{
                'id': pack.id.value,
                'kind': pack.kind.value,
                'title': pack.title,
                'cover': pack.cover?.encoded,
                'official': pack.official,
                'items': [for (final item in pack.items) itemOf(item)],
              };
      case 'get_pack_contents':
        return _contentPage(
          _packOf(params['p_pack_id']! as String)?.items ?? const [],
          limit!,
          cursor,
        );
      case 'search_content':
        final query = (params['p_query']! as String).trim().toLowerCase();
        return _contentPage(
          [
            for (final BundledItem(:descriptor) in items)
              if (descriptor.emoji == query ||
                  (descriptor.spokenName?.toLowerCase().contains(query) ??
                      false))
                descriptor,
          ],
          limit!,
          cursor,
        );
      case 'describe_content':
        final keys = params['p_keys']! as List<String>;
        return [
          for (final item in items)
            if (keys.contains(item.key.encoded)) itemOf(item.descriptor),
        ];
      case 'get_content_file':
        for (final item in items) {
          if (item.key.encoded != params['p_key']) continue;
          final file = await _read(item.assetPath);
          return file == null
              ? null
              : <String, dynamic>{
                  'path': item.assetPath,
                  'byte_size': file.length,
                };
        }
        return null;
      case 'get_available_reactions':
        return [for (final reaction in reactions) reaction.key.encoded];
      case _:
        throw StateError('$function is not of the library');
    }
  }

  /// The bytes of the bucket's file at [path].
  Future<Uint8List> download(String path, int start, int? end) async {
    final file = deployed ? await _read(path) : null;
    if (file == null) throw const BackendFailure.refused('not_found');
    return servesRanges
        ? file.sublist(start, math.min(end ?? file.length, file.length))
        : file;
  }

  Future<Uint8List?> _read(String path) async {
    if (files[path] case final file?) return file;
    try {
      final data = await rootBundle.load(path);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      // How a bundle reports a file it lacks; it offers no way to ask first.
      // ignore: avoid_catching_errors
    } on FlutterError {
      return null;
    }
  }

  Pack? _packOf(String id) {
    for (final pack in packs) {
      if (pack.id.value == id) return pack;
    }
    return null;
  }

  static Map<String, dynamic> _contentPage(
    List<ContentDescriptor> all,
    int limit,
    String? cursor,
  ) {
    final (page, next) = _page(all, limit, cursor);
    return {
      'items': [for (final item in page) itemOf(item)],
      'next_cursor': next,
    };
  }

  // A cursor is the place of the last one given.
  static (List<T>, String?) _page<T>(List<T> all, int limit, String? cursor) {
    final start = cursor == null ? 0 : int.parse(cursor) + 1;
    final end = start + limit;
    return (
      all.skip(start).take(limit).toList(),
      end < all.length ? '${end - 1}' : null,
    );
  }

  /// [item] as `content_item_json` writes it.
  static Map<String, dynamic> itemOf(ContentDescriptor item) => {
    'key': item.key.encoded,
    'semantic_kind': item.semanticKind.value,
    'media_form': item.mediaForm.value,
    'animated': item.animated,
    'tintable': item.tintable,
    'locked': item.locked,
    'streamable': item.streamable,
    'width': item.size?.width,
    'height': item.size?.height,
    'byte_size': item.byteSize,
    'duration_ms': item.duration?.inMilliseconds,
    'preview': switch (item.preview) {
      ContentPreview$Outline(:final pathData, :final viewBox) =>
        <String, dynamic>{
          'outline': pathData,
          'width': viewBox.width,
          'height': viewBox.height,
        },
      _ => null,
    },
    'spoken_name': item.spokenName,
    'shortcode': item.shortcode,
    'pack_id': item.pack?.value,
    'file_name': item.fileName,
    'mime_type': item.mimeType,
    'emoji': item.emoji,
  };
}
