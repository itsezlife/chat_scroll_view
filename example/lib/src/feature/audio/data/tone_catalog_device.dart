import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';
import 'package:collection/collection.dart' show ListEquality;
import 'package:content_model/content_model.dart';
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;
import 'package:uuid/uuid.dart';

/// The tones the user can choose from on this device: those they added, whose
/// files are kept beside the app's, and then the device's own.
///
/// | A tone | Its file | Where the list is kept |
/// | --- | --- | --- |
/// | added | in [ToneFiles] | the key-value store, for one account: another's are dropped with their files |
/// | the device's | the system's; one the app cannot read is copied when first asked for | with the system |
///
/// A tone is known by its file's name, size and length, so that a file added
/// twice is one tone and a message can tell that its audio is one already.
final class ToneCatalog$Device implements ToneCatalog {
  /// The tones [account] added, as [storage] and [files] keep them, and those
  /// of [system]. Reads nothing before it is asked.
  ToneCatalog$Device({
    required this.rules,
    required AccountCacheOwner account,
    required KeyValueStore storage,
    required ToneFiles files,
    required SystemTones system,
  }) : _account = account,
       _storage = storage,
       _files = files,
       _system = system;

  static const String _namespace = 'notice_tones';
  static const String _name = 'added';
  static const int _version = 1;
  static const Uuid _uuid = Uuid();

  /// How long an answer waits for the system's file to be copied: it is on
  /// this device, so nearly every tone is heard at the first tap on it.
  static const Duration _copying = Duration(milliseconds: 300);

  /// The key of one of the device's own tones.
  static NoticeToneId idOfSystem(SystemTone tone) =>
      NoticeToneId('system:${tone.uri}');

