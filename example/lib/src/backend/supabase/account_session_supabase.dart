import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_ids.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:content_model/content_model.dart' show UserId;

/// The device's user on the backend at [url]: the stored session, or the
/// join that makes one.
///
/// Ticket 13 gives it the user's name.
final class AccountSession$Supabase implements AccountSession {
  /// The user of [session].
  const AccountSession$Supabase(this._session, {required this.url});

  final BackendSession _session;

  /// The backend's address: the account cache of another one is not this
  /// one's.
  final String url;

  @override
  String get account => 'backend:$url';

  @override
  UserId? get user => _idOf(_session.knownUserId);

  @override
  Future<UserId?> storedUser() async => _idOf(await _session.storedUserId());

  @override
  Future<UserId> signIn() async => BackendIds.userOf(await _session.userId());

  static UserId? _idOf(int? id) => switch (id) {
    final id? => BackendIds.userOf(id),
    null => null,
  };
}
