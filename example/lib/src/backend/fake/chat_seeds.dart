import 'package:chat_scroll_view_example/src/backend/fake/chat_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/seed_histories.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';

/// What every chat of one in-process server starts with: its seed's
/// histories, dated once and each made once.
final class ChatSeeds {
  /// The [_histories], dated [at] where the messages have no time of their
  /// own.
  ChatSeeds(this._histories, {required this.at});

  final SeedHistories _histories;

  /// When the messages that carry no time were sent. The same at every
  /// launch, so the device's copy of them stays right.
  final DateTime at;

  final Map<ChatId, Future<ChatSeed>> _$seeds = {};

  /// The seed of [chatId], made once. A read of the bundle that failed is
  /// tried again at the next call.
  Future<ChatSeed> of(ChatId chatId) => _$seeds[chatId] ??= _histories
      .of(chatId, at: at)
      .onError<Object>((error, stackTrace) {
        _$seeds.remove(chatId);
        Error.throwWithStackTrace(error, stackTrace);
      });

  /// What the chat list shows [chatId] to hold
  /// ([SeedHistories.listedOf]).
  Future<ChatSeed> listedOf(ChatId chatId) =>
      _histories.listedOf(chatId, at: at);
}
