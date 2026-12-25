import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue;

/// The device's user on the demo backend: an anonymous Auth session bound
/// once to a demo user (`join_demo`), and that user's id.
///
/// The first [userId] signs in anonymously (the client keeps the session
/// from then on) and joins as the seeded demo user [asUser], so this
/// device acts as the same user the backend's chat functions send as; when
/// another device holds that user already, it joins as a new guest user.
/// The id is stored ([store]), so a later launch with its session still
/// signed in needs no request, offline too. A session lost (signed out,
/// the app's data cleared) signs in and joins again.
///
/// Single flight: callers during a join share it; a failed join is asked
/// again by the next caller.
final class BackendSession {
  /// The session of [client], its user kept in [store].
  BackendSession({
    required BackendClient client,
    required KeyValueStore store,
    this.asUser = 1,
  }) : _client = client,
       _store = store;

  final BackendClient _client;
  final KeyValueStore _store;

  /// The seeded demo user a device joins as when it is free.
  final int asUser;

  static const String _namespace = 'backend_session';
  static const String _key = 'user_id';
  static const int _version = 1;

  int? _$userId;
  Future<int>? _$joining;

  /// The user id once known this run, without asking.
  int? get knownUserId => _$userId;

  /// The device's demo user id: signs in and joins when it must. Throws
  /// [BackendFailure$Unreachable] offline without a stored user,
  /// [BackendFailure$Refused] when the backend will not join it.
  Future<int> userId() {
    if (_$userId case final id? when _client.signedIn) {
      return Future.value(id);
    }
    return _$joining ??= _join().whenComplete(() => _$joining = null);
  }

  Future<int> _join() async {
    if (_client.signedIn) {
      if (await _stored() case final id?) return _$userId = id;
    } else {
      await _client.signInAnonymously();
    }
    final BackendJoinDto joined;
    try {
      joined = await _client.join(asUser: asUser);
    } on BackendFailure$Refused catch (refusal) {
      if (refusal.slug != 'user_taken') rethrow;
      return _keep(await _client.join());
    }
    return _keep(joined);
  }

  Future<int> _keep(BackendJoinDto joined) async {
    await _store.write(
      _namespace,
      _key,
      StoredValue('${joined.userId}', version: _version),
    );
    return _$userId = joined.userId;
  }

  /// The user id a join stored, without asking the server; null before
  /// the first join.
  Future<int?> storedUserId() async =>
      _$userId ??
      switch (await _store.read(_namespace, _key)) {
        StoredValue(version: _version, :final value) => int.tryParse(value),
        _ => null,
      };

  Future<int?> _stored() async => switch (await _store.read(_namespace, _key)) {
    StoredValue(version: _version, :final value) => int.tryParse(value),
    _ => null,
  };
}
