import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_media.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:mpx_library/mpx_library.dart' show DropRefusal, IntakeFile;

/// The open chat's side of its composer: what is typed, attached and recorded
/// is the [ChatLead]'s, older than the chat's messages; here it meets them.
final class ChatSession$Composer {
  /// The composer [lead] of [chat], whose messages [actions] edit and
  /// [bodies] draw; back clears [selection] before it closes the panel.
  ChatSession$Composer(
    TeardownStack teardowns, {
    required ChatLead lead,
    required OpenedChat chat,
    required ChatDependencies dependencies,
    required ChatActions actions,
    required ChatSession$Media media,
    required ChatSelectionController selection,
    required MessageBodyContext Function() bodies,
  }) : _lead = lead {
    teardowns.add(
      lead.join(
        chat: chat,
        actions: actions,
        selection: selection,
        bodies: bodies,
      ),
    );
    final edit = mediaEdit = teardowns.own(
      ChatMediaEdit(
        input: input,
        attach: attach,
        rights: lead.host,
        policy: AppPlatformPolicy.current().messageEditPolicy,
        outbox: chat.outbox,
        factsOf: (message, item) => actions.editFactsOf(message, item: item),
        transfers: dependencies.files.localContent,
        bulletins: lead.feedback.bulletinSurfaces,
        l10n: () => lead.feedback.l10n,
      )..bindMessages(chat.source),
      (edit) => edit.dispose(),
    );
    lead.mediaEdit = edit;
    teardowns.add(() {
      if (identical(lead.mediaEdit, edit)) lead.mediaEdit = null;
    });
    // What plays is not closed, and the chat not left for another one,
    // over a recording the user wants to keep.
    media.sounds.mayLeave = recording?.letGo;
  }

  final ChatLead _lead;

  /// The composer, the panel shell and its presentation.
  ComposerSession get input => _lead.input;

  /// The attach host: the sheet, the confirm box and the drop zones.
  ChatAttach get attach => _lead.attach;

  /// The voices and round videos recorded here; null on a device that records
  /// nothing.
  ChatRecording? get recording => _lead.recording;

  /// The media of the message being edited: the bar's buttons, what is pasted
  /// or dropped meanwhile, the viewer's Edit.
  late final ChatMediaEdit mediaEdit;

  /// Takes [files] dropped on the chat at [context]: into the message being
  /// edited, or else into the box, [asFiles] as files (null as the user last
  /// sent).
  Future<void> takeDropped(
    BuildContext context,
    List<IntakeFile> files, {
    required bool? asFiles,
  }) => _lead.takeDropped(context, files, asFiles: asFiles);

  /// Says why what was dropped on the chat gave no file.
  void refuseDropped(DropRefusal reason) => _lead.refuseDropped(reason);

  /// How the viewer edits [item] of the message [messageId]; null where it may
  /// not be edited there.
  ChatViewerItemEdit? viewerEditOf(int messageId, MediaItem item) =>
      mediaEdit.offersViewerEdit(messageId, item)
      ? (item, request) => _lead.surfaces.overChat<void>(
          (context) => mediaEdit.editFromViewer(
            context,
            messageId,
            item,
            close: request.closeViewer,
          ),
        )
      : null;
}
