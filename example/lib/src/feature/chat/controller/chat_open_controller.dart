import 'dart:async';

import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_open_state.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_open_window.dart';
import 'package:chat_scroll_view_example/src/feature/chat/data/chat_repository.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_open_position.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:content_model/content_model.dart' show ChatCorrelation;
import 'package:control/control.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

/// Opens one chat: reads it through its repository, makes the rows it opens
/// at ready, and says where that stands.
///
/// | State | Next |
/// | --- | --- |
/// | opening | opened, or failed; `isLong` once [spinnerGrace] has passed |
/// | failed | opening, by [open] |
/// | opened | none: the chat stays open until [dispose] |
///
/// From the first [open] until the chat is opened the controller hears the
/// chat's outbox in the screen's place: a refused edit, a denial or a send's
/// end that lands meanwhile has no chat to show on, and the page under it is
/// not where the user should read it. The opened state hands them over
/// ([ChatOpenMissed]); whoever shows the chat MUST start to listen itself in
/// the notification of that state, which leaves no gap. They are kept across
/// a failed open and its retry.
///
/// Disposed while the chat is read, it stops there: the outbox keeps what was
/// opened for the next time, and nothing is shown.
final class ChatOpenController extends StateController<ChatOpenState>
    with DroppableControllerHandler {
  /// Opens [chatId], of [kind], from [chats]. [outbox] is the chat's side of
  /// the app's outbox; [warmPreviews] decodes the small previews of the media
  /// the chat opens at ([ChatOpenWindow.prepare]).
  ChatOpenController({
    required ChatId chatId,
    required ChatRepository chats,
    required OutboxChat outbox,
    required Future<int> Function(Iterable<MediaKey> keys) warmPreviews,
    ChatDeliveryKind kind = ChatDeliveryKind.standard,
  }) : _chatId = chatId,
       _chats = chats,
       _outbox = outbox,
       _warmPreviews = warmPreviews,
       _kind = kind,
       super(initialState: const ChatOpenState.opening(message: 'initial'));

  /// How long the chat prepares its messages before a spinner shows: a
  /// chat read from the device (the bundled history, the message cache)
  /// is ready well within it and opens with no spinner at all, its
  /// wallpaper alone until the rows land. Opened held from the chat list,
  /// it slides in only once it is ready (`HeldOpenScope.ready`) or the
  /// hold's timeout passes, so the wallpaper alone shows only past that.
  static const Duration spinnerGrace = Duration(milliseconds: 600);

  final ChatId _chatId;
  final ChatRepository _chats;
  final OutboxChat _outbox;
  final Future<int> Function(Iterable<MediaKey> keys) _warmPreviews;
  final ChatDeliveryKind _kind;

  Timer? _$grace;

  /// What was told while nobody showed the chat.
  final List<OutboxNotice> _$notices = [];

  /// The chat read, while its window is made ready.
  OpenedChat? _$read;
  bool _$readElsewhere = false;
  bool _$historyStale = false;

  /// Opens the chat, or opens it again after a failure. Dropped while an open
  /// runs, and once the chat is opened.
  Future<void> open() {
    if (isDisposed || state.isOpened) return Future.value();
    final caller = Zone.current;
    return handle(
      () async {
        final sinceOpen = Stopwatch()..start();
        _outbox.addNoticeListener(_onNotice);
        _$grace = Timer(spinnerGrace, _onGrace);
        setState(const ChatOpenState.opening());
        final chat = await _inZone(caller, () => _read(sinceOpen));
        if (chat == null) return;
        final missed = ChatOpenMissed(
          notices: List.unmodifiable(_$notices),
          readElsewhere: _$readElsewhere,
          historyStale: _$historyStale,
        );
        _stopListening();
        // What the screen makes for the chat outlives this handler: its later
        // errors are the app's, not this handler's.
        caller.run(
          () => setState(ChatOpenState.opened(chat: chat, missed: missed)),
        );
      },
      error: (error, stackTrace) async {
        setState(ChatOpenState.failed(error: error, message: 'threw'));
      },
      done: () async => _$grace?.cancel(),
      name: 'open',
      meta: {'chat': _chatId.value},
    );
  }

  // The chat with its first rows ready; null when it was left meanwhile.
  Future<OpenedChat?> _read(Stopwatch sinceOpen) async {
    final chat = await _chats.open(_chatId, kind: _kind);
    if (isDisposed) return null;
    // From here on the opening position is found: what moves it now is told
    // with the chat.
    _$read = chat;
    chat.readElsewhere.addListener(_onReadElsewhere);
    chat.historyStale.addListener(_onHistoryStale);
    // The rows the chat opens at, and their media's previews, before it
    // shows: each media cell draws its preview on its first frame.
    await ChatOpenWindow.prepare(
      source: chat.window,
      anchor: switch (chat.position) {
        ChatOpenPosition$Message(:final anchor) => anchor,
        ChatOpenPosition$CenterBand(:final centerBand) => centerBand.messageId,
      },
      warmPreviews: _warmPreviews,
      sinceOpen: sinceOpen,
      correlation: ChatCorrelation(chatId: _chatId),
    );
    return isDisposed ? null : chat;
  }

  // Runs [run] in [zone], its outcome brought back as a value. A handler runs
  // in an error zone of its own, and a future's error never crosses into
  // another: awaited here directly, the failure of a read shared with the
  // rest of the app (the sign-in, a restore begun by an earlier open) would
  // leave the chat opening for ever.
  static Future<T> _inZone<T>(Zone zone, Future<T> Function() run) async {
    final outcome = await zone.run(
      () => run().then<T Function()>(
        (value) =>
            () => value,
        onError: (Object error, StackTrace stackTrace) =>
            () => Error.throwWithStackTrace(error, stackTrace),
      ),
    );
    return outcome();
  }

  void _onGrace() {
    if (state.isOpening) {
      setState(const ChatOpenState.opening(isLong: true, message: 'long'));
    }
  }

  // Of a send, where it stands now: "sending" is no news once it is sent.
  void _onNotice(OutboxNotice notice) {
    if (notice case OutboxNotice$SendPhase(:final message)) {
      _$notices.removeWhere(
        (earlier) => switch (earlier) {
          OutboxNotice$SendPhase(message: final other) =>
            other.clientMessageId == message.clientMessageId,
          _ => false,
        },
      );
    }
    _$notices.add(notice);
  }

  void _onReadElsewhere() => _$readElsewhere = true;

  void _onHistoryStale() => _$historyStale = true;

  void _stopListening() {
    _outbox.removeNoticeListener(_onNotice);
    if (_$read case final chat?) {
      chat.readElsewhere.removeListener(_onReadElsewhere);
      chat.historyStale.removeListener(_onHistoryStale);
      _$read = null;
    }
    _$notices.clear();
  }

  @override
  void dispose() {
    _$grace?.cancel();
    _stopListening();
    super.dispose();
  }
}
