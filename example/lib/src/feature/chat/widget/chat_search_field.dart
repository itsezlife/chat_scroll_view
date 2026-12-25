import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_controller.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_search_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_header_motion.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart'
    show InputBorder, InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

/// The search field the chat's header shows over its middle pill while the
/// search is open, driven by the [ChatSearchController] in scope.
///
/// It takes the focus as it comes, raising the keyboard. A query runs when
/// it is submitted from the keyboard, not as it is typed. While there is
/// text, a clear button stands at its end, coming and going by a fade and
/// a grow from a turn of 45 degrees; while a query runs its X winds into a
/// turning ring ([clearGlyph]).
class ChatSearchField extends StatefulWidget {
  /// The field of the search in scope.
  const ChatSearchField({super.key});

  /// Key of the text field, for a test to type into.
  static const ValueKey<String> fieldKey = ValueKey<String>(
    'chat-search-field',
  );

  /// Key of the clear button.
  static const ValueKey<String> clearKey = ValueKey<String>(
    'chat-search-clear',
  );

  /// The field's font size.
  static const double fontSize = 18;

  /// The width of the clear button's cell at the field's end.
  static const double clearExtent = 48;

  /// The clear button's glyph: an X that winds into a turning ring while a
  /// query runs, and back once the ring has come round.
  static const ChromeCloseGlyph clearGlyph = ChromeCloseGlyph();

  @override
  State<ChatSearchField> createState() => _ChatSearchFieldState();
}

class _ChatSearchFieldState extends State<ChatSearchField>
    with SingleTickerProviderStateMixin {
  final TextEditingController _$text = TextEditingController();
  final FocusNode _$focus = FocusNode(debugLabel: 'chat search');
  late final AnimationController _$clear = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _$text.addListener(_onText);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _$focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _$text
      ..removeListener(_onText)
      ..dispose();
    _$focus.dispose();
    _$clear.dispose();
    super.dispose();
  }

  void _onText() {
    final shown = _$text.text.isNotEmpty;
    _$clear.duration = ChromeMotionScope.of(
      context,
    ).speed.scale(ChatHeaderMotion.clearButton.duration);
    if (shown) {
      unawaited(_$clear.forward());
    } else {
      unawaited(_$clear.reverse());
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final controller = context.controllerOf<ChatSearchController>();
    final style = ChromeTypography.of(context).copyWith(
      fontSize: ChatSearchField.fontSize,
      color: palette.onSurface,
      // A field's style that does not inherit names its baseline.
      textBaseline: TextBaseline.alphabetic,
    );
    return Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: ChatSearchField.fieldKey,
              controller: _$text,
              focusNode: _$focus,
              style: style,
              cursorColor: palette.onSurface,
              cursorWidth: 1.5,
              textInputAction: TextInputAction.search,
              onSubmitted: controller.submit,
              decoration: InputDecoration.collapsed(
                hintText: context.l10n.actionSearch,
                hintStyle: style.copyWith(color: palette.onSurfaceMuted),
              ).copyWith(border: InputBorder.none),
            ),
          ),
          SizedBox(
            width: ChatSearchField.clearExtent,
            child: _clearButton(
              palette,
              controller.select(
                (s) => s.maybeMap(searching: (_) => true, orElse: () => false),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _clearButton(ChromePalette palette, ValueListenable<bool> searching) =>
      AnimatedBuilder(
        animation: _$clear,
        builder: (context, child) {
          final t = ChatHeaderMotion.clearButton.curve.transform(_$clear.value);
          if (t == 0) return const SizedBox.shrink();
          return IgnorePointer(
            ignoring: _$clear.status == AnimationStatus.reverse,
            child: Opacity(
              opacity: t,
              child: Transform.rotate(
                angle: (1 - t) * math.pi / 4,
                child: Transform.scale(scale: t, child: child),
              ),
            ),
          );
        },
        child: Semantics(
          button: true,
          label: context.l10n.actionClear,
          excludeSemantics: true,
          child: ChromeInk(
            color: ChromeButtonInks.pressOf(palette),
            circleRadius: 20,
            onTap: () {
              _$text.clear();
              _$focus.requestFocus();
            },
            child: SizedBox(
              key: ChatSearchField.clearKey,
              width: ChatSearchField.clearExtent,
              height: ChatSearchField.clearExtent,
              child: Center(
                child: ValueListenableBuilder<bool>(
                  valueListenable: searching,
                  builder: (context, searching, _) => AnimatedChromeGlyph(
                    glyph: ChatSearchField.clearGlyph,
                    state: searching
                        ? ChromeCloseGlyphState.progress
                        : ChromeCloseGlyphState.close,
                    color: palette.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The panel that takes the composer's place while the search is open: a
/// glass island with where the chat stands among the results ("3 of 12",
/// "No results"), its words rolling as they change.
class ChatSearchPanel extends StatelessWidget {
  /// The panel of the search in scope.
  const ChatSearchPanel({super.key});

  /// The island's height.
  static const double height = 44;

  /// From the island's sides to the screen's.
  static const double sideInset = 7;

  /// Under the island, over the safe area or the keyboard.
  static const double bottomGap = 9;

  /// The words' start inside the island.
  static const double textInset = 18;

  /// What the panel says in [state], in [l10n]'s language: the active
  /// result's place, counted from the newest, among them all; nothing until
  /// a query has run.
  static String lineOf(ChatSearchState state, AppLocalizations l10n) =>
      state.maybeMap(
        populated: (s) =>
            l10n.chatSearchPlace(s.hits.length - s.index, s.hits.length),
        empty: (_) => l10n.chatSearchEmpty,
        orElse: () => '',
      );

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final controller = context.controllerOf<ChatSearchController>();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(sideInset, 0, sideInset, bottomGap),
      child: GlassSurface(
        material: GlassMaterial.island,
        cornerRadius: height / 2,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: textInset),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ValueListenableBuilder<String>(
                valueListenable: controller.select((s) => lineOf(s, l10n)),
                builder: (context, line, _) => ChromeRollingText(
                  text: line,
                  motion: ChatHeaderMotion.searchCountRoll,
                  split: ChromeRollingSplit.words,
                  align: ChromeRollingAlign.left,
                  // Under a right-to-left direction the line changes
                  // without rolling.
                  animate: Directionality.of(context) != TextDirection.rtl,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.onSurfaceMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
