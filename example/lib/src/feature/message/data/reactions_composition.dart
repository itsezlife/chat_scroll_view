import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/content/app_reaction_set.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/util/start_work.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/available_reactions_controller.dart';
import 'package:content_model/content_model.dart'
    show ConnectionStatus, ContentKey;
import 'package:flutter/foundation.dart' show ValueListenable;

/// The account's reactions.
abstract final class ReactionsComposition {
  /// The reactions of [server]: its last answer, [kept] on the device, and the
  /// next one as it comes. The server is asked here, behind the first frame;
  /// [connection] says when to ask again after it was not reached. [animated]
  /// is the content that animates an emoji.
  static AppReactionSet open({
    required TeardownStack teardowns,
    required StartWork start,
    required StoredSetting<AvailableReactions> kept,
    required AccountReactions server,
    required ValueListenable<ConnectionStatus> connection,
    required ContentKey? Function(ContentKey emoji) animated,
  }) {
    final controller = teardowns.own(
      AvailableReactionsController(
        kept: kept,
        server: server,
        connection: connection,
      ),
      (controller) => controller.dispose(),
    );
    unawaited(start('the available reactions', controller.refresh));
    return AppReactionSet(available: controller.available, animated: animated);
  }
}
