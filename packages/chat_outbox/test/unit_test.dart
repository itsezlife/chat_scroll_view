/// Every test file of the package, run as one: one compile and one process
/// instead of one per file. `scripts/check` runs this file, and a new
/// `*_test.dart` is imported and grouped here (the workspace lints report
/// one that is not). Each file is a group of its own, so its `setUp` and
/// `tearDown` stay with its tests; the files share the process, so a test
/// that changes global state restores it.
library;

import 'package:flutter_test/flutter_test.dart';

import 'actions/chat_action_policy_test.dart'
    as actions_chat_action_policy_test;
import 'actions/chat_actions_test.dart' as actions_chat_actions_test;
import 'appearance/outgoing_appearance_policy_test.dart'
    as appearance_outgoing_appearance_policy_test;
import 'appearance/outgoing_batch_pace_test.dart'
    as appearance_outgoing_batch_pace_test;
import 'binding/outbox_chat_binding_restore_test.dart'
    as binding_outbox_chat_binding_restore_test;
import 'binding/outbox_chat_binding_test.dart'
    as binding_outbox_chat_binding_test;
import 'diagnostics/outbox_debug_snapshot_test.dart'
    as diagnostics_outbox_debug_snapshot_test;
import 'edits/chat_edits_test.dart' as edits_chat_edits_test;
import 'edits/chat_media_edits_test.dart' as edits_chat_media_edits_test;
import 'edits/pending_action_record_test.dart'
    as edits_pending_action_record_test;
import 'ids/data_source_tail_test.dart' as ids_data_source_tail_test;
import 'ids/local_ids_test.dart' as ids_local_ids_test;
import 'ids/sequential_server_ids_test.dart' as ids_sequential_server_ids_test;
import 'message/delivery_mark_test.dart' as message_delivery_mark_test;
import 'message/outgoing_message_test.dart' as message_outgoing_message_test;
import 'message/outgoing_payload_codec_test.dart'
    as message_outgoing_payload_codec_test;
import 'message/outgoing_status_test.dart' as message_outgoing_status_test;
import 'outbox/chat_outbox_appearance_test.dart'
    as outbox_chat_outbox_appearance_test;
import 'outbox/chat_outbox_cancel_test.dart' as outbox_chat_outbox_cancel_test;
import 'outbox/chat_outbox_capabilities_test.dart'
    as outbox_chat_outbox_capabilities_test;
import 'outbox/chat_outbox_failed_test.dart' as outbox_chat_outbox_failed_test;
import 'outbox/chat_outbox_ids_test.dart' as outbox_chat_outbox_ids_test;
import 'outbox/chat_outbox_interruption_test.dart'
    as outbox_chat_outbox_interruption_test;
import 'outbox/chat_outbox_local_ids_test.dart'
    as outbox_chat_outbox_local_ids_test;
import 'outbox/chat_outbox_offline_test.dart'
    as outbox_chat_outbox_offline_test;
import 'outbox/chat_outbox_projection_test.dart'
    as outbox_chat_outbox_projection_test;
import 'outbox/chat_outbox_restart_test.dart'
    as outbox_chat_outbox_restart_test;
import 'outbox/chat_outbox_send_origin_test.dart'
    as outbox_chat_outbox_send_origin_test;
import 'outbox/chat_outbox_send_test.dart' as outbox_chat_outbox_send_test;
import 'outbox/chat_outbox_sender_test.dart' as outbox_chat_outbox_sender_test;
import 'outbox/chat_outbox_status_changes_test.dart'
    as outbox_chat_outbox_status_changes_test;
import 'outbox/chat_outbox_take_test.dart' as outbox_chat_outbox_take_test;
import 'outbox/chat_outbox_test.dart' as outbox_chat_outbox_test;
import 'outbox/outgoing_receipts_test.dart' as outbox_outgoing_receipts_test;
import 'send/outgoing_clock_test.dart' as send_outgoing_clock_test;
import 'testing/fake_outgoing_id_strategy_test.dart'
    as testing_fake_outgoing_id_strategy_test;
import 'transfers/outbox_background_test.dart'
    as transfers_outbox_background_test;
import 'transfers/outbox_transfers_test.dart'
    as transfers_outbox_transfers_test;

