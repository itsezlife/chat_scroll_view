import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';

/// The in-process server's one user, signed in from the start.
final class AccountSession$Fake implements AccountSession {
  /// The session of the user of [_seed].
  const AccountSession$Fake(this._seed);

  final AccountSeed _seed;

  @override
  String get account => _seed.account;

  @override
  SelfUser get user => _seed.self;

  @override
  Future<SelfUser?> storedUser() async => null;

  @override
  Future<SelfUser> signIn() async => user;
}
