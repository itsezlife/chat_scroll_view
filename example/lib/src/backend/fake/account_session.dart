import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/self_user.dart';

/// The session on the in-process server, whose one user is signed in from the
/// start: what a device keeps of a sign-in, so nothing here is asked for.
final class AccountSession$Fake implements AccountSession {
  /// The session of [user] on [account].
  const AccountSession$Fake({required this.account, required this.user});

  @override
  final String account;

  @override
  final SelfUser user;

  @override
  Future<SelfUser?> storedUser() async => null;

  @override
  Future<SelfUser> signIn() async => user;
}