void main() {
  group(
    'actions/chat_action_policy_test.dart',
    actions_chat_action_policy_test.main,
  );
  group('actions/chat_actions_test.dart', actions_chat_actions_test.main);
  group(
    'appearance/outgoing_appearance_policy_test.dart',
    appearance_outgoing_appearance_policy_test.main,
  );
  group(
    'appearance/outgoing_batch_pace_test.dart',
    appearance_outgoing_batch_pace_test.main,
  );
  group(
    'binding/outbox_chat_binding_restore_test.dart',
    binding_outbox_chat_binding_restore_test.main,
  );
  group(
    'binding/outbox_chat_binding_test.dart',
    binding_outbox_chat_binding_test.main,
  );
  group(
    'diagnostics/outbox_debug_snapshot_test.dart',
    diagnostics_outbox_debug_snapshot_test.main,
  );
  group('edits/chat_edits_test.dart', edits_chat_edits_test.main);
  group('edits/chat_media_edits_test.dart', edits_chat_media_edits_test.main);
  group(
    'edits/pending_action_record_test.dart',
    edits_pending_action_record_test.main,
  );
  group('ids/data_source_tail_test.dart', ids_data_source_tail_test.main);
  group('ids/local_ids_test.dart', ids_local_ids_test.main);
  group(
    'ids/sequential_server_ids_test.dart',
    ids_sequential_server_ids_test.main,
  );
  group('message/delivery_mark_test.dart', message_delivery_mark_test.main);
  group(
    'message/outgoing_message_test.dart',
    message_outgoing_message_test.main,
  );
  group(
    'message/outgoing_payload_codec_test.dart',
    message_outgoing_payload_codec_test.main,
  );
  group('message/outgoing_status_test.dart', message_outgoing_status_test.main);
  group(
    'outbox/chat_outbox_appearance_test.dart',
    outbox_chat_outbox_appearance_test.main,
  );
  group(
    'outbox/chat_outbox_cancel_test.dart',
    outbox_chat_outbox_cancel_test.main,
  );
  group(
    'outbox/chat_outbox_capabilities_test.dart',
    outbox_chat_outbox_capabilities_test.main,
  );
  group(
    'outbox/chat_outbox_failed_test.dart',
    outbox_chat_outbox_failed_test.main,
  );

  group('outbox/chat_outbox_ids_test.dart', outbox_chat_outbox_ids_test.main);
  group(
    'outbox/chat_outbox_local_ids_test.dart',
    outbox_chat_outbox_local_ids_test.main,
  );
  group(
    'outbox/chat_outbox_interruption_test.dart',
    outbox_chat_outbox_interruption_test.main,
  );
  group(
    'outbox/chat_outbox_offline_test.dart',
    outbox_chat_outbox_offline_test.main,
  );
  group(
    'outbox/chat_outbox_projection_test.dart',
    outbox_chat_outbox_projection_test.main,
  );
  group(
    'outbox/chat_outbox_restart_test.dart',
    outbox_chat_outbox_restart_test.main,
  );
  group(
    'outbox/chat_outbox_send_origin_test.dart',
    outbox_chat_outbox_send_origin_test.main,
  );
  group('outbox/chat_outbox_send_test.dart', outbox_chat_outbox_send_test.main);
  group(
    'outbox/chat_outbox_sender_test.dart',
    outbox_chat_outbox_sender_test.main,
  );
  group(
    'outbox/chat_outbox_status_changes_test.dart',
    outbox_chat_outbox_status_changes_test.main,
  );
  group('outbox/chat_outbox_take_test.dart', outbox_chat_outbox_take_test.main);
  group('outbox/chat_outbox_test.dart', outbox_chat_outbox_test.main);
  group(
    'outbox/outgoing_receipts_test.dart',
    outbox_outgoing_receipts_test.main,
  );
  group('send/outgoing_clock_test.dart', send_outgoing_clock_test.main);
  group(
    'testing/fake_outgoing_id_strategy_test.dart',
    testing_fake_outgoing_id_strategy_test.main,
  );
  group(
    'transfers/outbox_background_test.dart',
    transfers_outbox_background_test.main,
  );
  group(
    'transfers/outbox_transfers_test.dart',
    transfers_outbox_transfers_test.main,
  );
}
