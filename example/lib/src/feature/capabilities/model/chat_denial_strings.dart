import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ComposerStrings;
import 'package:content_model/content_model.dart' show ReactionDenial;
import 'package:meta/meta.dart';

/// The demo's texts for a denied action: what a package draws in place
/// (`CapabilityFeedback.denialText`) and what the bulletin of an attempt
/// says, one text per `(CapabilityAction, DenialReason)`.
///
/// The packages never carry a denial text: the reason says why, and the
/// host words it. The reason's form picks the sentence and the action its
/// subject; the packages' own reasons (`noWriteAccess` for the write-access
/// bars, `sendPending` for a pending slow-mode send, `notEditable` for a
/// message that cannot be edited this way) have sentences of their
/// own.
@immutable
final class ChatDenialStrings {
  /// A set of every text.
  const ChatDenialStrings({
    required this.subject,
    required this.everyone,
    required this.restricted,
    required this.restrictedUntil,
    required this.unlockable,
    required this.unavailable,
    required this.reaction,
    required this.readOnly,
    required this.join,
    required this.requestToJoin,
    required this.removed,
    required this.slowModeWait,
    required this.slowModePending,
    required this.notEditable,
    required this.unlockAction,
  });

  /// The texts of [l10n]'s language.
  factory ChatDenialStrings.of(AppLocalizations l10n) => ChatDenialStrings(
    subject: (action) => l10n.denialSubject(action.name),
    everyone: l10n.denialEveryone,
    restricted: l10n.denialRestricted,
    restrictedUntil: l10n.denialRestrictedUntil,
    unlockable: (subject, kind) => l10n.denialUnlockable(kind, subject),
    unavailable: l10n.denialUnavailable,
    reaction: (denial) => l10n.denialReaction(denial.name),
    readOnly: l10n.denialReadOnly,
    join: l10n.denialJoin,
    requestToJoin: l10n.denialRequestToJoin,
    removed: l10n.denialRemoved,
    slowModeWait: l10n.denialSlowModeWait,
    slowModePending: l10n.denialSlowModePending,
    notEditable: (obstacle) => l10n.denialNotEditable(obstacle.name),
    unlockAction: l10n.denialUnlockAction,
  );

  /// What [CapabilityAction] names, as the object of a sentence: "sending
  /// stickers", "copying".
  final String Function(CapabilityAction action) subject;

  /// [DenialReason.everyone]: the chat denies it to every member.
  final String Function(String subject) everyone;

  /// [DenialReason.restricted] for good.
  final String Function(String subject) restricted;

  /// [DenialReason.restricted] until a date, given as the text of [until].
  final String Function(String subject, String until) restrictedUntil;

  /// [DenialReason.unlockable]: the user can lift it with what `kind` names.
  final String Function(String subject, String kind) unlockable;

  /// Any other reason: the action is not available.
  final String Function(String subject) unavailable;

  /// [DenialReason.reaction]: what the chat's rules, or the message, leave no
  /// room for.
  final String Function(ReactionDenial denial) reaction;

  /// The read-only bar (`DenialReason.noWriteAccess(WriteAccess.readOnly())`).
  final String readOnly;

  /// The join bar (`DenialReason.noWriteAccess(WriteAccess.join())`).
  final String join;

  /// The request-to-join bar
  /// (`DenialReason.noWriteAccess(WriteAccess.requestToJoin())`).
  final String requestToJoin;

  /// The bar of a chat the user is no longer in
  /// (`DenialReason.noWriteAccess` of [ChatRights.removedAccess]).
  final String removed;

  /// An early send during slow mode's countdown, with the wait left as
  /// `m:ss`.
  final String Function(String countdown) slowModeWait;

  /// An early send while the last message is still sending.
  final String slowModePending;

  /// A sent message that cannot be edited this way, by what keeps it.
  final String Function(EditObstacle obstacle) notEditable;

  /// The label of the action that lifts an `unlockable` restriction.
  final String Function(String kind) unlockAction;

  /// The text for [action] denied for [reason], read at [now] (a slow mode
  /// wait counts down from it).
  String text(
    CapabilityAction action,
    DenialReason reason, {
    required DateTime now,
  }) => switch (reason) {
    DenialReason$Restricted(:final until?)
        when action == CapabilityAction.sendNow =>
      slowModeWait(ComposerStrings.minutesSeconds(until.difference(now))),
    DenialReason$SendPending() => slowModePending,
    DenialReason$NotEditable(:final obstacle) => notEditable(obstacle),
    DenialReason$NoWriteAccess(access: WriteAccess$ReadOnly()) => readOnly,
    DenialReason$NoWriteAccess(access: WriteAccess$Join()) => join,
    DenialReason$NoWriteAccess(access: WriteAccess$RequestToJoin()) =>
      requestToJoin,
    DenialReason$NoWriteAccess(
      access: WriteAccess$Custom(tag: ChatRights.removedAccess),
    ) =>
      removed,
    DenialReason$Reaction(:final denial) => reaction(denial),
    DenialReason$NoWriteAccess() ||
    DenialReason$Other() => unavailable(subject(action)),
    DenialReason$Everyone() => everyone(subject(action)),
    DenialReason$Restricted(:final until?) => restrictedUntil(
      subject(action),
      _date(until),
    ),
    DenialReason$Restricted() => restricted(subject(action)),
    DenialReason$Unlockable(:final kind) => unlockable(subject(action), kind),
  };

  // Day, month and time, as a chat's ban dates read: 28.11 14:05.
  static String _date(DateTime at) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(at.day)}.${two(at.month)} ${two(at.hour)}:${two(at.minute)}';
  }
}
