import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notifications_group.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, immutable;
import 'package:mpx_library/mpx_library.dart' show MediaSaver;
import 'package:mpx_transfer/mpx_transfer.dart' show Transfers;

/// What the debug tools act on, once the app runs.
@immutable
final class LabDependencies {
  /// The parts of the running app.
  const LabDependencies({
    required this.config,
    required this.account,
    required this.notifications,
    required this.journal,
    required this.saver,
    required this.transfers,
    required this.networkCut,
    required this.serverSilent,
  });

  /// What the build was configured with.
  final AppConfig config;

  /// The account and its server.
  final Account account;

  /// The notifications.
  final NotificationsGroup notifications;

  /// The process's diagnostics events.
  final DiagnosticsJournal journal;

  /// The one media saver.
  final MediaSaver saver;

  /// The transfer engine the outbox's jobs run in; null when the
  /// environment gave the outbox a fake.
  final Transfers? transfers;

  /// Cuts the network of the connection, the server and the engine.
  final NetworkCut networkCut;

  /// Stops the in-process server answering while the device keeps its
  /// network.
  final ValueNotifier<bool> serverSilent;
}
