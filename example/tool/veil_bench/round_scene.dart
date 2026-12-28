import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/feature/media_stack/platform/library_players_vm.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeRecordSession;
import 'package:mpx_player/mpx_player.dart';

import 'veil_arms.dart';

/// A round video being recorded: the texture of a player that loops a silent
/// clip stands for the camera's.
class RoundScene extends StatefulWidget {
  const RoundScene({required this.arm, super.key});

  final VeilArm arm;

  @override
  State<RoundScene> createState() => RoundSceneState();
}

class RoundSceneState extends State<RoundScene> with TickerProviderStateMixin {
  static const MediaKey _clip = MediaKey.remote('veil-bench-camera');
  static PlayerEngine? _camera;

  late final FakeRecordSession _session = FakeRecordSession(
    recordsOn: const {RecordKind.round},
    holdsSwitch: true,
  );
  late final ChatRecordDesk _desk = ChatRecordDesk(
    onTake: (_, _) async => false,
  );
  late final ChatRecordController _record = ChatRecordController(
    session: _session,
    desk: _desk,
    ownerKey: 'veil',
    kinds: const {RecordKind.voice, RecordKind.round},
    policy: ChatRecordPolicy.android,
    confirm: (_) async => true,
  )..switchKind(RecordKind.round);
  late final ChatRecordSkin _skin = ChatRecordSkin(
    record: _record,
    vsync: this,
    style: switch (widget.arm) {
      VeilArm.former || VeilArm.none => ChatRecordStyle.android.copyWith(
        round: ChatRecordStyle.android.round.copyWith(coverBlur: 0),
      ),
      _ => ChatRecordStyle.android,
    },
  );
  late final ChatRecordRoundSkin _round = ChatRecordRoundSkin(
    skin: _skin,
    vsync: this,
  );

  /// Makes the camera's stand-in, once a process.
  static Future<void> openCamera() async {
    if (_camera != null) return;
    final bytes = await rootBundle.load('assets/video_stickers/spiral.mp4');
    final file = File('${Directory.systemTemp.path}/veil_bench.mp4');
    await file.writeAsBytes(bytes.buffer.asUint8List());
    $libraryPlayers(null, clipsOf: (_) => [PlayerSource.local(file.uri)]);
    final camera = _camera = $libraryPlayerParts!.backend.create(_clip)
      ..setVolume(0)
      ..setLooping(looping: true)
      ..prepare()
      ..play();
    while (camera.state.value.textureId == null) {
      if (camera.state.value.error case final error?) {
        throw StateError('The clip does not play: $error');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  RecordPicture _picture({bool isStill = false}) {
    final state = _camera!.state.value;
    final size = state.videoSize ?? const Size.square(256);
    return RecordPicture(
      textureId: state.textureId!,
      size: MediaDimensions(size.width.round(), size.height.round()),
      isStill: isStill,
    );
  }

  /// Starts to record.
  Future<void> begin() async {
    _record.activate();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    _session.show(_picture());
    await Future<void>.delayed(const Duration(milliseconds: 900));
  }

  /// Changes the camera, which takes [opening], and waits until it is seen.
  Future<void> change({required Duration opening}) async {
    _round.switchCamera();
    _session.show(_picture(isStill: true));
    await Future<void>.delayed(opening);
    _session
      ..endSwitch(const RecordCamera(canSwitch: true))
      ..show(_picture());
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  /// What stands in the middle of the covered circle: its mean colour and how
  /// far its pixels are from it. A picture that was not caught is flat.
  Future<Map<String, Object?>> look() async {
    _round.switchCamera();
    _session.show(_picture(isStill: true));
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final cover = _round.frame.cover;
    final box =
        _stage.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage();
    final bytes = (await image.toByteData())!;
    final middle = _round.frame.picture.center;
    final sums = [0, 0, 0];
    final values = <int>[];
    for (var y = -60; y < 60; y += 4) {
      for (var x = -60; x < 60; x += 4) {
        final at =
            ((middle.dy.round() + y) * image.width + middle.dx.round() + x) * 4;
        for (var c = 0; c < 3; c++) {
          sums[c] += bytes.getUint8(at + c);
        }
        values.add(bytes.getUint8(at));
      }
    }
    image.dispose();
    final mean = sums[0] / values.length;
    _session
      ..endSwitch(const RecordCamera(canSwitch: true))
      ..show(_picture());
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return {
      'cover': cover,
      'mean': [for (final sum in sums) sum ~/ values.length],
      'apart':
          (values.fold<double>(0, (sum, v) => sum + (v - mean).abs()) /
                  values.length)
              .round(),
    };
  }

  final GlobalKey _stage = GlobalKey();

  @override
  void dispose() {
    _round.dispose();
    _skin.dispose();
    _record.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    key: _stage,
    child: ChatRecordRound(
      skin: _round,
      covered: 58,
      coverBuilder: widget.arm == VeilArm.former ? _formerCover : null,
    ),
  );

  // The cover as it was: blurred in every frame, under the same shade.
  static Widget _formerCover(BuildContext context, ChatRecordRoundSkin skin) =>
      Stack(
        fit: StackFit.expand,
        children: [
          if (skin.picture case final picture? when skin.coversPicture)
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: ChatRecordStyle.android.round.coverBlur,
                sigmaY: ChatRecordStyle.android.round.coverBlur,
                tileMode: TileMode.clamp,
              ),
              child: RecordPictureView(picture),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ChromeThemeScope.recordOf(context).round.cover,
            ),
          ),
        ],
      );
}
