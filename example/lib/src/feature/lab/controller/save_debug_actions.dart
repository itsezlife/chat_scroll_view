import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_library/mpx_library.dart';

/// How a destination's last demo save stands, as the save debug panel
/// shows it.
@immutable
sealed class SaveDebugOutcome {
  const SaveDebugOutcome();

  /// The panel's text: a state, or a failure and its reason; no user
  /// content.
  String get label;
}

/// The demo save is under way.
final class SaveDebugOutcome$Saving extends SaveDebugOutcome {
  /// Under way.
  const SaveDebugOutcome$Saving();

  @override
  String get label => 'saving';

  @override
  bool operator ==(Object other) => other is SaveDebugOutcome$Saving;

  @override
  int get hashCode => (SaveDebugOutcome$Saving).hashCode;
}

/// The demo item was saved.
final class SaveDebugOutcome$Saved extends SaveDebugOutcome {
  /// Saved.
  const SaveDebugOutcome$Saved();

  @override
  String get label => 'saved';

  @override
  bool operator ==(Object other) => other is SaveDebugOutcome$Saved;

  @override
  int get hashCode => (SaveDebugOutcome$Saved).hashCode;
}

/// The demo save was cancelled.
final class SaveDebugOutcome$Cancelled extends SaveDebugOutcome {
  /// Cancelled.
  const SaveDebugOutcome$Cancelled();

  @override
  String get label => 'cancelled';

  @override
  bool operator ==(Object other) => other is SaveDebugOutcome$Cancelled;

  @override
  int get hashCode => (SaveDebugOutcome$Cancelled).hashCode;
}

/// The saver failed the demo item for [reason].
final class SaveDebugOutcome$Failed extends SaveDebugOutcome {
  /// Failed for [reason].
  const SaveDebugOutcome$Failed(this.reason);

  /// Why.
  final SaveFailure reason;

  @override
  String get label => 'failed: ${reason.name}';

  @override
  bool operator ==(Object other) =>
      other is SaveDebugOutcome$Failed && other.reason == reason;

  @override
  int get hashCode => Object.hash(SaveDebugOutcome$Failed, reason);
}

/// The demo item could not be read, so nothing was saved.
final class SaveDebugOutcome$NoDemoItem extends SaveDebugOutcome {
  /// Not read.
  const SaveDebugOutcome$NoDemoItem();

  @override
  String get label => 'failed: demoItem';

  @override
  bool operator ==(Object other) => other is SaveDebugOutcome$NoDemoItem;

  @override
  int get hashCode => (SaveDebugOutcome$NoDemoItem).hashCode;
}

/// The save debug panel's actions, headless: save the demo item to each
/// destination the example's menus use, through the app's one saver, and
/// keep each destination's last outcome for the panel.
///
/// For the device checks: one tap per destination, and the saver's own
/// events (`save` in the journal) tell the rest. A burst of taps on one
/// destination saves once: a destination ignores taps for [guardWindow]
/// after one ran, so a double tap never writes the item twice.
final class SaveDebugActions {
  /// Actions saving [demoItem]'s item (read once, on the first save)
  /// through [saver].
  SaveDebugActions({
    required MediaSaver saver,
    required Future<SaveItem> Function() demoItem,
  }) : _saver = saver,
       _demoItem = demoItem;

  /// How long a tapped destination ignores further taps.
  static const Duration guardWindow = Duration(milliseconds: 600);

  /// The destinations the panel offers, in its order: the gallery without
  /// an album (an album needs read and write access on Apple), the
  /// example's Downloads sub-folder, and the save dialog.
  static const List<SaveDestination> destinations = [
    SaveDestination.gallery(),
    ChatSaveWiring.downloads,
    SaveDestination.ask(),
  ];

  final MediaSaver _saver;
  final Future<SaveItem> Function() _demoItem;
  Future<SaveItem>? _$item;
  final Map<SaveDestination, Timer> _$guards = {};
  bool _$disposed = false;

  /// Each destination's last outcome; absent until it saved once.
  ValueListenable<Map<SaveDestination, SaveDebugOutcome>> get outcomes =>
      _$outcomes;
  final ValueNotifier<Map<SaveDestination, SaveDebugOutcome>> _$outcomes =
      ValueNotifier(const {});

  /// Saves the demo item to [destination]; answers its job, or null when
  /// the tap was dropped (inside [guardWindow], or after [dispose]).
  Future<SaveJob?> saveDemoTo(SaveDestination destination) async {
    if (!_admit(destination)) return null;
    _outcome(destination, const SaveDebugOutcome$Saving());
    final SaveItem item;
    try {
      item = await (_$item ??= _demoItem());
    } on Object catch (error, stackTrace) {
      // Read again on the next tap, not failed for the rest of the run.
      _$item = null;
      if (!_$disposed) {
        _outcome(destination, const SaveDebugOutcome$NoDemoItem());
      }
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.save,
        ChatSaveOp.debugSave,
        stackTrace: stackTrace,
        fields: () => {
          'destination': destination.name,
          // Its type only: an asset error's text names the asset's path.
          'errorType': ChatEvent.clip(error.runtimeType.toString()),
        },
      );
      return null;
    }
    if (_$disposed) return null;
    final job = _saver.save([item], destination);
    ChatDiagnostics.current.emit(
      ChatEventLevel.info,
      ChatEventCategory.save,
      ChatSaveOp.debugSave,
      correlation: ChatCorrelation(jobId: job.id),
      fields: () => {'destination': destination.name},
    );
    unawaited(
      job.results.then((results) {
        if (_$disposed) return;
        _outcome(destination, switch (results.single) {
          SaveResult$Saved() => const SaveDebugOutcome$Saved(),
          SaveResult$Cancelled() => const SaveDebugOutcome$Cancelled(),
          SaveResult$Failed(:final reason) => SaveDebugOutcome$Failed(reason),
        });
      }),
    );
    return job;
  }

  void _outcome(SaveDestination destination, SaveDebugOutcome outcome) =>
      _$outcomes.value = {..._$outcomes.value, destination: outcome};

  // A destination runs when no tap ran it within [guardWindow]; a timer
  // rather than a clock, so the window runs on a test's fake time.
  bool _admit(SaveDestination destination) {
    if (_$disposed || _$guards.containsKey(destination)) return false;
    _$guards[destination] = Timer(
      guardWindow,
      () => _$guards.remove(destination),
    );
    return true;
  }

  /// Cancels the guards. Idempotent; a job already running finishes.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    for (final guard in _$guards.values) {
      guard.cancel();
    }
    _$guards.clear();
    _$outcomes.dispose();
  }
}
