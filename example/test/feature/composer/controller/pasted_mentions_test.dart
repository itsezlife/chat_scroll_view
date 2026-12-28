/// Whom a paste may mention: the server's to say, and nobody is trusted until
/// it did.
///
/// **Seam:** `PastedMentions` over a `MentionDirectory`.
library;

import 'package:chat_scroll_view_example/src/backend/mention_directory.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/pasted_mentions.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show TextRange;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/mention_directory_fake.dart';

const _chat = ChatId('chat');

const _ann = UserId(7);
const _bob = UserId(8);

final _text = RichText('@ann @bob', const [
  Entity(0, 4, EntityKind.mention('7')),
  Entity(5, 4, EntityKind.mention('8')),
]);

void main() {
  late MentionDirectory$Scripted directory;
  late ValueNotifier<bool> reachable;
  late List<String> trusted;

  void run(void Function(FakeAsync time, PastedMentions pasted) body) =>
      fakeAsync((time) {
        directory = MentionDirectory$Scripted();
        reachable = ValueNotifier(true);
        trusted = [];
        final pasted = PastedMentions(
          chat: _chat,
          directory: directory,
          reachable: reachable,
          trust: trusted.add,
        );
        body(time, pasted);
        pasted.dispose();
        reachable.dispose();
      });

  test('the users the server names are trusted, and no other', () {
    run((time, pasted) {
      pasted.check(_text, const TextRange(start: 0, end: 9));
      time.flushMicrotasks();
      final (:chat, :ids) = directory.checked.single;
      expect(chat, _chat);
      expect(ids, {_ann, _bob});
      expect(trusted, isEmpty);

      directory.verdicts.single.complete({_ann});
      time.flushMicrotasks();
      expect(trusted, ['7']);
    });
  });

  test('only what the paste put in is asked about', () {
    run((time, pasted) {
      pasted
        ..check(_text, const TextRange(start: 5, end: 9))
        ..check(const RichText.plain('hi'), const TextRange(start: 0, end: 2));
      time.flushMicrotasks();
      expect(directory.checked.single.ids, {_bob});
    });
  });

  test('an id that is no user\'s is asked about by nobody, and not '
      'trusted', () {
    run((time, pasted) {
      pasted.check(
        RichText('@ann', const [Entity(0, 4, EntityKind.mention('ann'))]),
        const TextRange(start: 0, end: 4),
      );
      time.flushMicrotasks();
      expect(directory.checked, isEmpty);
      expect(trusted, isEmpty);
    });
  });

  test('a server not reached is asked again as it is back', () {
    run((time, pasted) {
      pasted.check(_text, const TextRange(start: 0, end: 4));
      time.flushMicrotasks();
      reachable.value = false;
      directory.verdicts[0].completeError(const MentionsUnreachable());
      time.flushMicrotasks();
      expect(trusted, isEmpty);

      reachable.value = true;
      time.flushMicrotasks();
      directory.verdicts[1].complete({_ann});
      time.flushMicrotasks();
      expect(trusted, ['7']);
    });
  });

  test('a refusal trusts nobody, and is not asked again', () {
    run((time, pasted) {
      pasted.check(_text, const TextRange(start: 0, end: 4));
      time.flushMicrotasks();
      directory.verdicts[0].completeError(StateError('refused'));
      time.flushMicrotasks();
      reachable
        ..value = false
        ..value = true;
      time.flushMicrotasks();
      expect(trusted, isEmpty);
      expect(directory.checked, hasLength(1));
    });
  });

  test('an answer after the composer is gone trusts nobody', () {
    run((time, pasted) {
      pasted
        ..check(_text, const TextRange(start: 0, end: 4))
        ..dispose();
      directory.verdicts[0].complete({_ann});
      time.flushMicrotasks();
      expect(trusted, isEmpty);
    });
  });
}
