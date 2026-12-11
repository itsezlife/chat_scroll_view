import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import 'chat_list_support.dart';

/// Which swipe a row offers, one row per rule of `ChatSwipeActionOf`'s
/// table, and the policy presets.
void main() {
  final saved = chat(0, title: 'Saved');
  final actionPolicy = ChatListActionPolicy(
    isSaved: (summary) => summary.chat == saved.chat,
  );

  const archive = ChatSwipeOffer(ChatSwipeForm.archive, ChatSwipeCommit.flyOut);
  const unarchive = ChatSwipeOffer(
    ChatSwipeForm.unarchive,
    ChatSwipeCommit.flyOut,
  );
  ChatSwipeOffer back(ChatSwipeForm form) =>
      ChatSwipeOffer(form, ChatSwipeCommit.springBack);

  // Name, setting, place, folders, chat, offer.
  final rows =
      <
        (
          String,
          ChatSwipeAction,
          ChatSwipePlace,
          bool,
          ChatSummary,
          ChatSwipeOffer?,
        )
      >[
        (
          'none offers nothing',
          ChatSwipeAction.none,
          ChatSwipePlace.main,
          false,
          chat(1),
          null,
        ),
        (
          'none offers nothing in the archive',
          ChatSwipeAction.none,
          ChatSwipePlace.archive,
          false,
          chat(1, folder: ChatFolder.archive),
          null,
        ),
        for (final action in [
          ChatSwipeAction.archive,
          ChatSwipeAction.pin,
          ChatSwipeAction.read,
          ChatSwipeAction.mute,
          ChatSwipeAction.delete,
          ChatSwipeAction.changeFolder,
        ])
          (
            'in the archive ${action.name} is unarchive',
            action,
            ChatSwipePlace.archive,
            false,
            chat(1, folder: ChatFolder.archive, unread: 3, muted: true),
            unarchive,
          ),
        (
          'change folder with folders is the pager',
          ChatSwipeAction.changeFolder,
          ChatSwipePlace.main,
          true,
          chat(1),
          null,
        ),
        (
          'change folder with folders is the pager in a folder',
          ChatSwipeAction.changeFolder,
          ChatSwipePlace.filter,
          true,
          chat(1),
          null,
        ),
        (
          'change folder without folders archives',
          ChatSwipeAction.changeFolder,
          ChatSwipePlace.main,
          false,
          chat(1),
          archive,
        ),
        (
          'archive on the saved chat: none',
          ChatSwipeAction.archive,
          ChatSwipePlace.main,
          false,
          saved,
          null,
        ),
        (
          'archive in a folder: the pager',
          ChatSwipeAction.archive,
          ChatSwipePlace.filter,
          true,
          chat(1),
          null,
        ),
        (
          'archive in an unread folder: the pager',
          ChatSwipeAction.archive,
          ChatSwipePlace.unreadFilter,
          true,
          chat(1, unread: 1),
          null,
        ),
        (
          'archive in the main list flies out',
          ChatSwipeAction.archive,
          ChatSwipePlace.main,
          true,
          chat(1),
          archive,
        ),
        (
          'pin a chat not pinned',
          ChatSwipeAction.pin,
          ChatSwipePlace.main,
          false,
          chat(1),
          back(ChatSwipeForm.pin),
        ),
        (
          'unpin a pinned chat',
          ChatSwipeAction.pin,
          ChatSwipePlace.filter,
          true,
          chat(1, pinned: 0),
          back(ChatSwipeForm.unpin),
        ),
        (
          'pin the saved chat',
          ChatSwipeAction.pin,
          ChatSwipePlace.main,
          false,
          saved,
          back(ChatSwipeForm.pin),
        ),
        (
          'read an unread chat',
          ChatSwipeAction.read,
          ChatSwipePlace.main,
          false,
          chat(1, unread: 2),
          back(ChatSwipeForm.read),
        ),
        (
          'read a chat marked unread',
          ChatSwipeAction.read,
          ChatSwipePlace.main,
          false,
          chat(1, markedUnread: true),
          back(ChatSwipeForm.read),
        ),
        (
          'mark a read chat unread',
          ChatSwipeAction.read,
          ChatSwipePlace.main,
          false,
          chat(1),
          back(ChatSwipeForm.unread),
        ),
        (
          'read in an unread folder flies out',
          ChatSwipeAction.read,
          ChatSwipePlace.unreadFilter,
          true,
          chat(1, unread: 1),
          const ChatSwipeOffer(ChatSwipeForm.read, ChatSwipeCommit.flyOut),
        ),
        (
          'unread in an unread folder springs back',
          ChatSwipeAction.read,
          ChatSwipePlace.unreadFilter,
          true,
          chat(1),
          back(ChatSwipeForm.unread),
        ),
        (
          'mute a chat',
          ChatSwipeAction.mute,
          ChatSwipePlace.main,
          false,
          chat(1),
          back(ChatSwipeForm.mute),
        ),
        (
          'unmute a muted chat',
          ChatSwipeAction.mute,
          ChatSwipePlace.main,
          false,
          chat(1, muted: true),
          back(ChatSwipeForm.unmute),
        ),
        (
          'delete',
          ChatSwipeAction.delete,
          ChatSwipePlace.filter,
          true,
          chat(1),
          back(ChatSwipeForm.delete),
        ),
        (
          'delete the saved chat',
          ChatSwipeAction.delete,
          ChatSwipePlace.main,
          false,
          saved,
          back(ChatSwipeForm.delete),
        ),
      ];

  for (final (name, action, place, filters, summary, offer) in rows) {
    test(name, () {
      expect(
        ChatSwipeActionOf.chat(
          summary,
          action: action,
          place: place,
          filters: filters,
          policy: actionPolicy,
        ),
        offer,
      );
    });
  }

  group('the archive row', () {
    final archiveRows =
        <(String, ChatSwipeAction, bool, bool, ChatSwipeOffer?)>[
          ('none', ChatSwipeAction.none, false, false, null),
          (
            'change folder with folders',
            ChatSwipeAction.changeFolder,
            false,
            true,
            null,
          ),
          (
            'pinned: hide, fly out',
            ChatSwipeAction.mute,
            false,
            false,
            const ChatSwipeOffer(
              ChatSwipeForm.hideArchive,
              ChatSwipeCommit.flyOut,
            ),
          ),
          (
            'change folder without folders: hide',
            ChatSwipeAction.changeFolder,
            false,
            false,
            const ChatSwipeOffer(
              ChatSwipeForm.hideArchive,
              ChatSwipeCommit.flyOut,
            ),
          ),
          (
            'hidden: pin, spring back',
            ChatSwipeAction.archive,
            true,
            false,
            const ChatSwipeOffer(
              ChatSwipeForm.pinArchive,
              ChatSwipeCommit.springBack,
            ),
          ),
        ];
    for (final (name, action, hidden, filters, offer) in archiveRows) {
      test(name, () {
        expect(
          ChatSwipeActionOf.archiveRow(
            action: action,
            hidden: hidden,
            filters: filters,
          ),
          offer,
        );
      });
    }
  });

  group("the pager's drag (rule 2), the other side of the table", () {
    // Setting, place, folders, the pager swipes.
    const pagerRows = <(ChatSwipeAction, ChatSwipePlace, bool, bool)>[
      (ChatSwipeAction.changeFolder, ChatSwipePlace.main, true, true),
      (ChatSwipeAction.changeFolder, ChatSwipePlace.filter, true, true),
      (ChatSwipeAction.changeFolder, ChatSwipePlace.main, false, false),
      (ChatSwipeAction.archive, ChatSwipePlace.main, true, false),
      (ChatSwipeAction.archive, ChatSwipePlace.filter, true, true),
      (ChatSwipeAction.archive, ChatSwipePlace.unreadFilter, true, true),
      (ChatSwipeAction.pin, ChatSwipePlace.main, true, false),
      (ChatSwipeAction.read, ChatSwipePlace.filter, true, false),
      (ChatSwipeAction.mute, ChatSwipePlace.unreadFilter, true, false),
      (ChatSwipeAction.delete, ChatSwipePlace.filter, true, false),
      (ChatSwipeAction.none, ChatSwipePlace.main, true, true),
      (ChatSwipeAction.none, ChatSwipePlace.main, false, false),
      (ChatSwipeAction.changeFolder, ChatSwipePlace.archive, true, false),
    ];
    for (final (action, place, filters, pages) in pagerRows) {
      test('${action.name} in ${place.name}, folders $filters: '
          '${pages ? 'the pager' : 'not the pager'}', () {
        expect(
          ChatSwipeActionOf.pagerSwipes(
            action: action,
            place: place,
            filters: filters,
          ),
          pages,
        );
      });
    }

    test('where the pager takes the drag no row offers a swipe', () {
      final plain = chat(5);
      for (final (action, place, filters, pages) in pagerRows) {
        if (!pages) continue;
        expect(
          ChatSwipeActionOf.chat(
            plain,
            action: action,
            place: place,
            filters: filters,
          ),
          isNull,
          reason: '${action.name} in ${place.name}',
        );
      }
    });
  });

  group('policy', () {
    test('presets per platform', () {
      expect(
        ChatListSwipePolicy.forPlatform(TargetPlatform.android),
        ChatListSwipePolicy.$Android,
      );
      expect(
        ChatListSwipePolicy.forPlatform(TargetPlatform.iOS),
        ChatListSwipePolicy.$IOS,
      );
      expect(
        ChatListSwipePolicy.forPlatform(TargetPlatform.macOS),
        ChatListSwipePolicy.$Desktop,
      );
      expect(
        ChatListSwipePolicy.forPlatform(TargetPlatform.windows).trackpad,
        isTrue,
      );
    });

    test('the web picks by width and input class, never desktop', () {
      for (final platform in TargetPlatform.values) {
        expect(
          ChatListSwipePolicy.forPlatform(platform, web: true),
          ChatListSwipePolicy.$Android,
        );
        expect(
          ChatListSwipePolicy.forPlatform(platform, web: true, touch: false),
          ChatListSwipePolicy.none,
        );
        expect(
          ChatListSwipePolicy.forPlatform(platform, web: true, compact: false),
          ChatListSwipePolicy.none,
        );
      }
    });

    test('default action', () {
      const android = ChatListSwipePolicy.$Android;
      expect(android.defaultAction(filters: false), ChatSwipeAction.archive);
      expect(
        android.defaultAction(filters: true),
        ChatSwipeAction.changeFolder,
      );
      expect(
        ChatListSwipePolicy.$Desktop.defaultAction(filters: false),
        ChatSwipeAction.none,
      );
      expect(
        ChatListSwipePolicy.none.defaultAction(filters: true),
        ChatSwipeAction.none,
      );
    });
  });
}
