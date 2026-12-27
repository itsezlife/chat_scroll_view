/// The rules under the media's gestures, as plain values: what a tap on
/// each part does per platform, the per-item actions protection allows,
/// the semantics label, and the chat state's origin lookup.
///
/// **Seam:** `MediaGesturePolicy.actionOf`, `MediaItemAction
/// .allowedItemActions` over `ChatProtection`, the media strings' `label`
/// and `MessageMediaState.rectOf`.
library;

import 'dart:ui' show PointerDeviceKind, Rect;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/gesture/media_semantics_labels.dart';
import 'package:mpx_core/mpx_core.dart';

MediaItem _item(MediaItemKind kind) => MediaItem(
  id: const MediaItemId('a'),
  kind: kind,
  descriptor: const ContentDescriptor(key: ContentKey.document('doc-a')),
);

const _waiting = AssetLoadState(
  stage: AssetStage.none,
  transfer: AssetTransfer.awaitingUser(),
);
const _loading = AssetLoadState(
  stage: AssetStage.preview,
  transfer: AssetTransfer.receiving(10, 100),
);
const _failed = AssetLoadState(
  stage: AssetStage.preview,
  transfer: AssetTransfer.failed(AssetFailureKind.transient),
);
const _shown = AssetLoadState(stage: AssetStage.full);
const _sending = AssetLoadState(
  stage: AssetStage.full,
  transfer: AssetTransfer.sending(10, 100),
);
const _sent = AssetLoadState(
  stage: AssetStage.full,
  transfer: AssetTransfer.sent,
);

