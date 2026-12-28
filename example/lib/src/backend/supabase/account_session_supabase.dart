import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';
import 'package:content_model/content_model.dart' show UserId;

/// The device's user on the backend at [url]: the stored session, or the
/// join that makes one.
final class AccountSession$Supabase implements AccountSession {
  /// The user of [session].
  AccountSession$Supabase(this._session, {required this.url});

  final BackendSession _session;

  /// The user a join of an earlier run stored, once read.
  int? _$stored;

  /// The backend's address: the account cache of another one is not this
  /// one's.
  final String url;

  @override
  String get account => 'backend:$url';

  @override
  SelfUser? get user => _selfOf(_session.knownUserId ?? _$stored);

  @override
  Future<SelfUser?> storedUser() async =>
      _selfOf(_$stored = await _session.storedUserId());

  @override
  Future<SelfUser> signIn() async => _self(await _session.userId());

  /// The name a message of the user [id] shows: the backend sends none, so
  /// a name is made of the id. Never read back: a row carries its sender's
  /// id beside it.
  static String nameOf(int id) => 'user$id';

  static SelfUser _self(int id) => SelfUser(UserId(id), nameOf(id));

  static SelfUser? _selfOf(int? id) => id == null ? null : _self(id);
}
