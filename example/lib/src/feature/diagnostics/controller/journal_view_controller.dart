import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_export.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_record.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Rect;

/// An export file on its way out: its name, its bytes and their type.
typedef JournalExportFile = ({String name, Uint8List bytes, String mimeType});

/// Hands [file] to the platform's share sheet, anchored at [origin] where the
/// platform asks for one (an iPad's popover).
typedef JournalShare =
    Future<void> Function(JournalExportFile file, {Rect? origin});

/// What the list shows: the records that pass [filter], as [snapshot] took
/// them.
typedef JournalView = ({JournalFilter filter, JournalSnapshot snapshot});

/// Projects a [DiagnosticsJournal] into the Logs screen: the filter, the
/// paused list, the export.
///
/// Each fact has its own listenable, so a part of the screen hears only what
/// it draws: [view], [paused], [newRecords], [exporting]. After [dispose]
/// every call is a silent no-op.
///
/// Not a `control` `StateController`: the controller observer reports every
/// state change as an event, the event lands in the journal, and the journal
/// would notify this controller again, an endless loop.
final class JournalViewController {
  /// Starts projecting [journal] through [filter]; journal changes are
  /// applied at most once per [refreshInterval].
  JournalViewController({
    required DiagnosticsJournal journal,
    required JournalShare share,
    JournalFilter? filter,
    this.refreshInterval = const Duration(milliseconds: 250),
    DateTime Function() clock = DateTime.now,
  }) : _journal = journal,
       _share = share,
       _clock = clock,
       _$view = ValueNotifier(_viewOf(journal, filter ?? JournalFilter.all())) {
    _$anchor = _journal.records.lastOrNull;
    _journal.addListener(_onJournalChanged);
  }

  final DiagnosticsJournal _journal;
  final JournalShare _share;
  final DateTime Function() _clock;

  /// Longest delay between a journal change and the list showing it.
  final Duration refreshInterval;

  Timer? _$refresh;
  final ValueNotifier<JournalView> _$view;
  final ValueNotifier<bool> _$paused = ValueNotifier(false);
  final ValueNotifier<int> _$newRecords = ValueNotifier(0);
  final ValueNotifier<bool> _$exporting = ValueNotifier(false);
  bool _$disposed = false;

  /// Newest record when [snapshot] was taken; records after it are new.
  JournalRecord? _$anchor;

  /// What the list shows, under which filter.
  ValueListenable<JournalView> get view => _$view;

  /// Whether journal changes are held back so the list stays still.
  ValueListenable<bool> get paused => _$paused;

  /// How many records arrived while paused and pass the filter.
  ValueListenable<int> get newRecords => _$newRecords;

  /// Whether an export is on its way to the share sheet.
  ValueListenable<bool> get exporting => _$exporting;

  /// What the list shows now.
  JournalSnapshot get snapshot => _$view.value.snapshot;

  /// The active filter.
  JournalFilter get filter => _$view.value.filter;

  /// [paused] now.
  bool get isPaused => _$paused.value;

  /// [newRecords] now.
  int get newCount => _$newRecords.value;

  /// [exporting] now.
  bool get isExporting => _$exporting.value;

  /// Holds the list still; new records only raise [newCount].
  void pause() {
    if (_$disposed) return;
    _$paused.value = true;
  }

  /// Shows everything that arrived while paused.
  void resume() {
    if (_$disposed || !isPaused) return;
    _$paused.value = false;
    _show(filter);
  }

  /// Turns [level] on or off.
  void toggleLevel(ChatEventLevel level) => _show(filter.toggleLevel(level));

  /// Shows only [level], or every level when it is already the only one.
  void soloLevel(ChatEventLevel level) => _show(filter.soloLevel(level));

  /// Shows only [category], or every one when it is already the only one.
  void soloCategory(String category) => _show(filter.soloCategory(category));

  /// Shows only the records whose [kind] is [id]; blank drops the id.
  void filterById(JournalIdKind kind, String id) =>
      _show(filter.withId(kind, id));

  /// Shares the records that pass the filter as a file.
  ///
  /// A tap while an export is on its way is dropped: the share sheet takes a
  /// moment to come up, and a second tap meanwhile would build and share a
  /// second file (or, on some platforms, fail because a sheet is already
  /// up).
  Future<void> export({Rect? origin}) async {
    if (_$disposed || isExporting) return;
    _$exporting.value = true;
    // What passes the filter now, not the last refresh: the list may be
    // paused, or a refresh not yet due.
    final records = _viewOf(_journal, filter).snapshot.visible;
    final exportedAt = _clock();
    try {
      final bytes = utf8.encode(
        JournalExport.encode(
          records,
          JournalExportHeader.ofThisProcess(
            exportedAt: exportedAt,
            filter: filter.toJson(),
            persistent: _journal.isPersistent,
          ),
        ),
      );
      await _share((
        name: JournalExport.fileName(exportedAt),
        bytes: bytes,
        mimeType: 'application/x-ndjson',
      ), origin: origin);
      ChatDiagnostics.current.emit(
        ChatEventLevel.info,
        ChatEventCategory.diagnostics,
        JournalOp.exported,
        fields: () => {'records': records.length, 'bytes': bytes.length},
      );
    } on Object catch (error, stackTrace) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.error,
        ChatEventCategory.diagnostics,
        JournalOp.exportFailed,
        fields: () => {'records': records.length},
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      if (!_$disposed) _$exporting.value = false;
    }
  }

  void _onJournalChanged() =>
      _$refresh ??= Timer(refreshInterval, _onRefreshDue);

  void _onRefreshDue() {
    _$refresh = null;
    if (!isPaused) return _show(filter);
    _$newRecords.value = _countNew();
  }

  // Takes the journal as it is now, under [filter].
  void _show(JournalFilter filter) {
    if (_$disposed) return;
    _$refresh?.cancel();
    _$refresh = null;
    _$anchor = _journal.records.lastOrNull;
    _$view.value = _viewOf(_journal, filter);
    _$newRecords.value = 0;
  }

  static JournalView _viewOf(
    DiagnosticsJournal journal,
    JournalFilter filter,
  ) => (filter: filter, snapshot: JournalSnapshot.of(journal.records, filter));

  /// Walks back from the newest record to [_$anchor]. When the anchor left
  /// the ring, every record counts as new.
  int _countNew() {
    final records = _journal.records.toList();
    var count = 0;
    for (var i = records.length - 1; i >= 0; i--) {
      final record = records[i];
      if (identical(record, _$anchor)) break;
      if (filter.accepts(record)) count++;
    }
    return count;
  }

  /// Stops following the journal. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _journal.removeListener(_onJournalChanged);
    _$refresh?.cancel();
    _$view.dispose();
    _$paused.dispose();
    _$newRecords.dispose();
    _$exporting.dispose();
  }
}
