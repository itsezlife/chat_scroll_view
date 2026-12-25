import 'package:chat_capabilities/chat_capabilities.dart' show CapabilityAction;
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_file_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_strings.dart';
import 'package:flutter/widgets.dart' show FocusManager;

/// What of the open chat goes to the device: the saves of its media, and its
/// files opened, shared and shown in their folder.
final class ChatSession$Files {
  /// The files of [chat] through the app's saver, opener and local content,
  /// all of [dependencies].
  ChatSession$Files(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required Dependencies dependencies,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSurfaces surfaces,
  }) {
    final localContent = dependencies.localContent;
    actions = teardowns.own(
      ChatFileActions(
        chatId: chat.chatId,
        opener: dependencies.fileOpener,
        lease: (key) async => await localContent?.leaseFile(key),
        download: localContent?.download,
        bulletins: feedback.bulletinSurfaces,
        strings: () => ChatFileStrings.of(feedback.l10n),
        share: ChatFileShares.shareSheet,
        closeKeyboard: () => FocusManager.instance.primaryFocus?.unfocus(),
      ),
      (actions) => actions.dispose(),
    );
    // The progress dialog of a long save, and the bulletin each earns.
    // Opening the Downloads is a stub.
    final saveFeedback = teardowns.own(
      ChatSaveFeedback(
        chatId: chat.chatId,
        bulletins: feedback.bulletinSurfaces,
        strings: () => ChatSaveStrings.of(feedback.l10n),
        present: surfaces.showSaveProgress,
        openDownloads: () => feedback.showNotBuilt(NotBuilt.downloads),
      ),
      (saveFeedback) => saveFeedback.dispose(),
    );
    saves = teardowns.own(
      ChatMediaSaves(
        saver: dependencies.saver,
        chatId: chat.chatId,
        entries: ChatSaveEntries.current(),
        mediaOf: (id) => chat.source.getMessage(id)?.media ?? const [],
        allowedOf: rights.itemActionsOf,
        reportDenied: (id) =>
            rights.protection.reportDenied(CapabilityAction.save, id),
        onStarted: (job, items, entry) {
          saveFeedback.follow(
            job,
            kinds: items.map((item) => item.kind),
            destination: entry.destination,
          );
          actions.follow(job, items, entry.destination);
        },
      ),
      (saves) => saves.dispose(),
    );
  }

  /// A tap on a file row opens it with the system, the menu's Share and Show
  /// in Folder; read from where the device holds each file.
  late final ChatFileActions actions;

  /// The chat's save entries and saves, through the app's one saver.
  late final ChatMediaSaves saves;
}
