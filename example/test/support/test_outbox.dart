import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/account_messages_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

/// The app's outbox over an in-process server, as the app composes them.
abstract final class TestOutbox {
  /// An outbox sending to [server] (a new one unless given), which
  /// [networkCut] cuts off; an edit or an action takes [latency] to get
  /// there, none unless given.
  static AppOutbox over(
    OutboxTransfers transfers, {
    ChatServer$Fake? server,
    OutgoingMedia? media,
    OutgoingAppearancePolicy? appearance,
    OutgoingPositionStore? positions,
    LocalIdStore? localIds,
    ValueListenable<bool>? networkCut,
    Duration latency = Duration.zero,
    OutgoingClock? clock,
  }) {
    final known = media ?? OutgoingMedia();
    return AppOutbox(
      transfers: transfers,
      session: const AccountSession$Fake(),
      messages: AccountMessages$Fake(
        server ?? ChatServer$Fake(),
        rows: ChatServerRows(known),
        cut: () => networkCut?.value ?? false,
        latency: latency,
        ids: localIds,
      ),
      media: known,
      appearance: appearance,
      positions: positions,
      clock: clock,
      describe: BundledPacks.describe,
    );
  }
}
