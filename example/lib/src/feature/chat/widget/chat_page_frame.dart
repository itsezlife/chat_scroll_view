import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_lead.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_record_input.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:panel_presentation/panel_presentation.dart';

/// What stands around a chat's messages, header and composer, before they are
/// there and after: its bulletins, the recording, and the panel as a popup or
/// a dock beside them.
///
/// Under one key in both pages, so a panel that is open stays as the chat
/// lands.
class ChatPageFrame extends StatelessWidget {
  /// The frame of [lead]'s chat around [child].
  const ChatPageFrame({
    required this.lead,
    required this.panelSpace,
    required this.platform,
    required this.previewing,
    required this.child,
    super.key,
  });

  /// The composer, its panel and what tells the user of them.
  final ChatLead lead;

  /// Key of the box a popup panel is placed in.
  final GlobalKey panelSpace;

  /// The platform whose keys record.
  final SoundPlatform platform;

  /// Whether the chat is a preview: nothing is recorded in it.
  final bool previewing;

  /// The chat, its chrome and the composer.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final input = lead.input;
    return GlassSourceScope(
      child: Stack(
        key: panelSpace,
        children: <Widget>[
          // A docked panel takes width from the chat region; the
          // popup and the dock draw above it.
          Positioned.fill(
            child: ValueListenableBuilder<double>(
              valueListenable: input.insets.inlineEnd,
              builder: (context, inlineEnd, child) => Padding(
                padding: EdgeInsetsDirectional.only(end: inlineEnd),
                child: child,
              ),
              // The bulletins over the chat, above the
              // composer and its keyboard or panel. They sit
              // at the chat's bottom padding on the frame it
              // changes, so they move with the composer.
              child: ChromeIconScope(
                icons: const {
                  ...ChatBulletins.icons,
                  ...ChatSaveFeedback.icons,
                },
                child: BulletinHost(
                  controller: lead.feedback.bulletins,
                  obstruction: lead.bulletinObstruction,
                  tracksObstruction: true,
                  builders: lead.feedback.builders,
                  child: ChatRecordLayer(
                    recording: lead.recording,
                    enabled: !previewing,
                    platform: platform,
                    input: ComposerRecordInput(input),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
          if (!input.panelInKeyboardPlace)
            Positioned.fill(
              child: PanelPresentationView(controller: input.presentation),
            ),
        ],
      ),
    );
  }
}
