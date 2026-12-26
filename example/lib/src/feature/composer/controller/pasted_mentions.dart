import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/painting.dart' show TextRange;
import 'package:l/l.dart';

/// Finds out whom a paste may mention: the clipboard names users by id, and
/// the server says which of them the chat may (ADR 034).
///
/// Nothing waits for the answer. Until it is here, and after a refusal, the
/// draft's mention is not trusted and is sent as the name it shows; a server
/// not reached is asked again as it is back.
final class PastedMentions {
  /// The check of [chat]'s pastes with [directory]; [trust] hears each user
  /// it confirms, by the id a text names them with.
  PastedMentions({
    required ChatId chat,
    required MentionDirectory directory,
    required void Function(String id) trust,
    ValueListenable<bool>? reachable,
  }) : _chat = chat,
       _directory = directory,
       _trust = trust {
    _returns = ServerReturnWatch(reachable, _askAgain);
  }

  final ChatId _chat;
  final MentionDirectory _directory;
  final void Function(String id) _trust;
  late final ServerReturnWatch _returns;

  // The users the server was not reached about.
  final Set<UserId> _$owed = {};
  bool _$disposed = false;

  /// Asks about the mentions a paste put into [text] at [range].
  void check(RichText text, TextRange range) {
    // An id that is no number is nobody's: there is no one to ask about.
    final ids = {
      for (final Entity(:offset, :length, :kind) in text.entities)
        if (kind case EntityKind$Mention(
          :final id,
        ) when offset < range.end && offset + length > range.start)
          if (int.tryParse(id) case final value?) UserId(value),
    };
    if (ids.isNotEmpty) unawaited(_ask(ids));
  }

  Future<void> _ask(Set<UserId> ids) async {
    final Set<UserId> known;
    try {
      known = await _directory.mentionable(_chat, ids);
    } on MentionsUnreachable catch (error) {
      l.i('Whom a paste mentions waits for the server: $error');
      _$owed.addAll(ids);
      return;
    } on Object catch (error, stackTrace) {
      l.w('Whom a paste mentions was not answered: $error', stackTrace);
      return;
    }
    if (_$disposed) return;
    for (final id in ids) {
      if (known.contains(id)) _trust('${id.value}');
    }
  }

  void _askAgain() {
    if (_$owed.isEmpty) return;
    final ids = {..._$owed};
    _$owed.clear();
    unawaited(_ask(ids));
  }

  /// Stops; an answer still on its way is dropped. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _returns.dispose();
  }
}