  /// The key [candidate] has once it is added.
  static NoticeToneId idOf(ToneCandidate candidate) => NoticeToneId(
    'added:${_uuid.v5(Namespace.url.value, '${candidate.name}/'
    '${candidate.bytes}/${candidate.length?.inMilliseconds}')}',
  );

  @override
  final ToneRules rules;

  final AccountCacheOwner _account;
  final KeyValueStore _storage;
  final ToneFiles _files;
  final SystemTones _system;

  final listen.ValueNotifier<List<NoticeTone>> _$tones = listen.ValueNotifier(
    const [],
  );

  /// Who the kept list says it is of: the user, once an earlier launch knew.
  AccountCacheOwner? _$owner;

  /// Null until read.
  List<_AddedTone>? _$added;
  List<SystemTone> _$known = const [];

  /// The files made of the system's tones, by the tone's URI.
  final Map<Uri, Future<Uri?>> _$brought = {};
  Future<void> _$changing = Future.value();
  bool _$loaded = false;
  bool _$disposed = false;

  @override
  listen.ValueListenable<List<NoticeTone>> get tones => _$tones;

  /// How the system finds the tone [id] to play it itself; null for one it
  /// cannot.
  Future<Uri?> systemUriOf(NoticeToneId id) async {
    try {
      final file = await resolve(id);
      return _systemTone(id)?.uri ??
          switch (file) {
            ToneFile$Ready(:final uri) => await _system.nameOf(uri),
            ToneFile$Pending() || ToneFile$Missing() => null,
          };
    } on Object catch (error, stackTrace) {
      l.w('The system was not given a tone: $error', stackTrace);
      return null;
    }
  }

  SystemTone? _systemTone(NoticeToneId id) {
    for (final tone in _$known) {
      if (idOfSystem(tone) == id) return tone;
    }
    return null;
  }

  @override
  Future<void> load() async {
    final (_, known) = await (_added(), _system.list()).wait;
    _$known = known;
    _$loaded = true;
    _tell();
  }

  @override
  Future<ToneFile> resolve(NoticeToneId id) async {
    if (!_$loaded) await load();
    if (_systemTone(id) case final tone?) return await _fileOfSystem(tone);
    for (final tone in await _added()) {
      if (tone.id != id) continue;
      return switch (await _files.find(tone.file)) {
        final uri? => ToneFile.ready(uri),
        null => const ToneFile.missing(),
      };
    }
    return const ToneFile.missing();
  }

  Future<ToneFile> _fileOfSystem(SystemTone tone) async {
    final file =
        tone.file ??
        await (_$brought[tone.uri] ??= _bring(
          tone,
        )).timeout(_copying, onTimeout: () => null);
    return file == null ? const ToneFile.pending() : ToneFile.ready(file);
  }

  // One that could not be read is asked for again the next time.
  Future<Uri?> _bring(SystemTone tone) async {
    Uri? file;
    try {
      file = await _system.bring(tone);
    } on Object catch (error, stackTrace) {
      l.w('A tone of the device was not read: $error', stackTrace);
    }
    if (file == null) unawaited(_$brought.remove(tone.uri));
    return file;
  }

  @override
  Future<ToneAddition> add(ToneCandidate candidate) => _change(() async {
    final added = await _added();
    final id = idOf(candidate);
    final again = added.any((tone) => tone.id == id);
    final saved = added.length - (again ? 1 : 0);
    if (rules.check(candidate, saved: saved) case final reason?) {
      return ToneAddition.refused(reason);
    }
    final dot = candidate.name.lastIndexOf('.');
    final tone = _AddedTone(
      id: id,
      title: dot > 0 ? candidate.name.substring(0, dot) : candidate.name,
      file:
          '${id.substring(id.indexOf(':') + 1)}${switch (candidate.type) {
            'audio/ogg' => '.ogg',
            'audio/mp4' => '.m4a',
            _ => '.mp3',
          }}',
    );
    await _files.keep(candidate.file, tone.file);
    if (!again) await _keep([...added, tone]);
    return ToneAddition.added(tone.shown);
  });

  @override
  Future<void> remove(NoticeToneId id) => _change(() async {
    final added = await _added();
    final gone = added.where((tone) => tone.id == id).firstOrNull;
    if (gone == null) return;
    await _keep([
      for (final tone in added)
        if (tone.id != id) tone,
    ]);
    await _files.drop(gone.file);
  });

  // One change after another: each starts from the list the last one left.
  Future<T> _change<T>(Future<T> Function() change) {
    final done = _$changing.then((_) => change());
    _$changing = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<void> _keep(List<_AddedTone> added) async {
    await _write(added);
    _$added = added;
    _tell();
  }

  Future<void> _write(List<_AddedTone> added) => _storage.write(
    _namespace,
    _name,
    StoredValue(
      jsonEncode({
        'owner': _account.withUserOf(_$owner).text,
        'tones': [
          for (final tone in added)
            {'id': tone.id, 'title': tone.title, 'file': tone.file},
        ],
      }),
      version: _version,
    ),
  );

  Future<List<_AddedTone>> _added() async => _$added ??= await _read();

  Future<List<_AddedTone>> _read() async {
    final kept = _Record.tryParse(switch (await _storage.read(
      _namespace,
      _name,
    )) {
      StoredValue(version: _version, :final value) => value,
      _ => null,
    });
    if (kept == null) return const [];
    final _Record(:owner, :tones) = kept;
    if (owner != null && owner.sameLogAs(_account)) {
      _$owner = owner;
      return tones;
    }
    // Another account's: its files go first, so that a list left behind by a
    // launch that ended here is dropped again.
    await tones.map((tone) => _files.drop(tone.file)).wait;
    await _storage.remove(_namespace, _name);
    return const [];
  }

  void _tell() {
    if (_$disposed) return;
    final next = [
      for (final tone in _$added ?? const <_AddedTone>[]) tone.shown,
      for (final tone in _$known)
        NoticeTone(
          id: idOfSystem(tone),
          title: tone.title,
          origin: NoticeToneOrigin.system,
        ),
    ];
    if (const ListEquality<NoticeTone>().equals(next, _$tones.value)) return;
    _$tones.value = List.unmodifiable(next);
  }

  /// Frees [tones].
  void dispose() {
    _$disposed = true;
    _$tones.dispose();
  }
}

/// A tone the user added.
final class _AddedTone {
  const _AddedTone({required this.id, required this.title, required this.file});

  final NoticeToneId id;
  final String title;

  /// The name of its file.
  final String file;

  NoticeTone get shown =>
      NoticeTone(id: id, title: title, origin: NoticeToneOrigin.account);
}

/// The added tones as they are stored, and whose they are.
final class _Record {
  const _Record(this.owner, this.tones);

  final AccountCacheOwner? owner;
  final List<_AddedTone> tones;

  static _Record? tryParse(String? text) {
    if (text == null) return null;
    try {
      return switch (jsonDecode(text)) {
        {'owner': final String owner, 'tones': final List<Object?> tones} =>
          _Record(AccountCacheOwner.tryParse(owner), [
            for (final tone in tones)
              if (tone case {
                'id': final String id,
                'title': final String title,
                'file': final String file,
              })
                _AddedTone(id: NoticeToneId(id), title: title, file: file),
          ]),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
