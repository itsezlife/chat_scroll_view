import 'dart:async';

import 'package:chat_scroll_view_example/src/common/widgets/sheet_content_pull.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The ids of the chat's debug tools, for their rows' keys.
abstract final class ChatDebugToolId {
  /// The fake server's scripts.
  static const String fakeServer = 'fake-server';

  /// The outbox's debug panel.
  static const String outbox = 'outbox';

  /// The chat rights switcher.
  static const String chatRights = 'chat-rights';

  /// The saves' debug panel.
  static const String saves = 'saves';
}

/// One tool of a chat's debug sheet: what it is called, what it is for in
/// a line, and how it opens over the chat.
@immutable
final class ChatDebugTool {
  /// A tool named [title], described by [description], that [open] opens.
  const ChatDebugTool({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.open,
  });

  /// The tool's name for a test ([ChatDebugSheet.toolKey]).
  final String id;

  /// The row's glyph.
  final IconData icon;

  /// The tool's name.
  final String title;

  /// What the tool does, in a line or two.
  final String description;

  /// Opens the tool over the chat; called after the sheet has gone, with
  /// the chat's context.
  final Future<void> Function() open;
}

/// The chat's debug tools in one sheet, each one tap away: a row per tool
/// with its name and what it is for. A row closes the sheet and opens its
/// tool in its place, so the tool is the only page over the chat.
class ChatDebugSheet extends StatelessWidget {
  /// The sheet listing [tools].
  const ChatDebugSheet({required this.tools, super.key});

  /// Key of the row of the tool [id].
  static ValueKey<String> toolKey(String id) =>
      ValueKey<String>('chat-debug-tool-$id');

  /// The sheet's name, at its top.
  static const String title = 'Debug tools';

  /// The tools, in order.
  final List<ChatDebugTool> tools;

  /// Opens the sheet of [tools] over [context]'s chat; the chosen tool opens
  /// once the sheet has gone. Completes when the tool has been opened, or
  /// when the sheet was dismissed.
  static Future<void> show(
    BuildContext context, {
    required List<ChatDebugTool> tools,
  }) async {
    final chosen = await ChromeSheetRoute.show<ChatDebugTool>(
      context,
      opening: const ChromeSheetOpening.slide(
        open: Duration(milliseconds: 300),
        close: Duration(milliseconds: 220),
      ),
      barrierColor: const Color(0x66000000),
      drag: const ChromeSheetDragSpec(
        dismissDistance: 96,
        dismissVelocity: 700,
        springBack: Duration(milliseconds: 220),
      ),
      builder: (context) => ChatDebugSheet(tools: tools),
    );
    if (chosen != null) unawaited(chosen.open());
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetDragArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _GrabHandle(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                        child: Text(
                          title,
                          style: base.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: palette.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SheetContentPull(
                    builder: (context, physics) => ListView(
                      physics: physics,
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 8),
                      children: [
                        for (final tool in tools)
                          _ToolRow(
                            key: toolKey(tool.id),
                            tool: tool,
                            onTap: () => Navigator.of(context).pop(tool),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GrabHandle extends StatelessWidget {
  const _GrabHandle();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 8),
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: ChromeThemeScope.paletteOf(
          context,
        ).onSurfaceMuted.withValues(alpha: 0.4),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
    ),
  );
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.tool, required this.onTap, super.key});

  final ChatDebugTool tool;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return Semantics(
      button: true,
      label: tool.title,
      hint: tool.description,
      excludeSemantics: true,
      child: ChromeInk(
        color: palette.onSurface.withAlpha(0x0F),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.16),
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                ),
                child: Icon(tool.icon, size: 22, color: palette.accent),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tool.title,
                      style: base.copyWith(
                        fontSize: 16,
                        color: palette.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tool.description,
                      style: base.copyWith(
                        fontSize: 13,
                        color: palette.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
