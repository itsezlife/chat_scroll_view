/// The message menu's entries, cell by cell: one case per cell of the
/// decision table (state × where the press landed × platform × rights),
/// each asserting the ordered entries and whether the reaction row shows.
///
/// **Seam:** `MessageMenuPolicy.answer`, pure Dart; every trigger of the
/// chat's message menu asks it.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/message_menu_policy.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _E = MessageMenuEntry;

const _android = MessageMenuPolicy.android();
const _iOS = MessageMenuPolicy.iOS();
const _desktop = MessageMenuPolicy.desktop();
const _webTouch = MessageMenuPolicy.web(touch: true);
const _webMouse = MessageMenuPolicy.web(touch: false);

// --- Subjects ---------------------------------------------------------------

const _ownText = MessageMenuSubject(hasText: true, editable: true);
const _peerText = MessageMenuSubject(hasText: true);
const _sendingText = MessageMenuSubject(
  delivery: MessageMenuDelivery.sending,
  hasText: true,
);
const _sendingMedia = MessageMenuSubject(
  delivery: MessageMenuDelivery.sending,
  hasMedia: true,
);
const _sendingCaptioned = MessageMenuSubject(
  delivery: MessageMenuDelivery.sending,
  hasText: true,
  hasMedia: true,
);
const _failedText = MessageMenuSubject(
  delivery: MessageMenuDelivery.failed,
  hasText: true,
);
const _failedMedia = MessageMenuSubject(
  delivery: MessageMenuDelivery.failed,
  hasMedia: true,
);
const _ownMedia = MessageMenuSubject(hasMedia: true, editable: true);
const _ownCaptioned = MessageMenuSubject(
  hasText: true,
  hasMedia: true,
  editable: true,
);
const _sticker = MessageMenuSubject(
  content: MessageMenuContent.sticker(
    key: ContentKey.document('s1'),
    pack: PackId('cats'),
    packInstalled: false,
    favourite: false,
  ),
);
const _favouriteInstalledSticker = MessageMenuSubject(
  content: MessageMenuContent.sticker(
    key: ContentKey.document('s1'),
    pack: PackId('cats'),
    packInstalled: true,
    favourite: true,
  ),
);
const _packlessSticker = MessageMenuSubject(
  content: MessageMenuContent.sticker(
    key: ContentKey.document('s1'),
    pack: null,
    packInstalled: false,
    favourite: false,
  ),
);
const _gif = MessageMenuSubject(
  content: MessageMenuContent.gif(key: ContentKey.document('g1')),
);

// --- Queries ----------------------------------------------------------------

MessageMenuQuery _q(
  MessageMenuSubject subject, {
  MessageMenuPoint point = MessageMenuPoint.bubble,
  MessageMenuInlineHit hit = MessageMenuInlineHit.none,
  MessageMenuSelection selection = MessageMenuSelection.none,
  bool canSelectUpTo = false,
  MessageMenuTextSelection text = MessageMenuTextSelection.none,
  ProtectionFlags protection = ProtectionFlags.none,
  WriteAccess writeAccess = const WriteAccess.canWrite(),
}) => MessageMenuQuery(
  subject: subject,
  point: point,
  hit: hit,
  selection: selection,
  canSelectUpTo: canSelectUpTo,
  textSelection: text,
  protection: protection,
  writeAccess: writeAccess,
);

const _beside = MessageMenuPoint.beside;
const _media = MessageMenuPoint.media;
const _options = MessageMenuPoint.options;
const _badge = MessageMenuPoint.statusBadge;
final _protected =
    ProtectionFlags.copy | ProtectionFlags.forward | ProtectionFlags.save;
const _readOnly = WriteAccess.readOnly();

typedef _Cell = (
  String id,
  MessageMenuPolicy policy,
  MessageMenuQuery query,
  List<MessageMenuEntry> entries,
  bool reactions,
);

