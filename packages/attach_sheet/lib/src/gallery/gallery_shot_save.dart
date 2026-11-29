import 'package:attach_sheet/src/debug/attach_send_op.dart';
import 'package:attach_sheet/src/gallery/gallery_captures.dart';
import 'package:attach_sheet/src/gallery/gallery_page.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// One send's camera shots going to the device's gallery: each shot's file
/// leased from the capture cache, saved as one job, journaled.
///
/// It runs after the sheet is gone, with no surface to report on: the send
/// went through, so a refused access or a failed copy is journaled only.
/// Each lease is given back as the saver finishes its item, and the shot is
/// then told [GalleryCaptures.saveDone], which lets an unsent shot's bytes
/// go; a sent one's stay for its upload.
@internal
final class GalleryShotSave {
  /// The save of [captures], taken by [camera] and kept in its cache, by
  /// [saver]; [fields] open the journal's `capturesSaving`.
  GalleryShotSave({
    required this.camera,
    required this.saver,
    required this.shots,
    required this.captures,
    required this.fields,
  });

  /// The camera whose cache holds the shots and whose album they go to.
  final GalleryCamera camera;

  /// The host's saver.
  final MediaSaver saver;

  /// The open's captures, told when each save is done.
  final GalleryCaptures shots;

  /// The shots to save, in the order taken.
  final List<PickerCapture> captures;

  /// The `capturesSaving` fields the caller knows: the rule, where the send
  /// was pressed, the counts.
  final Map<String, Object> fields;

  /// Leases, saves, journals; never throws.
  Future<void> run() async {
    final items = <SaveItem>[];
    var missing = 0;
    try {
      for (final capture in captures) {
        final key = capture.key;
        final lease = await camera.cache.store.leaseFile(
          CaptureCache.cacheKeyOf(key),
        );
        if (lease == null) {
          missing++;
          shots.saveDone(key);
          continue;
        }
        final video = capture.kind == LibraryAssetKind.video;
        items.add(
          SaveItem.leased(
            ContentFileLease(
              path: lease.path,
              onRelease: () async {
                await lease.release();
                shots.saveDone(key);
              },
            ),
            name: nameOf(capture),
            mimeType: video ? 'video/mp4' : 'image/jpeg',
            kind: video ? SaveItemKind.video : SaveItemKind.photo,
          ),
        );
      }
    } on Object catch (error, stack) {
      // A lease that threw: what was leased goes back, nothing is saved.
      for (final item in items) {
        await item.lease?.release();
      }
      for (final capture in captures) {
        shots.saveDone(capture.key);
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'attach_sheet',
          context: ErrorDescription('leasing camera shots for the gallery'),
        ),
      );
      return;
    }
    if (items.isEmpty) {
      _saved(jobId: null, results: const [], missing: missing);
      return;
    }
    final job = saver.save(
      items,
      SaveDestination.gallery(album: camera.galleryAlbum),
    );
    ChatDiagnostics.current.emit(
      ChatEventLevel.info,
      ChatEventCategory.attach,
      AttachSendOp.capturesSaving,
      fields: () => {...fields, 'jobId': job.id},
    );
    _saved(jobId: job.id, results: await job.results, missing: missing);
  }

  void _saved({
    required String? jobId,
    required List<SaveResult> results,
    required int missing,
  }) {
    final failed = [
      for (final r in results)
        if (r case SaveResult$Failed(:final reason)) reason.name,
    ];
    ChatDiagnostics.current.emit(
      failed.isEmpty && missing == 0
          ? ChatEventLevel.info
          : ChatEventLevel.warning,
      ChatEventCategory.attach,
      AttachSendOp.capturesSaved,
      fields: () => {
        'saved': results.whereType<SaveResult$Saved>().length,
        'cancelled': results.whereType<SaveResult$Cancelled>().length,
        'failed': failed.length,
        'missing': missing,
        'reason': ?failed.firstOrNull,
        'jobId': ?jobId,
      },
    );
  }

  /// The gallery file name of [capture]: `IMG_` or `VID_` and the time it
  /// was taken to the millisecond (`IMG_20261130_142501_123.jpg`), as a
  /// phone's camera names its shots.
  @visibleForTesting
  static String nameOf(PickerCapture capture) {
    final t = capture.created ?? DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${t.year}${two(t.month)}${two(t.day)}_'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}_'
        '${t.millisecond.toString().padLeft(3, '0')}';
    return capture.kind == LibraryAssetKind.video
        ? 'VID_$stamp.mp4'
        : 'IMG_$stamp.jpg';
  }
}
