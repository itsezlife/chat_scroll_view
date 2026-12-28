import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

const _strings = EnglishNoticeStrings();

MessageNotice _notice(ChatKind kind, {MessagePreview? preview}) =>
    MessageNotice(
      chat: const CachedChatId('c'),
      messageId: 1,
      sender: const NoticeSender(name: 'Anna'),
      chatTitle: 'Team',
      chatKind: kind,
      date: DateTime.utc(2026),
      preview: preview ?? MessagePreview.text('hi'),
    );

void main() {
  group('title and body per form', () {
    final cases = <(NoticeTitleForm, ChatKind), NoticeText>{
      (NoticeTitleForm.android, ChatKind.direct): const NoticeText(
        title: 'Anna',
        body: 'hi',
      ),
      (NoticeTitleForm.android, ChatKind.group): const NoticeText(
        title: 'Team',
        body: 'hi',
      ),
      (NoticeTitleForm.android, ChatKind.channel): const NoticeText(
        title: 'Team',
        body: 'hi',
      ),
      (NoticeTitleForm.apple, ChatKind.direct): const NoticeText(
        title: 'Anna',
        body: 'hi',
      ),
      (NoticeTitleForm.apple, ChatKind.group): const NoticeText(
        title: 'Team',
        body: 'Anna: hi',
      ),
      (NoticeTitleForm.apple, ChatKind.channel): const NoticeText(
        title: 'Team',
        body: 'hi',
      ),
      (NoticeTitleForm.desktop, ChatKind.direct): const NoticeText(
        title: 'Team',
        body: 'hi',
      ),
      (NoticeTitleForm.desktop, ChatKind.group): const NoticeText(
        title: 'Team',
        body: 'Anna: hi',
      ),
      (NoticeTitleForm.desktop, ChatKind.channel): const NoticeText(
        title: 'Team',
        body: 'hi',
      ),
      (NoticeTitleForm.web, ChatKind.direct): const NoticeText(
        title: 'Anna',
        body: 'hi',
      ),
      (NoticeTitleForm.web, ChatKind.group): const NoticeText(
        title: 'Anna @ Team',
        body: 'hi',
      ),
      (NoticeTitleForm.web, ChatKind.channel): const NoticeText(
        title: 'Team',
        body: 'hi',
      ),
    };
    for (final MapEntry(key: (form, kind), value: expected) in cases.entries) {
      test('${form.name}, ${kind.name}', () {
        expect(
          NoticeText.of(_notice(kind), strings: _strings, form: form),
          expected,
        );
      });
    }
  });

  group('the words', () {
    final cases = <String, (MessagePreview?, String)>{
      'text': (MessagePreview.text('hello'), 'hello'),
      'hidden': (null, 'New message'),
      'empty text': (MessagePreview.text(''), 'New message'),
      'photo without caption': (
        const MessagePreview(kind: MessagePreviewKind.photo),
        'Photo',
      ),
      'three photos': (
        const MessagePreview(kind: MessagePreviewKind.photo, count: 3),
        '3 photos',
      ),
      'photo with caption': (
        const MessagePreview(
          kind: MessagePreviewKind.photo,
          text: RichText.plain('look'),
        ),
        'look',
      ),
      'sticker': (
        const MessagePreview(kind: MessagePreviewKind.sticker, emoji: '😀'),
        '😀 Sticker',
      ),
      'file by name': (
        const MessagePreview(kind: MessagePreviewKind.file, fileName: 'a.pdf'),
        'a.pdf',
      ),
      'voice': (
        const MessagePreview(kind: MessagePreviewKind.voice),
        'Voice message',
      ),
      'photo to be opened once': (
        const MessagePreview(kind: MessagePreviewKind.photo, viewOnce: true),
        'Self-destructing photo',
      ),
      'video to be opened once': (
        const MessagePreview(kind: MessagePreviewKind.video, viewOnce: true),
        'Self-destructing video',
      ),
      'voice to be opened once': (
        const MessagePreview(kind: MessagePreviewKind.voice, viewOnce: true),
        'One-time voice message',
      ),
      'round video to be opened once': (
        const MessagePreview(
          kind: MessagePreviewKind.roundVideo,
          viewOnce: true,
        ),
        'One-time video message',
      ),
      'voice gone once it was opened': (
        const MessagePreview(
          kind: MessagePreviewKind.voice,
          text: RichText.plain('listen'),
          viewOnce: true,
        ).toSpent(),
        'Expired voice message',
      ),
      'poll question': (
        const MessagePreview(
          kind: MessagePreviewKind.poll,
          text: RichText.plain('Lunch?'),
        ),
        'Lunch?',
      ),
      'service': (
        const MessagePreview(
          kind: MessagePreviewKind.service,
          text: RichText.plain('Anna joined'),
        ),
        'Anna joined',
      ),
    };
    for (final MapEntry(key: name, value: (preview, words)) in cases.entries) {
      test(name, () => expect(NoticeText.bodyOf(preview, _strings), words));
    }
  });

  test('a recording opened once is named as such in every form but one', () {
    final notice = _notice(
      ChatKind.direct,
      preview: const MessagePreview(
        kind: MessagePreviewKind.voice,
        viewOnce: true,
      ),
    );
    expect(
      {
        for (final form in NoticeTitleForm.values)
          form: NoticeText.of(notice, strings: _strings, form: form).body,
      },
      {
        NoticeTitleForm.android: 'One-time voice message',
        NoticeTitleForm.apple: 'Voice message',
        NoticeTitleForm.desktop: 'One-time voice message',
        NoticeTitleForm.web: 'One-time voice message',
      },
    );
  });

  test('the summary line', () {
    expect(_strings.summary(5, 2), '5 new messages from 2 chats');
    expect(_strings.summary(1, 1), '1 new message from 1 chat');
  });
}
