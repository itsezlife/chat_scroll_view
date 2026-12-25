import 'dart:async';

import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/debug_tools.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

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
  final List<DebugTool> tools;

  /// Opens the sheet of [tools] over [context]'s chat; the chosen tool opens
  /// once the sheet has gone. Completes when the tool has been opened, or
  /// when the sheet was dismissed.
  static Future<void> show(
    BuildContext context, {
    required List<DebugTool> tools,
  }) async {
    final chosen = await AppNavigator.open(
      context,
      () => ChromeSheetRoute.show<DebugTool>(
        context,
        opening: const ChromeSheetOpening.slide(
          open: Duration(milliseconds: 300),
          close: Duration(milliseconds: 220),
        ),
        barrierColor: const Color(0x66000000),
        builder: (context) => ChatDebugSheet(tools: tools),
      ),
    );
    if (chosen != null && context.mounted) unawaited(chosen.open(context));
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return ChromeSheet.builder(
      grabHandle: true,
      radius: 16,
      maxWidth: 560,
      header: Padding(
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
      builder: (context, physics) => ListView(
        physics: physics,
        shrinkWrap: true,
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 8,
        ),
        children: [
          for (final tool in tools)
            _ToolRow(
              key: toolKey(tool.id),
              tool: tool,
              onTap: () => Navigator.of(context).pop(tool),
            ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.tool, required this.onTap, super.key});

  final DebugTool tool;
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
