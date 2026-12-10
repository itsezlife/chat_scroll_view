import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The delete's question per kind of chat (`ChatDeletePrompt`' table), the
/// dialog's answers, and the mute's choices.
const _confirm = ValueKey('chrome-alert-confirm');

void main() {
  ChatSummary chat(String id, {ChatKind kind = ChatKind.direct}) =>
      ChatSummary(chat: CachedChatId(id), title: id, kind: kind);
  bool isSaved(ChatSummary chat) => chat.chat.value == 'Saved';

  final ada = chat('Ada');
  final saved = chat('Saved');
  final team = chat('Team', kind: ChatKind.group);
  final channel = chat('News', kind: ChatKind.channel);

  group('ChatDeletePrompt', () {
    // Chats, form, checkbox, unticked, ticked (of the first chat).
    final rows = [
      (
        [ada],
        ChatDeleteForm.direct,
        true,
        ChatDeletion.forMe,
        ChatDeletion.forEveryone,
      ),
      (
        [saved],
        ChatDeleteForm.saved,
        false,
        ChatDeletion.forMe,
        ChatDeletion.forMe,
      ),
      (
        [team],
        ChatDeleteForm.group,
        false,
        ChatDeletion.leave,
        ChatDeletion.leave,
      ),
      (
        [channel],
        ChatDeleteForm.channel,
        false,
        ChatDeletion.leave,
        ChatDeletion.leave,
      ),
      (
        [ada, team],
        ChatDeleteForm.several,
        true,
        ChatDeletion.forMe,
        ChatDeletion.forEveryone,
      ),
      (
        [team, channel],
        ChatDeleteForm.several,
        false,
        ChatDeletion.leave,
        ChatDeletion.leave,
      ),
    ];
    for (final (chats, form, checkbox, unticked, ticked) in rows) {
      test('${chats.map((c) => c.title).join(', ')}: ${form.name}', () {
        final prompt = ChatDeletePrompt.of(chats, isSaved: isSaved);
        expect(prompt.form, form);
        expect(prompt.hasCheckbox, checkbox);
        expect(prompt.deletionOf(chats.first, ticked: false), unticked);
        expect(prompt.deletionOf(chats.first, ticked: true), ticked);
      });
    }

    test('no chats is refused', () {
      expect(() => ChatDeletePrompt.of(const []), throwsArgumentError);
    });
  });

  Widget host(Widget child) => MaterialApp(
    builder: (context, navigator) => ChromeThemeScope(
      palette: const ChromePalette.light(),
      child: ChromeStringsScope(
        strings: ChromeStringsPresets.english,
        child: navigator!,
      ),
    ),
    home: Scaffold(body: child),
  );

  Future<Map<ChatSummary, ChatDeletion>?> ask(
    WidgetTester tester,
    ChatDeletePrompt prompt, {
    required Future<void> Function() answer,
  }) async {
    Map<ChatSummary, ChatDeletion>? answered;
    var done = false;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              answered = await ChatDeleteDialog.show(context, prompt);
              done = true;
            },
            child: const Text('ask'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    await answer();
    await tester.pumpAndSettle();
    expect(done, isTrue);
    return answered;
  }

  testWidgets('a direct chat: the reference\'s words; ticked deletes for '
      'both', (tester) async {
    final answer = await ask(
      tester,
      ChatDeletePrompt.of([ada]),
      answer: () async {
        expect(find.text('Delete Chat'), findsNWidgets(2));
        expect(
          find.text(
            'Are you sure you want to delete the chat with Ada?',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(find.text('Also delete for Ada'), findsOneWidget);
        expectChromeText(tester, within: find.byType(ChromeAlert));
        await tester.tap(find.byKey(ChromeAlert.checkKey));
        await tester.pump();
        // A burst of taps answers once.
        await tester.tap(find.byKey(_confirm));
        await tester.tap(find.byKey(_confirm), warnIfMissed: false);
      },
    );
    expect(answer, {ada: ChatDeletion.forEveryone});
  });

  testWidgets('a channel: leave; cancel answers null', (tester) async {
    final answer = await ask(
      tester,
      ChatDeletePrompt.of([channel]),
      answer: () async {
        expect(find.text('Leave Channel'), findsOneWidget);
        expect(find.text('Leave channel'), findsOneWidget);
        expect(find.byKey(ChromeAlert.checkKey), findsNothing);
        await tester.tap(find.text('Cancel'));
      },
    );
    expect(answer, isNull);
  });

  testWidgets('a group: delete and leave', (tester) async {
    final answer = await ask(
      tester,
      ChatDeletePrompt.of([team]),
      answer: () async {
        expect(find.text('Leave Group'), findsOneWidget);
        await tester.tap(find.byKey(_confirm));
      },
    );
    expect(answer, {team: ChatDeletion.leave});
  });

  testWidgets('the saved chat: its avatar is the bookmark, not initials', (
    tester,
  ) async {
    final answer = await ask(
      tester,
      ChatDeletePrompt.of([saved], isSaved: isSaved),
      answer: () async {
        final avatar = find.descendant(
          of: find.byType(ChromeAlert),
          matching: find.byType(ChatAvatar),
        );
        expect(
          find.descendant(of: avatar, matching: find.byType(ChromeIcon)),
          findsOneWidget,
        );
        expect(
          tester
              .widget<ChromeIcon>(
                find.descendant(of: avatar, matching: find.byType(ChromeIcon)),
              )
              .size,
          ChatAvatar.alertSavedIconSize,
        );
        expect(find.text(ChatAvatar.initialsOf('Saved')), findsNothing);
        await tester.tap(find.byKey(_confirm));
      },
    );
    expect(answer, {saved: ChatDeletion.forMe});
  });

  testWidgets('several: each chat as its kind', (tester) async {
    final answer = await ask(
      tester,
      ChatDeletePrompt.of([ada, saved, team], isSaved: isSaved),
      answer: () async {
        expect(find.text('Delete 3 chats'), findsOneWidget);
        await tester.tap(find.byKey(_confirm));
      },
    );
    expect(answer, {
      ada: ChatDeletion.forMe,
      saved: ChatDeletion.forMe,
      team: ChatDeletion.leave,
    });
  });

  testWidgets('mute choices: an hour, eight hours, two days, for good', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 9, 12);
    ChatMute? picked;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await ChatMuteChoices.show(context, now: now),
            child: const Text('mute'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mute'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Mute for 1 hour'), findsOneWidget);
    expect(find.text('Mute for 2 days'), findsOneWidget);
    expectChromeText(tester, within: find.byType(ChatMuteChoices));
    await tester.tap(find.byKey(ChatMuteChoices.choiceKey(1)));
    await tester.pumpAndSettle();
    expect(picked, ChatMute.until(now.add(const Duration(hours: 8))));

    await tester.tap(find.text('mute'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disable'));
    await tester.pumpAndSettle();
    expect(picked, ChatMute.forever);
  });
  testWidgets('mute choices: a pull down closes the sheet, picking nothing', (
    tester,
  ) async {
    var answered = false;
    ChatMute? picked;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked = await ChatMuteChoices.show(context);
              answered = true;
            },
            child: const Text('mute'),
          ),
        ),
      ),
    );
    for (final from in ['Mute for 8 hours', 'Notifications']) {
      answered = false;
      await tester.tap(find.text('mute'));
      await tester.pumpAndSettle();
      await tester.drag(find.text(from), const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(find.byType(ChatMuteChoices), findsNothing, reason: from);
      expect(answered, isTrue);
      expect(picked, isNull);
    }
  });
}
