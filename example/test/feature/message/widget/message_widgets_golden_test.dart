// ignore_for_file: implementation_imports
@Tags(<String>['golden'])
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/date_separator.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';

// Baselines are the CI runner's (golden_baseline); regenerate with
// `scripts/goldens --update`.

ChatMessage$User _msg({
  required String sender,
  required String content,
  int id = 0,
  DateTime? when,
}) => ChatMessage$User(
  id: id,
  sender: sender,
  createdAt: when ?? DateTime(2026, 5, 29, 14, 15),
  updatedAt: when ?? DateTime(2026, 5, 29, 14, 15),
  content: content,
);

/// Wrap [child] in a fixed-size dark background so golden images don't drift
/// when the surrounding theme changes.
Widget _box({
  required Widget child,
  double width = 400,
  double height = 120,
  Locale? locale,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => ChromeThemeScope(
    palette: const ChromePalette.dark(),
    child: MessageTokensScope(tokens: MessageTokens.dark, child: child!),
  ),

  debugShowCheckedModeBanner: false,
  theme: ThemeData.dark(useMaterial3: true),
  home: Scaffold(
    backgroundColor: const Color(0xFF121215),
    body: Center(
      child: SizedBox(width: width, height: height, child: child),
    ),
  ),
);

void main() {
  useGoldenBaselines(
    'test/feature/message/widget/message_widgets_golden_test.dart',
  );
  // Goldens sit next to this file, also when test/unit_test.dart runs it.
  group('message widget goldens', () {
    testWidgets('incoming message bubble', (tester) async {
      await tester.pumpWidget(
        _box(
          child: MessageBubble(
            isOutgoing: false,
            message: _msg(sender: 'aliceR', content: 'hey, how are you?'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MessageBubble),
        matchesGoldenFile('goldens/bubble_incoming.png'),
      );
    });

    testWidgets('outgoing message bubble (team member sender)', (tester) async {
      await tester.pumpWidget(
        _box(
          child: MessageBubble(
            isOutgoing: true,
            message: _msg(
              sender: 'Hixie',
              content: 'sounds good — merging now',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MessageBubble),
        matchesGoldenFile('goldens/bubble_outgoing.png'),
      );
    });

    testWidgets('shimmer placeholder', (tester) async {
      await tester.pumpWidget(_box(child: const MessageSkeleton()));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MessageSkeleton),
        matchesGoldenFile('goldens/shimmer.png'),
      );
    });

    testWidgets('chunk-error tile (first attempt)', (tester) async {
      await tester.pumpWidget(
        _box(
          height: 80,
          child: ChunkErrorTile(firstId: 192, lastId: 255, onRetry: () {}),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(ChunkErrorTile),
        matchesGoldenFile('goldens/chunk_error.png'),
      );
    });

    testWidgets('chunk-error tile (third attempt — copy widens)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _box(
          height: 80,
          child: ChunkErrorTile(
            firstId: 192,
            lastId: 255,
            attempt: 3,
            onRetry: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(ChunkErrorTile),
        matchesGoldenFile('goldens/chunk_error_retried.png'),
      );
    });

    testWidgets('empty state', (tester) async {
      await tester.pumpWidget(_box(height: 200, child: const ChatEmptyState()));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(ChatEmptyState),
        matchesGoldenFile('goldens/empty_state.png'),
      );
    });

    testWidgets('initial loading skeleton', (tester) async {
      await tester.pumpWidget(_box(height: 600, child: const ChatSkeleton()));
      // The skeleton hosts a CircularProgressIndicator — an unbounded
      // animation, so `pumpAndSettle` would loop forever. One frame is
      // enough to snapshot a deterministic state.
      await tester.pump();
      await expectLater(
        find.byType(ChatSkeleton),
        matchesGoldenFile('goldens/initial_skeleton.png'),
      );
    });

    testWidgets('date separator pill', (tester) async {
      await tester.pumpWidget(
        // The baseline is in Russian.
        _box(
          height: 56,
          locale: const Locale('ru'),
          child: DateSeparator(date: DateTime(2026, 5, 29)),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(DateSeparator),
        matchesGoldenFile('goldens/date_separator.png'),
      );
    });

    testWidgets('bubble run-grouping: subsequent message in a run', (
      tester,
    ) async {
      // Same sender mid-run → no avatar, no sender label, clustered outer
      // corners (near radius) on both top and bottom.
      await tester.pumpWidget(
        _box(
          child: MessageBubble(
            isOutgoing: false,
            message: _msg(sender: 'aliceR', content: 'one more thought…'),
            runLayout: const MessageRunLayout(
              isFirstInSenderRun: false,
              isLastInSenderRun: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MessageBubble),
        matchesGoldenFile('goldens/bubble_run_continuation.png'),
      );
    });
  });
}
