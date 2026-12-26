import 'package:content_model/content_model.dart'
    show KeyValueStore, StoredValue, SyncStore;
import 'package:meta/meta.dart';

/// Whose update log the account cache follows: a [source] (the demo
/// server, or one backend by its address) and, once known, the [user] on
/// it.
///
/// The account cache keeps one cursor, so its rows, chat list and cursor
/// belong to one log. A launch over another log (the app switched from the
/// demo chats to the backend, another backend, another user on it) would
/// ask that log for a difference from a cursor of the first: wrong updates
/// applied on top of the first log's chat list, or an answer too long that
/// keeps the first log's chats in the list. [claim] drops the whole account
/// cache first ([SyncStore.reset]); the next sync starts with no state.
@immutable
final class AccountCacheOwner {
  /// The log of [source], of [user] when known.
  const AccountCacheOwner(this.source, {this.user});

  /// The demo server's log.
  static const AccountCacheOwner demo = AccountCacheOwner('demo');

  /// Which server's log: `demo`, or `backend:<address>`.
  final String source;

  /// The user on it, or null when not known yet (a backend not joined).
  final int? user;

  static const String _namespace = 'account_cache';
  static const String _key = 'owner';
  static const int _version = 1;

  /// Whether this and [other] are the same log: the same source, and the
  /// same user unless one of them is not known (the first launch's user is
  /// not known until it joins; its cache is still that user's).
  bool sameLogAs(AccountCacheOwner other) =>
      source == other.source &&
      (user == null || other.user == null || user == other.user);

  /// Makes [owner] the account cache's owner in [keys]: drops [store]
  /// first when the cache was filled from another log, and keeps the user
  /// once known. Answers whether it dropped it.
  static Future<bool> claim(
    KeyValueStore keys,
    SyncStore store,
    AccountCacheOwner owner,
  ) async {
    final previous = switch (await keys.read(_namespace, _key)) {
      StoredValue(version: _version, :final value) => tryParse(value),
      _ => null,
    };
    final dropped = previous != null && !previous.sameLogAs(owner);
    if (dropped) await store.reset();
    await keys.write(
      _namespace,
      _key,
      StoredValue(owner.withUserOf(previous).text, version: _version),
    );
    return dropped;
  }

  /// This owner, as the user [previous] says where it is the same log and the
  /// user is not known here.
  AccountCacheOwner withUserOf(AccountCacheOwner? previous) =>
      switch (previous) {
        final previous? when user == null && sameLogAs(previous) => previous,
        _ => this,
      };

  /// The owner as a record keeps it; [tryParse] reads it back.
  String get text => '${user ?? ''}|$source';

  /// The owner [value] says ([text]); null for text that says none.
  static AccountCacheOwner? tryParse(String value) {
    final bar = value.indexOf('|');
    if (bar < 0) return null;
    return AccountCacheOwner(
      value.substring(bar + 1),
      user: int.tryParse(value.substring(0, bar)),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AccountCacheOwner &&
      other.source == source &&
      other.user == user;

  @override
  int get hashCode => Object.hash(source, user);

  @override
  String toString() => 'AccountCacheOwner($source, user $user)';
}
