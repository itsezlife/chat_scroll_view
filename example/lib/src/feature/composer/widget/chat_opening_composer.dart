import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chat_ui/chat_ui.dart' show ChatOpeningPress;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:listen/listen.dart' as listen;
import 'package:panel_presentation/panel_presentation.dart';

/// The composer of a chat that is not there yet: the island as the chat will
/// have it, by what the user may do in the chat, with nothing behind it.
///
/// It takes no text. A press on its field, the panel's toggle or attach is
/// told ([onPress]), for the chat to do once it lands.
class ChatOpeningComposer extends StatefulWidget {
  /// The composer of [chatId], a chat of [kind].
  const ChatOpeningComposer({
    required this.dependencies,
    required this.chatId,
    required this.kind,
    required this.extent,
    required this.onPress,
    this.presentationPolicy,
    super.key,
  });

  /// The app's long-lived dependencies.
  final ChatDependencies dependencies;

  /// The chat.
  final ChatId chatId;

  /// The class of the conversation.
  final ChatDeliveryKind kind;

  /// Told the height the composer takes ([ComposerController.extent]).
  final ValueNotifier<double> extent;

  /// Told what was pressed.
  final ValueChanged<ChatOpeningPress> onPress;

  /// Where the chat's panel will appear; the platform's when null.
  final PanelPresentationPolicy? presentationPolicy;

  @override
  State<ChatOpeningComposer> createState() => _ChatOpeningComposerState();
}

class _ChatOpeningComposerState extends State<ChatOpeningComposer> {
  late final ComposerController _composer = ComposerController(
    capabilityFeedback: CapabilityFeedback(
      denialText: (action, reason) => ChatDenialStrings.of(
        context.l10n,
      ).text(action, reason, now: DateTime.now()),
    ),
  );
  late final ValueListenable<ChatRights> _rights = widget
      .dependencies
      .account
      .chatRights
      .of(widget.chatId);
  late final listen.ValueNotifier<ChatCapabilities> _capabilities =
      listen.ValueNotifier(_resolve());

  @override
  void initState() {
    super.initState();
    _rights.addListener(_onRights);
    _composer.extent.addListener(_onExtent);
  }

  @override
  void dispose() {
    _composer.extent.removeListener(_onExtent);
    _rights.removeListener(_onRights);
    _composer.dispose();
    _capabilities.dispose();
    super.dispose();
  }

  ChatCapabilities _resolve() => _rights.value.resolve(
    DateTime.now(),
    kind: widget.kind,
    messageLength: widget.dependencies.messageLengthMax,
  );

  void _onRights() => _capabilities.value = _resolve();

  void _onExtent() => widget.extent.value = _composer.extent.value;

  bool get _panelReplacesKeyboard {
    final size = MediaQuery.sizeOf(context);
    final policy =
        widget.presentationPolicy ??
        PanelPresentationPolicy.forFamily(PanelOsFamily.current);
    return policy.defaultKind(
          window: PanelWindow(width: size.width, height: size.height),
        )
        is KeyboardReplacement;
  }

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: ComposerView(
      controller: _composer,
      autofocus: false,
      capabilities: _capabilities,
      spec: ChatComposerSpec.of(
        strings: ChromeStringsScope.of(context),
        editStrings: ChatEditStrings.of(context.l10n),
        editing: null,
        hasText: false,
        busy: false,
        messageLengthLimit: null,
        panelReplacesKeyboard: false,
        panelDocked: false,
        panelPlacement: _panelReplacesKeyboard
            ? ActionPlacement.leading
            : ActionPlacement.trailing,
        wrapPanelToggle: null,
        pageIcon: ChromeIconId.emoji,
        onTogglePanel: () => widget.onPress(ChatOpeningPress.panel),
        onSubmit: () {},
        onAttach: () => widget.onPress(ChatOpeningPress.attach),
        onVoice: () {},
        onCancelEdit: () {},
      ),
      wrapField: (context, field) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onPress(ChatOpeningPress.field),
        child: AbsorbPointer(child: field),
      ),
    ),
  );
}