void main() {
  group('actionOf', () {
    test('android: a loading picture opens the viewer; the status control '
        'cancels, downloads, retries', () {
      const policy = MediaGesturePolicy.android();
      expect(
        policy.actionOf(MediaPart.content, _loading),
        MediaPartAction.openViewer,
      );
      expect(
        policy.actionOf(MediaPart.status, _loading),
        MediaPartAction.cancel,
      );
      expect(
        policy.actionOf(MediaPart.status, _waiting),
        MediaPartAction.download,
      );
      expect(
        policy.actionOf(MediaPart.status, _failed),
        MediaPartAction.download,
      );
      expect(
        policy.actionOf(MediaPart.content, _shown),
        MediaPartAction.openViewer,
      );
    });

    for (final policy in const [
      MediaGesturePolicy.ios(),
      MediaGesturePolicy.desktop(),
    ]) {
      test('${policy.loadingTap.name}: the content cancels a load', () {
        expect(
          policy.actionOf(MediaPart.content, _loading),
          MediaPartAction.cancel,
        );
        expect(
          policy.actionOf(MediaPart.content, _waiting),
          MediaPartAction.openViewer,
        );
      });
    }

    test('a row that plays: its control and the rest of the row do what the '
        'control shows', () {
      for (final (icon, action) in const [
        (MediaStatusIcon.play, MediaPartAction.toggle),
        (MediaStatusIcon.pause, MediaPartAction.toggle),
        (MediaStatusIcon.download, MediaPartAction.download),
        (MediaStatusIcon.none, MediaPartAction.none),
      ]) {
        for (final part in [MediaPart.control, MediaPart.content]) {
          expect(
            const MediaGesturePolicy.android().actionOf(
              part,
              _waiting,
              fileRow: true,
              control: MediaStatus.icon(icon),
            ),
            action,
            reason: '${part.name} on ${icon.name}',
          );
        }
      }
      const loading = AssetLoadState(
        stage: AssetStage.none,
        transfer: AssetTransfer.receiving(10, 100),
      );
      for (final (policy, onRow) in const [
        (MediaGesturePolicy.android(), MediaPartAction.none),
        (MediaGesturePolicy.desktop(), MediaPartAction.cancel),
      ]) {
        MediaPartAction on(MediaPart part) => policy.actionOf(
          part,
          loading,
          fileRow: true,
          control: const MediaStatus.progress(0.1),
        );
        expect(on(MediaPart.control), MediaPartAction.cancel);
        expect(on(MediaPart.content), onRow);
      }
    });

    test('a file row: a tap on the row downloads a file that waits for the '
        'user (or failed) on every platform; while it loads the row does '
        'nothing on Android and cancels where the content cancels; once it '
        'is here the row opens it', () {
      for (final policy in const [
        MediaGesturePolicy.android(),
        MediaGesturePolicy.ios(),
        MediaGesturePolicy.desktop(),
        MediaGesturePolicy.web(),
      ]) {
        final name = policy.loadingTap.name;
        expect(
          policy.actionOf(MediaPart.content, _waiting, fileRow: true),
          MediaPartAction.download,
          reason: name,
        );
        expect(
          policy.actionOf(MediaPart.content, _failed, fileRow: true),
          MediaPartAction.download,
          reason: name,
        );
        expect(
          policy.actionOf(MediaPart.content, _loading, fileRow: true),
          policy.loadingTap == MediaLoadingTap.anywhere
              ? MediaPartAction.cancel
              : MediaPartAction.none,
          reason: name,
        );
        expect(
          policy.actionOf(MediaPart.content, _shown, fileRow: true),
          MediaPartAction.openViewer,
          reason: name,
        );
      }
      // A picture box keeps its rule: a waiting picture opens the viewer.
      expect(
        const MediaGesturePolicy.android().actionOf(
          MediaPart.content,
          _waiting,
        ),
        MediaPartAction.openViewer,
      );
    });

    group('a tap on an item whose message sends', () {
      for (final (name, policy, content) in const [
        ('android', MediaGesturePolicy.android(), MediaPartAction.none),
        ('ios', MediaGesturePolicy.ios(), MediaPartAction.none),
        ('desktop', MediaGesturePolicy.desktop(), MediaPartAction.cancel),
        ('web with a mouse', MediaGesturePolicy.web(), MediaPartAction.cancel),
      ]) {
        test('$name: the picture is $content, the status control cancels', () {
          expect(policy.actionOf(MediaPart.content, _sending), content);
          expect(
            policy.actionOf(MediaPart.status, _sending),
            MediaPartAction.cancel,
          );
        });
      }

      test('the web follows Android for touch, a pen included', () {
        const policy = MediaGesturePolicy.web();
        for (final kind in const [
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
        ]) {
          expect(
            policy.actionOf(MediaPart.content, _sending, pointer: kind),
            MediaPartAction.none,
          );
        }
        expect(
          policy.actionOf(
            MediaPart.content,
            _sending,
            pointer: PointerDeviceKind.trackpad,
          ),
          MediaPartAction.cancel,
        );
      });

      for (final (name, policy, content) in const [
        ('android', MediaGesturePolicy.android(), MediaPartAction.none),
        ('ios', MediaGesturePolicy.ios(), MediaPartAction.none),
        ('desktop', MediaGesturePolicy.desktop(), MediaPartAction.cancel),
      ]) {
        test('$name: a single item sent and waiting for the server keeps its '
            'cross: the picture is $content, the status control cancels; '
            'an album item under its check does nothing', () {
          expect(policy.actionOf(MediaPart.content, _sent), content);
          expect(
            policy.actionOf(MediaPart.status, _sent),
            MediaPartAction.cancel,
          );
          for (final part in const [MediaPart.content, MediaPart.status]) {
            expect(
              policy.actionOf(part, _sent, sentCheck: true),
              MediaPartAction.none,
              reason: part.name,
            );
          }
        });
      }

      test('a finished upload opens the viewer again', () {
        expect(
          const MediaGesturePolicy.android().actionOf(
            MediaPart.content,
            _shown,
          ),
          MediaPartAction.openViewer,
        );
      });
    });

    test('a spoiler only reveals; the options are the viewport\'s', () {
      const policy = MediaGesturePolicy.desktop();
      for (final state in const [_waiting, _loading, _shown]) {
        expect(
          policy.actionOf(MediaPart.spoiler, state),
          MediaPartAction.reveal,
        );
        expect(policy.actionOf(MediaPart.options, state), MediaPartAction.none);
      }
    });

    test('a picture opened once: opens where it may, fetched first; where it '
        'may not, refused', () {
      const own = MediaViewOncePlay.ownSurface;
      const elsewhere = MediaViewOncePlay.elsewhere;
      const none = MediaPartAction.none;
      const open = MediaPartAction.openViewer;
      const fetch = MediaPartAction.download;
      const cancel = MediaPartAction.cancel;
      const refuse = MediaPartAction.refuse;
      const android = MediaGesturePolicy.android();
      const ios = MediaGesturePolicy.ios();
      const web = MediaGesturePolicy.web();
      for (final (policy, once, part, state, action) in [
        (android, own, MediaPart.content, _shown, open),
        (android, own, MediaPart.status, _shown, open),
        (android, own, MediaPart.content, _waiting, fetch),
        (android, own, MediaPart.content, _failed, fetch),
        (android, own, MediaPart.content, _loading, none),
        (android, own, MediaPart.status, _loading, cancel),
        (android, own, MediaPart.content, _sending, none),
        (ios, own, MediaPart.content, _loading, cancel),
        (ios, own, MediaPart.content, _waiting, fetch),
        (web, elsewhere, MediaPart.content, _shown, refuse),
        (web, elsewhere, MediaPart.status, _shown, refuse),
        (web, elsewhere, MediaPart.content, _waiting, refuse),
      ]) {
        expect(
          policy.actionOf(part, state, once: once),
          action,
          reason: '$policy $part $state',
        );
      }
    });

    test('the presets per family, and the guard window', () {
      expect(
        MessageMediaPolicy.forPlatform(TargetPlatform.android).gestures,
        const MediaGesturePolicy.android(),
      );
      expect(
        const MessageMediaPolicy.ios().gestures.loadingTap,
        MediaLoadingTap.anywhere,
      );
      const desktop = MediaGesturePolicy.desktop();
      expect(desktop.clickCursor, isTrue);
      expect(desktop.hover?.duration, const Duration(milliseconds: 200));
      expect(const MediaGesturePolicy.android().hover, isNull);
      expect(
        const MediaGesturePolicy().activationGuard,
        const Duration(milliseconds: 400),
      );
      expect(
        desktop.copyWith(replaceHover: true).hover,
        isNull,
        reason: 'a host clears the highlight',
      );
    });
  });

  group('allowedItemActions', () {
    Set<MediaItemAction> allowed(
      MediaItemKind kind, {
      ChatProtection protection = const ChatProtection(),
      bool messageProtected = false,
    }) => MediaItemAction.allowedItemActions(
      _item(kind),
      protection: protection,
      messageProtected: messageProtected,
    );

    const leave = {
      MediaItemAction.saveToGallery,
      MediaItemAction.saveToDownloads,
      MediaItemAction.saveAs,
      MediaItemAction.showInFolder,
      MediaItemAction.copyImage,
      MediaItemAction.copyFileName,
      MediaItemAction.share,
    };

    test('an unprotected message offers every action its kind supports', () {
      expect(allowed(MediaItemKind.photo), {
        MediaItemAction.saveToGallery,
        MediaItemAction.saveAs,
        MediaItemAction.showInFolder,
        MediaItemAction.copyImage,
        MediaItemAction.share,
        MediaItemAction.cancelDownload,
      });
      expect(allowed(MediaItemKind.video), {
        MediaItemAction.saveToGallery,
        MediaItemAction.saveAs,
        MediaItemAction.showInFolder,
        MediaItemAction.share,
        MediaItemAction.cancelDownload,
      });
      expect(allowed(MediaItemKind.file), {
        MediaItemAction.saveToDownloads,
        MediaItemAction.saveAs,
        MediaItemAction.showInFolder,
        MediaItemAction.copyFileName,
        MediaItemAction.share,
        MediaItemAction.cancelDownload,
      });
      expect(
        allowed(const MediaItemKind.custom('poll')),
        allowed(MediaItemKind.file),
      );
    });

    test('a protected chat or a protected message leaves no save, copy or '
        'share', () {
      const chat = ChatProtection(copy: false, forward: false, save: false);
      for (final kind in MediaItemKind.builtIns) {
        for (final result in [
          allowed(kind, protection: chat),
          allowed(kind, messageProtected: true),
        ]) {
          expect(result.intersection(leave), isEmpty, reason: '$kind');
          expect(result, {MediaItemAction.cancelDownload});
        }
      }
    });

    test('each flag takes its own actions', () {
      expect(
        allowed(
          MediaItemKind.photo,
          protection: const ChatProtection(copy: false),
        ),
        isNot(contains(MediaItemAction.copyImage)),
      );
      expect(
        allowed(
          MediaItemKind.photo,
          protection: const ChatProtection(copy: false),
        ),
        contains(MediaItemAction.share),
      );
      final noForward = allowed(
        MediaItemKind.photo,
        protection: const ChatProtection(forward: false),
      );
      expect(noForward, isNot(contains(MediaItemAction.share)));
      expect(noForward, contains(MediaItemAction.saveToGallery));
      final noSave = allowed(
        MediaItemKind.file,
        protection: const ChatProtection(save: false),
      );
      expect(noSave, {
        MediaItemAction.copyFileName,
        MediaItemAction.cancelDownload,
      });
    });

    test('capture blocking alone takes nothing', () {
      expect(
        allowed(
          MediaItemKind.photo,
          protection: const ChatProtection(captureBlocked: true),
        ),
        allowed(MediaItemKind.photo),
      );
    });
  });

  group('the semantics label', () {
    test('kind, then duration or size, then progress', () {
      final strings = ChromeStringsPresets.english.media;
      expect(strings.label(kind: MediaItemKind.photo), 'Photo');
      expect(
        strings.label(
          kind: MediaItemKind.video,
          duration: const Duration(minutes: 61, seconds: 5),
        ),
        'Video, 1:01:05',
      );
      expect(
        strings.label(
          kind: MediaItemKind.file,
          size: 1536,
          loading: true,
          fraction: 0.25,
        ),
        'File, 1.5 KB, Downloading, 25%',
      );
      expect(
        strings.label(kind: MediaItemKind.animation, loading: true),
        'GIF, Downloading',
      );
      expect(
        ChromeStringsPresets.russian.media.label(kind: MediaItemKind.photo),
        'Фото',
      );
    });
  });

  group('the origin lookup', () {
    test('asks the mounted views, the latest first, and none after '
        'they leave', () {
      final state = MessageMediaState();
      addTearDown(state.dispose);
      const id = MediaItemId('a');
      const first = Rect.fromLTWH(0, 0, 10, 10);
      const second = Rect.fromLTWH(5, 5, 10, 10);
      MediaItemPlace? older(MediaItemId item) =>
          item == id ? const MediaItemPlace(first) : null;
      MediaItemPlace? newer(MediaItemId item) =>
          item == id ? const MediaItemPlace(second) : null;

      expect(state.rectOf(id), isNull);
      state
        ..attachOrigins(older)
        ..attachOrigins(newer)
        ..attachOrigins(newer);
      expect(state.rectOf(id), second);
      expect(state.rectOf(const MediaItemId('b')), isNull);
      state.detachOrigins(newer);
      expect(state.rectOf(id), first);
      state.detachOrigins(older);
      expect(state.rectOf(id), isNull);
    });
  });
}
