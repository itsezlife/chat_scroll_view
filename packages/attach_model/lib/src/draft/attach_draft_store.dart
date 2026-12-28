import 'package:attach_model/src/draft/attach_draft.dart';
import 'package:attach_model/src/draft/attach_draft_codec.dart';
import 'package:attach_model/src/draft/attach_draft_op.dart';
import 'package:attach_model/src/draft/draft_files.dart';
import 'package:attach_model/src/item/attach_item.dart';
import 'package:attach_model/src/store/send_option_store.dart';
import 'package:content_model/content_model.dart';

/// The attach drafts of the chats, kept across restarts: one record per
/// chat in the host's [KeyValueStore], and the files of the edits beside it
/// in the host's [DraftFiles].
///
/// A chat key is a key-value name (letters, digits, `_`, `.`, `-`) and must
/// stay stable across launches.
///
/// ## Long recipes
///
/// A key-value store is one file or one quota for the whole app, rewritten
/// by any change, and a long drawing's recipe is hundreds of kilobytes. A
/// recipe over [inlineRecipeLimit] therefore goes to a file of its own,
/// written once while it stays the same; the record keeps the name.
///
/// ## Files
///
/// The store lets a file go when the draft that named it is written without
/// it: the edits were cleared or replaced, the item was removed, the draft
/// was discarded. The record is written first and the files deleted after,
/// so a crash in between leaves a file no draft names, never a draft that
/// names a file that is gone. Such leftovers are the host's to sweep at
/// start, by [filesOf]. A sent draft is [handOver]'s: its rendered files are
/// still to be uploaded.
///
/// ## Order
///
/// Calls run one after another, so a [read] sees every [write] made before
/// it. A call that fails leaves the stored draft as it was and does not stop
/// the next.
///
/// ## A record that cannot be read
///
/// One of another [version] or with damage is not "no draft": what it names
/// is not known. Every call on it fails with a [FormatException], a [write]
/// too, so neither it nor its files are lost to a sweep or to the next pick.
/// Only a [discard] ends it, and leaves its files to the sweep.
final class AttachDraftStore {
  /// A store over [storage] and [files].
  AttachDraftStore(
    KeyValueStore storage, {
    required DraftFiles files,
    this.inlineRecipeLimit = defaultInlineRecipeLimit,
  }) : _storage = storage,
       _files = files;

  /// The key-value namespace of every record, the package's own; a record's
  /// key is `draft.` and the chat key.
  static const String namespace = SendOptionStore.namespace;

  /// The schema version of a record; one of another version is not
  /// read.
  static const int version = 1;

  /// [inlineRecipeLimit] when the host sets none: crops, adjustments and
  /// texts fit in it, a drawing of some length does not.
  static const int defaultInlineRecipeLimit = 16 * 1024;

  static const _codec = AttachDraftCodec();

  final KeyValueStore _storage;
  final DraftFiles _files;

  /// The longest recipe a record holds itself, in bytes.
  final int inlineRecipeLimit;

  // What this process knows is stored, by chat key, so a write neither reads
  // the record again nor rewrites a recipe file that did not change.
  final Map<String, _Kept> _$kept = {};

  Future<void> _$tail = Future.value();

  /// The draft kept for [chatKey], or null when there is none.
  ///
  /// An item whose recipe file is gone comes back without its edits, and is
  /// given to [onEditsLost]: a result is applied whole or not at all.
  Future<AttachDraft?> read(
    String chatKey, {
    void Function(AttachItem item)? onEditsLost,
  }) => _inOrder(() async {
    final record = await _record(chatKey);
    if (record == null) return null;
    final recipes = <AttachItemId, _RecipeFile>{};
    final items = <AttachItem>[];
    for (final item in record.draft.items) {
      final file = record.recipeFiles[item.id];
      final edits = item.edits;
      if (file == null || edits == null) {
        items.add(item);
        continue;
      }
      final recipe = await _files.read(file);
      if (recipe == null) {
        _report(chatKey, AttachDraftOp.recipeMissing);
        onEditsLost?.call(item);
        items.add(item.withoutEdits());
        continue;
      }
      final whole = ItemEdits(
        recipe: recipe,
        settings: edits.settings,
        files: edits.files,
        overlay: edits.overlay,
        motion: edits.motion,
      );
      recipes[item.id] = (file: file, edits: whole);
      items.add(item.copyWith(edits: whole));
    }
    _$kept[chatKey] = (files: record.files, recipes: recipes);
    return AttachDraft(items: items, caption: record.draft.caption);
  });

