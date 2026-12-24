import 'package:content_model/content_model.dart';

/// Reactions the tests name.
const Reaction like = Reaction.emoji('👍');
const Reaction heart = Reaction.emoji('❤');
const Reaction fire = Reaction.emoji('🔥');
const Reaction party = Reaction.emoji('🎉');
const Reaction cat = Reaction.custom(ContentKey.document('cat'));
const Reaction dog = Reaction.custom(ContentKey.document('dog'));

/// The signed-in user, and two others.
const UserId me = UserId(1);
const UserId ann = UserId(2);
const UserId bob = UserId(3);

/// The minute [minute] of the day the tests happen in.
DateTime at(int minute) => DateTime.utc(2026, 1, 1, 0, minute);

/// [count] of [reaction], the user's when [order] is given.
ReactionCount count(Reaction reaction, int count, [int? order]) =>
    ReactionCount(reaction, count: count, chosenOrder: order);

/// The reaction of [user] at [minute].
Reactor by(
  UserId user,
  Reaction reaction, {
  int minute = 0,
  bool unread = false,
}) => Reactor(
  user: user,
  reaction: reaction,
  date: at(minute),
  unread: unread,
  mine: user == me,
);

/// A picture of [counts].
MessageReactions picture(
  List<ReactionCount> counts, {
  List<Reactor> recent = const [],
  bool canSeeList = false,
}) => MessageReactions(counts, recent: recent, canSeeList: canSeeList);
