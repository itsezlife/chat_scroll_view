/// How the messages of one pick go into the chat when it splits into
/// several (an album each): when each message's row is added, relative to
/// the work that makes its row worth showing (its items' previews read).
///
/// The gap between the rows is that work, never a delay of its own: a row
/// added with nothing to draw is the flat placeholder the user sees jump,
/// and rows that wait for every message's work arrive in one frame.
///
/// The host decides what a message's work is and runs the pick through
/// [run]; `OutgoingAppearancePolicy.batchPace` names the platform's pace.
enum OutgoingBatchPace {
  /// One after another: a message's work starts once the message before it
  /// is in, and its row goes in when its own work is done. Each row then
  /// appears on its own, and slides from where the rows are drawn.
  each,

  /// All together: every message's work starts at once, and the rows go in
  /// one pass once all of it is done, moving as one.
  together;

  /// Sends each of [sends] in order at this pace: [ready] is the work a
  /// send waits for (asked once per send), [send] adds it.
  ///
  /// An error of [ready] or [send] ends the run with it; no send after it
  /// is made. A host that must not lose the rest catches inside them.
  Future<void> run<S>(
    List<S> sends, {
    required Future<void> Function(S send) ready,
    required void Function(S send) send,
  }) async {
    switch (this) {
      case OutgoingBatchPace.each:
        for (final one in sends) {
          await ready(one);
          send(one);
        }
      case OutgoingBatchPace.together:
        await Future.wait([for (final one in sends) ready(one)]);
        sends.forEach(send);
    }
  }
}