  /// Keeps [draft] for [chatKey] in place of the one before, and deletes the
  /// files only that one named. An empty draft is a [discard].
  Future<void> write(String chatKey, AttachDraft draft) => draft.isEmpty
      ? discard(chatKey)
      : _inOrder(() async {
          final before = await _keptOf(chatKey);
          final recipes = <AttachItemId, _RecipeFile>{};
          final written = <EditFile>{};
          final AttachDraftRecord record;
          try {
            for (final item in draft.items) {
              final edits = item.edits;
              if (edits == null || edits.recipe.length <= inlineRecipeLimit) {
                continue;
              }
              final known = before.recipes[item.id];
              if (known != null && known.edits.hasRecipeOf(edits)) {
                recipes[item.id] = known;
                continue;
              }
              final file = await _files.write(edits.recipe);
              written.add(file);
              recipes[item.id] = (file: file, edits: edits);
            }
            record = AttachDraftRecord(
              draft,
              recipeFiles: {
                for (final MapEntry(:key, :value) in recipes.entries)
                  key: value.file,
              },
            );
            await _storage.write(
              namespace,
              _keyOf(chatKey),
              StoredValue(_codec.encode(record), version: version),
            );
          } on Object {
            await _release(chatKey, written);
            rethrow;
          }
          _$kept[chatKey] = (files: record.files, recipes: recipes);
          await _release(chatKey, before.files.difference(record.files));
        });

  /// Drops the draft of [chatKey] and deletes every file it named.
  Future<void> discard(String chatKey) => _inOrder(() async {
    var files = const <EditFile>{};
    try {
      files = (await _keptOf(chatKey)).files;
    } on FormatException {
      // Told by then; what it named is the sweep's.
    }
    await _remove(chatKey);
    await _release(chatKey, files);
  });

  /// Drops the draft of [chatKey] because it was sent, and returns the files
  /// its results own: they are the caller's now, to delete once uploaded.
  ///
  /// The store's own recipe files are deleted. Until the returned files are
  /// uploaded no draft names them, so a sweep has to spare what the sends in
  /// flight still read.
  Future<Set<EditFile>> handOver(String chatKey) => _inOrder(() async {
    final before = await _record(chatKey);
    if (before == null) return const {};
    final own = before.recipeFiles.values.toSet();
    await _remove(chatKey);
    await _release(chatKey, own);
    return before.files.difference(own);
  });

  /// Every file the stored draft of [chatKey] names, the store's own recipe
  /// files among them: what a sweep of the directory keeps.
  Future<Set<EditFile>> filesOf(String chatKey) =>
      _inOrder(() async => {...(await _keptOf(chatKey)).files});

  /// The paths of the files the items of the stored draft of [chatKey] were
  /// picked as; null when there is no draft.
  Future<Set<String>?> pathsOf(String chatKey) => _inOrder(
    () async => switch (await _record(chatKey)) {
      final record? => {
        for (final item in record.draft.items)
          if (item.source case AttachSource$File(:final path)) path,
      },
      null => null,
    },
  );

  // --- Machinery ---

  static String _keyOf(String chatKey) => 'draft.$chatKey';

  Future<T> _inOrder<T>(Future<T> Function() call) {
    final result = _$tail.then((_) => call());
    // The caller hears a failure from its own future; the queue goes on.
    _$tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<_Kept> _keptOf(String chatKey) async {
    if (_$kept[chatKey] case final kept?) return kept;
    final record = await _record(chatKey);
    return (
      files: record?.files ?? const <EditFile>{},
      recipes: const <AttachItemId, _RecipeFile>{},
    );
  }

  Future<AttachDraftRecord?> _record(String chatKey) async {
    final stored = await _storage.read(namespace, _keyOf(chatKey));
    if (stored == null) return null;
    try {
      if (stored.version != version) {
        throw FormatException('version ${stored.version}');
      }
      return _codec.decode(stored.value);
    } on FormatException catch (error) {
      _report(
        chatKey,
        AttachDraftOp.draftDecodeFailed,
        fields: () => {'reason': error.message},
      );
      rethrow;
    }
  }

  Future<void> _remove(String chatKey) async {
    await _storage.remove(namespace, _keyOf(chatKey));
    _$kept.remove(chatKey);
  }

  // The draft is already kept without them, so a file that stays behind is a
  // leftover for the sweep and no failure of the call.
  Future<void> _release(String chatKey, Set<EditFile> files) async {
    for (final file in files) {
      try {
        await _files.delete(file);
      } on Object catch (error, stackTrace) {
        _report(
          chatKey,
          AttachDraftOp.fileNotReleased,
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  static void _report(
    String chatKey,
    AttachDraftOp op, {
    Map<String, Object> Function()? fields,
    Object? error,
    StackTrace? stackTrace,
  }) => ChatDiagnostics.current.emit(
    ChatEventLevel.warning,
    ChatEventCategory.attach,
    op,
    correlation: ChatCorrelation(chatId: chatKey),
    fields: fields,
    error: error,
    stackTrace: stackTrace,
  );
}

/// A recipe file and the edits whose recipe it holds.
typedef _RecipeFile = ({EditFile file, ItemEdits edits});

/// What a stored draft names: every file, and its recipe files by item.
typedef _Kept = ({Set<EditFile> files, Map<AttachItemId, _RecipeFile> recipes});
