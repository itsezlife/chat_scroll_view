import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_messages.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_reactions.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:mpx_core/mpx_core.dart' show MediaKey;

import 'test_account.dart';

/// The app's outbox over an in-process server, as the app composes them.
abstract final class TestOutbox {
  /// Long enough for the clock of an edit or an action to show.
  static const Duration editLatency = Duration(milliseconds: 700);

  /// An outbox sending to [server] (a new one unless given), which
  /// [networkCut] cuts off; an edit or an action takes [latency] to get
  /// there ([editLatency] shows its clock), none unless given.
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
    void Function(Set<MediaKey> keys)? onMediaLetGo,
  }) {
    final known = media ?? OutgoingMedia();
    final to = server ?? ChatServer$Fake(seed: TestAccount.seed);
    return AppOutbox(
      transfers: transfers,
      session: TestAccount.session,
      messages: messagesOn(
        to,
        known,
        networkCut: networkCut,
        latency: latency,
        localIds: localIds,
      ),
      reactions: AccountReactions$Fake(to),
      media: known,
      appearance: appearance,
      positions: positions,
      clock: clock,
      onMediaLetGo: onMediaLetGo,
      describe: BundledPacks.describe,
    );
  }

  /// The messages of [server] as an outbox over it sends and reads them, their
  /// media known to [media].
  static AccountMessages messagesOn(
    ChatServer$Fake server,
    OutgoingMedia media, {
    ValueListenable<bool>? networkCut,
    Duration latency = Duration.zero,
    LocalIdStore? localIds,
  }) {
    if (networkCut != null) {
      server.requests.isCut = () => server.isDisposed || networkCut.value;
    }
    for (final request in const [
      ChatServerRequest.edit,
      ChatServerRequest.deleteMessage,
      ChatServerRequest.readMark,
      ChatServerRequest.react,
      ChatServerRequest.readReactions,
    ]) {
      server.requests.latencies[request] = latency;
    }
    return AccountMessages$Fake(
      server,
      rows: ChatServerRows(media),
      ids: localIds,
    );
  }
}