final List<_Cell> _cells = [
  // A. Own text, sent, editable.
  (
    'A1',
    _android,
    _q(_ownText),
    [
      _E.reply, _E.copy, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'A2',
    _android,
    _q(_ownText, point: _beside),
    [
      _E.reply, _E.copy, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'A3',
    _iOS,
    _q(_ownText),
    [
      _E.reply, _E.copy, _E.edit, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  ('A4', _iOS, _q(_ownText, point: _beside), [], false),
  (
    'A5',
    _desktop,
    _q(_ownText),
    [
      _E.reply, _E.edit, _E.pin, _E.copy, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  ('A6', _desktop, _q(_ownText, point: _beside), [_E.select], false),
  (
    'A7 touch',
    _webTouch,
    _q(_ownText),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),
  (
    'A7 touch beside',
    _webTouch,
    _q(_ownText, point: _beside),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),
  (
    'A7 mouse',
    _webMouse,
    _q(_ownText),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),
  (
    'A7 mouse beside',
    _webMouse,
    _q(_ownText, point: _beside),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),

  // B. Peer text.
  (
    'B1',
    _android,
    _q(_peerText),
    [
      _E.reply, _E.copy, _E.forward, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'B2',
    _iOS,
    _q(_peerText),
    [
      _E.reply, _E.copy, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'B3',
    _desktop,
    _q(_peerText),
    [
      _E.reply, _E.pin, _E.copy, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'B4',
    _webMouse,
    _q(_peerText),
    [
      _E.reply, _E.copy, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),

  // C. On its way.
  ('C1 text', _android, _q(_sendingText), [_E.copy, _E.cancelSending], false),
  (
    'C1 beside',
    _android,
    _q(_sendingText, point: _beside),
    [
      _E.copy, _E.cancelSending, //
    ],
    false,
  ),
  (
    'C1 media',
    _android,
    _q(_sendingMedia, point: _beside),
    [_E.cancelSending],
    false,
  ),
  (
    'C2',
    _android,
    _q(_sendingCaptioned, point: _options),
    [
      _E.copy, _E.cancelSendingItem, //
    ],
    false,
  ),
  (
    'C2 no text',
    _android,
    _q(_sendingMedia, point: _options),
    [_E.cancelSendingItem],
    false,
  ),
  (
    'C3',
    _iOS,
    _q(_sendingText),
    [
      _E.copy, _E.cancelSending, _E.select, //
    ],
    false,
  ),
  (
    'C4',
    _iOS,
    _q(_sendingCaptioned, point: _media),
    [
      _E.copy, _E.cancelSendingItem, _E.select, //
    ],
    false,
  ),
  (
    'C4 options',
    _iOS,
    _q(_sendingMedia, point: _options),
    [
      _E.cancelSendingItem, _E.select, //
    ],
    false,
  ),
  ('C5', _iOS, _q(_sendingText, point: _beside), [], false),
  ('C6', _desktop, _q(_sendingText), [_E.copy, _E.deleteUnsent], false),
  (
    'C7',
    _desktop,
    _q(_sendingCaptioned),
    [
      _E.copy, _E.cancelSending, //
    ],
    false,
  ),
  (
    'C8',
    _desktop,
    _q(_sendingCaptioned, point: _media),
    [_E.cancelSendingItem],
    false,
  ),
  ('C9', _desktop, _q(_sendingText, point: _beside), [], false),
  ('C10 touch', _webTouch, _q(_sendingText), [_E.copy], false),
  (
    'C10 touch beside',
    _webTouch,
    _q(_sendingText, point: _beside),
    [_E.copy],
    false,
  ),
  ('C10 mouse', _webMouse, _q(_sendingCaptioned), [_E.copy], false),
  ('C10 no text', _webMouse, _q(_sendingMedia), [], false),
  ('C11', _webTouch, _q(_sendingCaptioned, point: _media), [], false),

  // D. Failed.
  (
    'D1',
    _android,
    _q(_failedText),
    [
      _E.retry, _E.copy, _E.deleteUnsent, //
    ],
    false,
  ),
  (
    'D1 beside',
    _android,
    _q(_failedText, point: _beside),
    [
      _E.retry, _E.copy, _E.deleteUnsent, //
    ],
    false,
  ),
  ('D2', _android, _q(_failedMedia), [_E.retry, _E.deleteUnsent], false),
  (
    'D2 badge',
    _android,
    _q(_failedText, point: _badge),
    [
      _E.retry, _E.copy, _E.deleteUnsent, //
    ],
    false,
  ),
  (
    'D3',
    _iOS,
    _q(_failedText, point: _badge),
    [
      _E.retry, _E.deleteUnsent, //
    ],
    false,
  ),
  (
    'D4',
    _iOS,
    _q(_failedText),
    [
      _E.copy, _E.deleteUnsent, _E.select, //
    ],
    false,
  ),
  ('D5', _iOS, _q(_failedText, point: _beside), [], false),
  ('D6', _desktop, _q(_failedText), [_E.copy, _E.deleteUnsent], false),
  (
    'D6 media',
    _desktop,
    _q(_failedMedia, point: _media),
    [_E.deleteUnsent],
    false,
  ),
  (
    'D6 badge',
    _desktop,
    _q(_failedText, point: _badge),
    [
      _E.copy, _E.deleteUnsent, //
    ],
    false,
  ),
  ('D7', _desktop, _q(_failedText, point: _beside), [], false),
  ('D8', _webMouse, _q(_failedText), [_E.copy, _E.deleteUnsent], false),
  (
    'D8 touch',
    _webTouch,
    _q(_failedMedia, point: _beside),
    [_E.deleteUnsent],
    false,
  ),

  // E / F. Media, sent (one item, or an album item).
  (
    'E1',
    _android,
    _q(_ownCaptioned, point: _beside),
    [
      _E.reply, _E.copy, _E.media, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'E1 options',
    _android,
    _q(_ownMedia, point: _options),
    [
      _E.reply, _E.media, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'E2',
    _iOS,
    _q(_ownMedia, point: _media),
    [
      _E.reply, _E.media, _E.edit, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'E3',
    _desktop,
    _q(_ownCaptioned, point: _media),
    [
      _E.reply, _E.edit, _E.pin, _E.media, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'E4',
    _desktop,
    _q(_ownCaptioned),
    [
      _E.reply, _E.edit, _E.pin, _E.copy, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'E5',
    _webMouse,
    _q(_ownCaptioned, point: _media),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.media, _E.forward, //
      _E.select, _E.delete,
    ],
    true,
  ),
  ('E5 touch', _webTouch, _q(_ownCaptioned, point: _media), [], false),
  (
    'F2',
    _android,
    _q(_ownCaptioned, point: _options),
    [
      _E.reply, _E.copy, _E.media, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'F3',
    _iOS,
    _q(_ownCaptioned, point: _options),
    [
      _E.reply, _E.copy, _E.media, _E.edit, _E.pin, _E.forward, //
      _E.delete, _E.select,
    ],
    true,
  ),

  // H. Sticker.
  (
    'H1',
    _android,
    _q(_sticker),
    [
      _E.reply, _E.viewPack, _E.addFavourite, _E.forward, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'H2',
    _android,
    _q(_favouriteInstalledSticker),
    [
      _E.reply, _E.removeFavourite, _E.forward, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'H3',
    _iOS,
    _q(_sticker),
    [
      _E.addFavourite, _E.reply, _E.pin, _E.viewPack, _E.forward, //
      _E.delete, _E.select,
    ],
    true,
  ),
  (
    'H3 packless',
    _iOS,
    _q(_packlessSticker),
    [
      _E.addFavourite, _E.reply, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'H4',
    _desktop,
    _q(_favouriteInstalledSticker),
    [
      _E.reply, _E.pin, _E.viewPack, _E.removeFavourite, _E.forward, //
      _E.delete, _E.select,
    ],
    true,
  ),
  (
    'H5',
    _webMouse,
    _q(_sticker),
    [
      _E.reply, _E.addFavourite, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),

  // I. GIF.
  (
    'I1',
    _android,
    _q(_gif),
    [
      _E.reply, _E.saveGif, _E.forward, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'I2',
    _iOS,
    _q(_gif),
    [
      _E.reply, _E.pin, _E.saveGif, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'I3',
    _desktop,
    _q(_gif),
    [
      _E.reply, _E.pin, _E.saveGif, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'I4',
    _webMouse,
    _q(_gif),
    [
      _E.reply, _E.saveGif, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),

  // J. Inline hits.
  (
    'J1 Android link',
    _android,
    _q(_peerText, hit: MessageMenuInlineHit.link),
    [
      _E.copyLink, _E.reply, _E.copy, _E.forward, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'J1 iOS link',
    _iOS,
    _q(_peerText, hit: MessageMenuInlineHit.link),
    [_E.copyLink, _E.reply, _E.copy, _E.pin, _E.forward, _E.delete, _E.select],
    true,
  ),
  (
    'J2',
    _desktop,
    _q(_peerText, hit: MessageMenuInlineHit.link),
    [
      _E.reply, _E.pin, _E.copyLink, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'J3',
    _webMouse,
    _q(_peerText, hit: MessageMenuInlineHit.link),
    [
      _E.reply, _E.copy, _E.copyLink, _E.pin, _E.forward, _E.select, //
      _E.delete,
    ],
    true,
  ),
  (
    'J4 mobile code',
    _android,
    _q(_peerText, hit: MessageMenuInlineHit.code),
    [
      _E.copyCode, _E.reply, _E.copy, _E.forward, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'J4 desktop code',
    _desktop,
    _q(_peerText, hit: MessageMenuInlineHit.code),
    [
      _E.reply, _E.pin, _E.copy, _E.copyCode, _E.forward, _E.delete, //
      _E.select,
    ],
    true,
  ),
  ('J5', _webTouch, _q(_peerText, hit: MessageMenuInlineHit.link), [], false),

  // K. Protected.
  (
    'K1',
    _android,
    _q(_ownText, protection: _protected),
    [
      _E.reply, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'K1 link',
    _android,
    _q(_ownText, protection: _protected, hit: MessageMenuInlineHit.link),
    [_E.copyLink, _E.reply, _E.pin, _E.edit, _E.delete],
    true,
  ),
  (
    'K1 code',
    _android,
    _q(_ownText, protection: _protected, hit: MessageMenuInlineHit.code),
    [_E.reply, _E.pin, _E.edit, _E.delete],
    true,
  ),
  (
    'K1 gif',
    _android,
    _q(_gif, protection: _protected),
    [
      _E.reply, _E.pin, _E.delete, //
    ],
    true,
  ),
  (
    'K2',
    _iOS,
    _q(_ownText, protection: _protected),
    [
      _E.reply, _E.edit, _E.pin, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'K3',
    _desktop,
    _q(_ownText, protection: _protected),
    [
      _E.reply, _E.edit, _E.pin, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'K4',
    _webMouse,
    _q(_ownText, protection: _protected),
    [
      _E.reply, _E.edit, _E.pin, _E.select, _E.delete, //
    ],
    true,
  ),
  (
    'K5',
    _android,
    _q(_sendingText, protection: _protected),
    [_E.cancelSending],
    false,
  ),

  // L. Capabilities denied.
  (
    'L1',
    _android,
    _q(_ownText, writeAccess: _readOnly),
    [
      _E.copy, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'L2',
    _iOS,
    _q(_ownText, writeAccess: _readOnly),
    [
      _E.copy, _E.edit, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'L3',
    _desktop,
    _q(_ownText, writeAccess: _readOnly),
    [
      _E.reply, _E.edit, _E.pin, _E.copy, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'L4',
    _desktop,
    _q(_ownText, writeAccess: _readOnly, protection: _protected),
    [_E.edit, _E.pin, _E.delete, _E.select],
    true,
  ),
  (
    'L5',
    _webMouse,
    _q(_ownText, writeAccess: _readOnly),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.forward, _E.select, _E.delete, //
    ],
    true,
  ),
  (
    'L6',
    _webMouse,
    _q(_ownText, writeAccess: _readOnly, protection: _protected),
    [_E.edit, _E.pin, _E.select, _E.delete],
    true,
  ),

  // M. Message selection.
  (
    'M1 selected',
    _android,
    _q(_ownText, selection: MessageMenuSelection.pressedSelected),
    [],
    false,
  ),
  (
    'M1 not selected',
    _android,
    _q(_ownText, selection: MessageMenuSelection.pressedNotSelected),
    [],
    false,
  ),
  (
    'M2',
    _iOS,
    _q(_ownText, selection: MessageMenuSelection.pressedSelected),
    [],
    false,
  ),
  (
    'M3 selected',
    _desktop,
    _q(_ownText, selection: MessageMenuSelection.pressedSelected),
    [
      _E.reply, _E.copySelectedMessages, _E.forwardSelected, //
      _E.deleteSelected, _E.clearSelection,
    ],
    true,
  ),
  (
    'M3 selected beside',
    _desktop,
    _q(
      _ownText,
      point: _beside,
      selection: MessageMenuSelection.pressedSelected,
    ),
    [
      _E.reply, _E.copySelectedMessages, _E.forwardSelected, //
      _E.deleteSelected, _E.clearSelection,
    ],
    false,
  ),
  (
    'M3 selected protected',
    _desktop,
    _q(
      _ownText,
      selection: MessageMenuSelection.pressedSelected,
      protection: _protected,
    ),
    [_E.reply, _E.deleteSelected, _E.clearSelection],
    true,
  ),
  (
    'M3 not selected',
    _desktop,
    _q(_ownText, selection: MessageMenuSelection.pressedNotSelected),
    [_E.reply, _E.select],
    true,
  ),
  (
    'M3 not selected, chain',
    _desktop,
    _q(
      _ownText,
      selection: MessageMenuSelection.pressedNotSelected,
      canSelectUpTo: true,
    ),
    [_E.reply, _E.select, _E.selectUpTo],
    true,
  ),
  (
    'M3 not selected beside',
    _desktop,
    _q(
      _ownText,
      point: _beside,
      selection: MessageMenuSelection.pressedNotSelected,
      canSelectUpTo: true,
    ),
    [_E.select, _E.selectUpTo],
    false,
  ),
  (
    'M3 not selected link',
    _desktop,
    _q(
      _ownText,
      selection: MessageMenuSelection.pressedNotSelected,
      hit: MessageMenuInlineHit.link,
    ),
    [_E.reply, _E.copyLink, _E.select],
    true,
  ),
  (
    'M4',
    _webTouch,
    _q(_ownText, selection: MessageMenuSelection.pressedSelected),
    [],
    false,
  ),
  (
    'M5 selected',
    _webMouse,
    _q(_ownText, selection: MessageMenuSelection.pressedSelected),
    [
      _E.copySelectedMessages, _E.forwardSelected, _E.clearSelection, //
      _E.deleteSelected,
    ],
    false,
  ),
  (
    'M5 not selected',
    _webMouse,
    _q(_ownText, selection: MessageMenuSelection.pressedNotSelected),
    [_E.select],
    false,
  ),

  // N. Live text selection.
  (
    'N1',
    _desktop,
    _q(_ownText, text: MessageMenuTextSelection.pressedOnRange),
    [
      _E.reply, _E.copySelectedText, _E.edit, _E.pin, _E.forward, //
      _E.delete, _E.select,
    ],
    true,
  ),
  (
    'N1 protected',
    _desktop,
    _q(
      _ownText,
      text: MessageMenuTextSelection.pressedOnRange,
      protection: _protected,
    ),
    [_E.reply, _E.edit, _E.pin, _E.delete, _E.select],
    true,
  ),
  (
    'N2',
    _desktop,
    _q(_ownText, text: MessageMenuTextSelection.elsewhere),
    [
      _E.reply, _E.edit, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'N3',
    _webMouse,
    _q(_ownText, text: MessageMenuTextSelection.pressedOnRange),
    [
      _E.reply, _E.edit, _E.copySelectedText, _E.pin, _E.forward, //
      _E.select, _E.delete,
    ],
    true,
  ),
  (
    'N4',
    _android,
    _q(_ownText, text: MessageMenuTextSelection.pressedOnRange),
    [
      _E.reply, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
];

void main() {
  for (final (id, policy, query, entries, reactions) in _cells) {
    test('$id: ${policy.runtimeType}', () {
      final answer = policy.answer(query);
      expect(answer.entries, entries, reason: id);
      expect(answer.reactions, reactions, reason: '$id reactions');
    });
  }

  test('every cell id is unique', () {
    final ids = [for (final (id, _, _, _, _) in _cells) id];
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('protection takes the copy rows, Forward and Save GIF, never Copy '
      'link', () {
    final flags = _protected;
    expect(
      [
        for (final entry in MessageMenuEntry.values)
          if (MessageMenuPolicy.deniedBy(flags, entry)) entry,
      ],
      [
        _E.copy,
        _E.copySelectedText,
        _E.copySelectedMessages,
        _E.copyCode,
        _E.saveGif,
        _E.forward,
        _E.forwardSelected,
      ],
    );
    expect(MessageMenuPolicy.deniedBy(ProtectionFlags.none, _E.copy), isFalse);
  });
}
