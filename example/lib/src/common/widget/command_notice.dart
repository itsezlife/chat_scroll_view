import 'package:bulletins/bulletins.dart' show BulletinScope;
import 'package:chat_scroll_view_example/src/common/widget/chat_bulletins.dart';
import 'package:flutter/widgets.dart';

/// Tells the user how a command they gave ended, on the surface they gave
/// it on.
abstract final class CommandNotice {
  /// Shows [words] of [outcome] as a notice on the surface around
  /// [context].
  ///
  /// Nothing shows for a null [outcome] (the command was dropped: the one
  /// that runs tells its own), for null words (an outcome that shows for
  /// itself), or once the surface has gone.
  static void show<O extends Object>(
    BuildContext context,
    O? outcome,
    String? Function(O outcome) words,
  ) {
    if (outcome == null || !context.mounted) return;
    if (words(outcome) case final words?) {
      BulletinScope.of(context).show(ChatBulletins.notice(words));
    }
  }
}
