import 'dart:async';

import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/journal_store.dart';
import 'package:content_model/content_model.dart'
    show ChatDiagnostics, ChatEventLevel;
import 'package:http_bytes_cache/http_bytes_cache.dart' show BytesDiagnostics;
import 'package:l/l.dart';
import 'package:mpx/mpx.dart';
import 'package:mpx_core/mpx_core.dart';

/// The process's diagnostics: where every package's events go.
abstract final class DiagnosticsComposition {
  /// The diagnostics journal of the process, installed as the destination of
  /// every diagnostics policy: every chat package's events through
  /// `ChatDiagnostics.current`, the media side's through
  /// `MpxDiagnostics.current` as `JournalSource.media` records, and the bytes
  /// cache's bridged into the media side's (`CacheDiagnosticsBridge`,
  /// category `cache`). A warning or an error also goes to the app's log, in
  /// every build. It lives as long as the process and is never freed.
  ///
  /// The store opens in [directory]'s folder behind the start
  /// (`PendingJournalStore`); one that cannot open leaves the journal in
  /// memory for this run: the logs are a tool, and a full disk must not stop
  /// the app starting. What the previous run kept is restored through [start]
  /// behind the first frame.
  static DiagnosticsJournal openProcessJournal({
    required StartWork start,
    required Future<String?> Function()? directory,
  }) {
    final store = PendingJournalStore(
      Future(
        () async => JournalStore.open(
          directory: await directory?.call(),
          capBytes: DiagnosticsJournal.defaultCapBytes,
        ),
      ),
      onFallback: (error, stackTrace) =>
          l.w('The diagnostics journal stays in memory: $error', stackTrace),
    );
    final journal = DiagnosticsJournal(
      store: store,
      onProblem: (record) => switch (record.level) {
        ChatEventLevel.error => l.e(record.logLine),
        _ => l.w(record.logLine),
      },
    );
    ChatDiagnostics.current = journal.chatDiagnostics;
    MpxDiagnostics.current = journal.mediaDiagnostics;
    BytesDiagnostics.current = CacheDiagnosticsBridge.policy;
    // What arrives meanwhile goes after what is restored.
    unawaited(
      start('the journal restore', afterFirstFrame: true, journal.restore),
    );
    return journal;
  }
}
