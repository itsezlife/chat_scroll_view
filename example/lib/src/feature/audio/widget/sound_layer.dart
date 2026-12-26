import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaRowPicturesScope;

/// What plays, over every page of the app: the round video that floats while
/// its row does not show, the full player, and the notices of the bar.
///
/// It goes once above the navigator, under the app's chrome.
class SoundLayer extends StatefulWidget {
  /// The layer of [playback] over [child], the app's pages.
  const SoundLayer({
    required this.playback,
    required this.navigator,
    required this.openChat,
    required this.child,
    super.key,
  });

  /// What plays.
  final AppPlayback playback;

  /// The app's navigator, which the full player opens on.
  final NavigatorState? Function() navigator;

  /// Opens a chat that is not on screen.
  final ValueChanged<CachedChatId> openChat;

  /// The app.
  final Widget child;

  @override
  State<SoundLayer> createState() => _SoundLayerState();
}

class _SoundLayerState extends State<SoundLayer> {
  late final FullPlayerPresenter _full = FullPlayerPresenter(
    full: widget.playback.full,
    style: FullPlayerStyle.of(widget.playback.platform),
  );

  @override
  void initState() {
    super.initState();
    widget.playback
      ..goes = _go
      ..closesFull = _full.close
      ..bar.addNoticeListener(_onNotice);
  }

  @override
  void dispose() {
    widget.playback
      ..goes = null
      ..closesFull = null
      ..bar.removeNoticeListener(_onNotice);
    super.dispose();
  }

  void _go(PlayerBarDestination destination) {
    switch (destination) {
      case PlayerBarDestination$Player():
        if (widget.navigator() case final navigator? when navigator.mounted) {
          // The bar's own place is not known here; a panel goes to its side.
          _full.open(navigator.context);
        }
      case PlayerBarDestination$Item(:final item):
        final entry = ChatPlaybackEntry.of(item);
        if (entry == null) return;
        widget.playback.revealOnceOpen(entry.chat, entry.messageId);
        widget.openChat(entry.chat);
    }
  }

  void _onNotice(PlayerBarNotice notice) {
    // The row shows this one itself, at its button.
    if (notice is PlayerBarNotice$HoldForSpeeds) return;
    BulletinSurfaces.maybeOf(context)?.show(
      ChatBulletins.notice(notice.say(ChromeStringsScope.playerOf(context))),
    );
  }

  @override
  Widget build(BuildContext context) => MediaRowPicturesScope(
    pictures: widget.playback.rows,
    child: FloatingMediaHost(
      floats: [
        FloatingRound(
          controller: widget.playback.float,
          style: FloatingRoundStyle.of(widget.playback.platform),
          areas: widget.playback.floatAreas,
        ),
      ],
      child: widget.child,
    ),
  );
}
