import 'dart:ui' show ImageFilter;

import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart'
    show MediaSpoilerLook, MediaSpoilerParticles;

/// The picture of an edited message on the composer's bar, drawn from the
/// app's asset cache; a hidden one under a small spoiler.
abstract final class ChatEditPicture {
  /// The blur and the dust of a picture this small.
  static const MediaSpoilerLook spoilerLook = MediaSpoilerLook(
    blurSigma: 4,
    areaPerParticle: 8,
    minParticleRadius: 0.5,
    maxParticleRadius: 0.8,
    speed: 6,
    particleColor: Color(0xB3FFFFFF),
  );

  /// The picture of [item], [side] large, which [onEdit] edits as [label]
  /// says; null for a file without a picture.
  static ComposerEditMedia? of(
    MediaItem item, {
    required double side,
    required String label,
    VoidCallback? onEdit,
  }) {
    final hasPicture =
        item.kind != MediaItemKind.file || item.descriptor.thumbnail != null;
    if (!hasPicture) return null;
    Widget picture(BuildContext context) => ContentAssetView(
      content: item.descriptor.key,
      preset: ContentAssetPresets.messagePicture(
        size: Size.square(side),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
    );
    return ComposerEditMedia(
      label: label,
      onEdit: onEdit,
      builder: picture,
      veil: item.spoiler
          ? (context) => Stack(
              fit: StackFit.expand,
              children: [
                ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: spoilerLook.blurSigma,
                    sigmaY: spoilerLook.blurSigma,
                    tileMode: TileMode.mirror,
                  ),
                  child: picture(context),
                ),
                _Dust(seed: item.id.hashCode),
              ],
            )
          : null,
    );
  }
}

/// The moving dust; still with less motion.
class _Dust extends StatefulWidget {
  const _Dust({required this.seed});

  final int seed;

  @override
  State<_Dust> createState() => _DustState();
}

class _DustState extends State<_Dust> with SingleTickerProviderStateMixin {
  final ValueNotifier<Duration> _elapsed = ValueNotifier(Duration.zero);
  late final Ticker _ticker = createTicker((at) => _elapsed.value = at);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isStill = ChromeMotionScope.of(context).speed.isInstant;
    if (isStill) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start().ignore();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: MediaSpoilerParticles(
      look: ChatEditPicture.spoilerLook,
      seed: widget.seed,
      elapsed: _elapsed,
    ),
  );
}
