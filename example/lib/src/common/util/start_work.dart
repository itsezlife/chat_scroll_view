/// Starts work without the caller waiting for it, as the app's start does
/// for what the first frame does not need: [what] names it, a failure is the
/// starter's to log, and the returned future settles once it ended.
///
/// `afterFirstFrame` begins it behind the first frame, for work that would
/// hold the frame up; `closeWaits` holds the closes registered before it
/// until it settled.
typedef StartWork =
    Future<void> Function(
      String what,
      Future<void> Function() work, {
      bool afterFirstFrame,
      bool closeWaits,
    });
