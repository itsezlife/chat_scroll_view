import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';

/// Sender runs with rows that stand alone among them, as the line of a spent
/// message does: such a row is its own run, and the one before it ends and the
/// one after it begins there.
///
/// Every other row has the layout of [delegate]. [changes] tells that
/// [standsAlone] may answer otherwise.
@immutable
final class StandaloneSenderRunLayout
    implements ChatSenderRunLayout, Listenable {
  /// Takes the messages that [standsAlone] says out of the runs of [delegate].
  const StandaloneSenderRunLayout({
    required this.standsAlone,
    required this.changes,
    this.delegate = DefaultChatSenderRunLayout.instance,
  });

  /// Whether a message is in no run.
  final bool Function(IChatMessage message) standsAlone;

  /// When it may be another.
  final Listenable changes;

  /// Whose runs they are.
  final ChatSenderRunLayout delegate;

  @override
  MessageRunLayout resolve({
    required ChatDataSource dataSource,
    required int messageId,
    Object? Function(IChatMessage)? groupBy,
  }) {
    final layout = delegate.resolve(
      dataSource: dataSource,
      messageId: messageId,
      groupBy: groupBy,
    );
    final message = dataSource.getMessage(messageId);
    if (message == null) return layout;
    final isAlone = standsAlone(message);
    bool ends(IChatMessage? beside) =>
        isAlone || beside != null && standsAlone(beside);
    final isFirst =
        layout.isFirstInSenderRun ||
        ends(dataSource.getPreviousPresentMessage(messageId));
    final isLast =
        layout.isLastInSenderRun ||
        ends(dataSource.getNextPresentMessage(messageId));
    if (isFirst == layout.isFirstInSenderRun &&
        isLast == layout.isLastInSenderRun) {
      return layout;
    }
    return MessageRunLayout(
      isFirstInSenderRun: isFirst,
      isLastInSenderRun: isLast,
      extras: layout.extras,
    );
  }

  @override
  void addListener(VoidCallback listener) {
    changes.addListener(listener);
    if (delegate case final Listenable delegate) delegate.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    changes.removeListener(listener);
    if (delegate case final Listenable delegate) {
      delegate.removeListener(listener);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is StandaloneSenderRunLayout &&
      other.standsAlone == standsAlone &&
      identical(other.changes, changes) &&
      other.delegate == delegate;

  @override
  int get hashCode => Object.hash(standsAlone, changes, delegate);
}
