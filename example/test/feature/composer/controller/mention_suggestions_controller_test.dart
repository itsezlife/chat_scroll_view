/// What the composer's suggestion panel holds as the user types and the server
/// answers, slowly, out of turn or not at all.
///
/// **Seam:** `MentionSuggestionsController` over a `MentionDirectory`, the
/// composer's query and whether the server is reached.
library;

import 'package:chat_composer/chat_composer.dart' show ComposerInputQuery;
import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/mention_suggestions_controller.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/mention_token.dart';
import 'package:content_model/content_model.dart' show PageToken;
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show TextRange;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mention_directory_fake.dart';

const _chat = ChatId('chat');

void main() {
  late MentionDirectory$Scripted directory;
  late ValueNotifier<ComposerInputQuery?> query;
  late ValueNotifier<bool> reachable;

  void run(
    void Function(FakeAsync time, MentionSuggestionsController panel) body,
  ) => fakeAsync((time) {
    directory = MentionDirectory$Scripted();
    query = ValueNotifier(null);
    reachable = ValueNotifier(true);
    final panel = MentionSuggestionsController(
      chat: _chat,
      directory: directory,
      query: query,
      reachable: reachable,
    );
    body(time, panel);
    panel.dispose();
    query.dispose();
    reachable.dispose();
    time.flushTimers();
  });

  void type(String prefix) => query.value = ComposerInputQuery(
    kind: MentionToken.username.query,
    text: prefix,
    range: TextRange(start: 0, end: prefix.length + 1),
  );

  List<String> labelsOf(MentionSuggestionsController panel) => [
    for (final item in panel.state.data.items) item.label,
  ];

  test('an opened token asks the chat at once, and the answer shows', () {
    run((time, panel) {
      type('');
      time.flushMicrotasks();
      expect(directory.asked, [(chat: _chat, prefix: '', after: null)]);
      expect(panel.state.isProcessing, isTrue);

      directory.answer(0, ['alan', 'boris']);
      time.flushMicrotasks();
      expect(panel.state.isIdle, isTrue);
      expect(labelsOf(panel), ['@alan', '@boris']);
    });
  });

  test('typing on asks once, after the pause', () {
    run((time, panel) {
      type('');
      time.flushMicrotasks();
      for (final prefix in ['a', 'al', 'ali']) {
        type(prefix);
        time.elapse(MentionSuggestionsController.debounce ~/ 2);
      }
      expect(directory.asked, hasLength(1));

      time.elapse(MentionSuggestionsController.debounce);
      expect([for (final asked in directory.asked) asked.prefix], ['', 'ali']);
    });
  });

  test('what fits of the last answer stands until the new one', () {
    run((time, panel) {
      type('');
      time.flushMicrotasks();
      directory.answer(0, ['alan', 'boris']);
      time.flushMicrotasks();

      type('a');
      expect(labelsOf(panel), ['@alan']);
      expect(panel.state.isProcessing, isTrue);

      time.elapse(MentionSuggestionsController.debounce);
      directory.answer(1, ['alan', 'alice']);
      time.flushMicrotasks();
      expect(labelsOf(panel), ['@alan', '@alice']);
    });
  });

  test('an answer to an earlier prefix is dropped', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      type('b');
      time.elapse(MentionSuggestionsController.debounce);
      directory.answer(1, ['boris']);
      time.flushMicrotasks();

      directory.answer(0, ['alan']);
      time.flushMicrotasks();

      expect(labelsOf(panel), ['@boris']);
    });
  });

  test('an answer after the token closed opens nothing', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      query.value = null;
      directory.answer(0, ['alan']);
      time.elapse(const Duration(seconds: 1));

      expect(panel.state.data.query, isNull);
      expect(labelsOf(panel), isEmpty);
      expect(panel.state.isIdle, isTrue);
    });
  });

  test('a prefix gone back to shows its answer, and asks nothing', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      directory.answer(0, ['alan']);
      time.flushMicrotasks();
      type('ab');
      time.elapse(MentionSuggestionsController.debounce);
      directory.answer(1, []);
      time.flushMicrotasks();

      type('a');
      expect(labelsOf(panel), ['@alan']);
      expect(panel.state.isIdle, isTrue);
      time.elapse(const Duration(seconds: 1));
      expect(directory.asked, hasLength(2));
    });
  });

  test('a slow server is told of only once it is slow', () {
    run((time, panel) {
      type('a');
      time.elapse(
        MentionSuggestionsController.slowAfter -
            const Duration(milliseconds: 1),
      );
      expect(panel.state.data.isSlow, isFalse);
      time.elapse(const Duration(milliseconds: 1));
      expect(panel.state.data.isSlow, isTrue);

      directory.answer(0, ['alan']);
      time.flushMicrotasks();
      expect(panel.state.data.isSlow, isFalse);
      expect(labelsOf(panel), ['@alan']);
    });
  });

  test('a server not reached fails, and is asked again as it is back', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      reachable.value = false;
      directory.answers[0].completeError(const MentionsUnreachable());
      time.flushMicrotasks();
      expect(panel.state.isFailed, isTrue);
      expect(panel.state.error, isA<MentionsUnreachable>());

      reachable.value = true;
      time.flushMicrotasks();
      directory.answer(1, ['alan']);
      time.flushMicrotasks();
      expect(labelsOf(panel), ['@alan']);
      expect(panel.state.isIdle, isTrue);
    });
  });

  test('a refusal is asked again by hand, once for a burst of taps', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      directory.answers[0].completeError(StateError('refused'));
      time.flushMicrotasks();
      expect(panel.state.isFailed, isTrue);

      // The server is back, and that is not what it said.
      reachable
        ..value = false
        ..value = true;
      time.flushMicrotasks();
      expect(directory.asked, hasLength(1));

      panel
        ..retry()
        ..retry()
        ..retry();
      time.flushMicrotasks();
      expect(directory.asked, hasLength(2));
    });
  });

  test('a failure keeps what there is', () {
    run((time, panel) {
      type('');
      time.flushMicrotasks();
      directory.answer(0, ['alan', 'boris']);
      time.flushMicrotasks();
      type('a');
      time.elapse(MentionSuggestionsController.debounce);
      directory.answers[1].completeError(const MentionsUnreachable());
      time.flushMicrotasks();

      expect(panel.state.isFailed, isTrue);
      expect(labelsOf(panel), ['@alan']);
    });
  });

  test('the next page is asked once, and joins the first', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      directory.answer(0, ['alan'], next: 'two');
      time.flushMicrotasks();

      panel
        ..loadMore()
        ..loadMore();
      time.flushMicrotasks();
      expect(directory.asked.skip(1), [
        (chat: _chat, prefix: 'a', after: const PageToken('two')),
      ]);
      directory.answer(1, ['alice']);
      time.flushMicrotasks();
      expect(labelsOf(panel), ['@alan', '@alice']);
      panel.loadMore();
      time.flushMicrotasks();
      expect(directory.asked, hasLength(2));
    });
  });

  test('a next page that failed is asked again at the next reach for it', () {
    run((time, panel) {
      type('a');
      time.flushMicrotasks();
      directory.answer(0, ['alan'], next: 'two');
      time.flushMicrotasks();
      panel.loadMore();
      time.flushMicrotasks();
      directory.answers[1].completeError(const MentionsUnreachable());
      time.flushMicrotasks();
      expect(labelsOf(panel), ['@alan']);
      expect(panel.state.isFailed, isFalse);

      panel.loadMore();
      time.flushMicrotasks();
      expect(directory.asked, hasLength(3));
    });
  });
}
