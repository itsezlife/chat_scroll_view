/// The message menu's entries, cell by cell: one case per cell of the
/// decision table (state × where the press landed × platform × rights),
/// each asserting the ordered entries and whether the reaction row shows.
///
/// Before them, the triggers table: what each gesture at each point does on
/// each platform (the menu, a selection, or nothing), one case per cell.
///
/// **Seam:** `MessageMenuPolicy.outcomeOf` and `MessageMenuPolicy.answer`,
/// pure Dart; every trigger of the chat's message menu asks them.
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
const _sendingEditable = MessageMenuSubject(
  delivery: MessageMenuDelivery.sending,
  hasText: true,
  editable: true,
);
const _editPending = MessageMenuSubject(
  hasText: true,
  editable: true,
  editPending: true,
);
const _editPendingAlbum = MessageMenuSubject(
  hasText: true,
  hasMedia: true,
  album: true,
  editable: true,
  editPending: true,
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
const _album = MessageMenuSubject(hasMedia: true, album: true, editable: true);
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
  bool pressedPhoto = false,
}) => MessageMenuQuery(
  subject: subject,
  point: point,
  pressedPhoto: pressedPhoto,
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
  // Beside the bubble as on it: iOS takes Android's gestures on purpose.
  (
    'A4',
    _iOS,
    _q(_ownText, point: _beside),
    [
      _E.reply, _E.copy, _E.edit, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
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
  (
    'C5',
    _iOS,
    _q(_sendingText, point: _beside),
    [_E.copy, _E.cancelSending, _E.select],
    false,
  ),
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

  // C. On its way and editable (the demo's own: its send carries the edit).
  (
    'C12',
    _android,
    _q(_sendingEditable),
    [_E.copy, _E.edit, _E.cancelSending],
    false,
  ),
  (
    'C13',
    _iOS,
    _q(_sendingEditable),
    [_E.copy, _E.edit, _E.cancelSending, _E.select],
    false,
  ),
  (
    'C14',
    _desktop,
    _q(_sendingEditable),
    [_E.copy, _E.edit, _E.deleteUnsent],
    false,
  ),
  ('C15', _webMouse, _q(_sendingEditable), [_E.edit, _E.copy], false),

  // P. Sent, an edit on its way (the clock): Cancel editing takes it back.
  ('P1', _android, _q(_editPending), [_E.copy, _E.cancelEditing], false),
  (
    'P2',
    _iOS,
    _q(_editPending),
    [
      _E.reply, _E.copy, _E.edit, _E.pin, _E.forward, _E.cancelEditing, //
      _E.select,
    ],
    true,
  ),
  (
    'P3',
    _desktop,
    _q(_editPending),
    [
      _E.reply, _E.edit, _E.pin, _E.copy, _E.forward, _E.cancelEditing, //
      _E.select,
    ],
    true,
  ),
  (
    'P4',
    _webMouse,
    _q(_editPending),
    [
      _E.reply, _E.edit, _E.copy, _E.pin, _E.forward, _E.select, //
      _E.cancelEditing,
    ],
    true,
  ),
  (
    'P5 album item',
    _iOS,
    _q(_editPendingAlbum, point: _media),
    [
      _E.reply, _E.copy, _E.media, _E.edit, _E.pin, _E.forwardItem, //
      _E.cancelEditing, _E.select,
    ],
    true,
  ),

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
  (
    'D5',
    _iOS,
    _q(_failedText, point: _beside),
    [_E.copy, _E.deleteUnsent, _E.select],
    false,
  ),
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
  // F. An album: the whole album, or the pressed item (Forward and Delete
  // act on it where the platform says so).
  (
    'F1 album',
    _android,
    _q(_album, point: _beside),
    [
      _E.reply, _E.media, _E.forward, _E.pin, _E.edit, _E.delete, //
    ],
    true,
  ),
  (
    'F2 album',
    _android,
    _q(_album, point: _options),
    [
      _E.reply, _E.media, _E.forwardItem, _E.pin, _E.edit, _E.deleteItem, //
    ],
    true,
  ),
  (
    'F3 album photo',
    _iOS,
    _q(_album, point: _media, pressedPhoto: true),
    [
      _E.reply, _E.media, _E.edit, _E.pin, _E.forward, _E.deleteItem, //
      _E.select,
    ],
    true,
  ),
  (
    'F3 album video',
    _iOS,
    _q(_album, point: _media),
    [
      _E.reply, _E.media, _E.edit, _E.pin, _E.forwardItem, _E.deleteItem, //
      _E.select,
    ],
    true,
  ),
  (
    'F3 album bubble',
    _iOS,
    _q(_album),
    [
      _E.reply, _E.media, _E.edit, _E.pin, _E.forward, _E.delete, _E.select, //
    ],
    true,
  ),
  (
    'F4 album',
    _desktop,
    _q(_album, point: _media),
    [
      _E.reply, _E.edit, _E.pin, _E.media, _E.forwardItem, _E.deleteItem, //
      _E.select,
    ],
    true,
  ),
  (
    'F5 album',
    _webMouse,
    _q(_album, point: _media),
    [
      _E.reply, _E.edit, _E.pin, _E.media, _E.forwardItem, _E.select, //
      _E.deleteItem,
    ],
    true,
  ),
  (
    'F5 album bubble',
    _webMouse,
    _q(_album),
    [
      _E.reply, _E.edit, _E.pin, _E.media, _E.forward, _E.select, _E.delete, //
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

// --- Triggers ---------------------------------------------------------------

typedef _G = MessageMenuGesture;
typedef _O = MessageMenuGestureOutcome;

typedef _Trigger = (
  String id,
  MessageMenuPolicy policy,
  MessageMenuGesture gesture,
  MessageMenuQuery query,
  MessageMenuGestureOutcome outcome,
);

const _selected = MessageMenuSelection.pressedSelected;

final List<_Trigger> _triggers = [
  // A tap on the bubble.
  ('T1 Android', _android, _G.tap, _q(_ownText), _O.menu),
  // iOS keeps Android's gestures on purpose (a tap opens the menu, a long
  // press selects text).
  ('T1 iOS', _iOS, _G.tap, _q(_ownText), _O.menu),
  ('T1 desktop', _desktop, _G.tap, _q(_ownText), _O.none),
  ('T1 web touch', _webTouch, _G.tap, _q(_ownText), _O.menu),
  ('T1 web mouse', _webMouse, _G.tap, _q(_ownText), _O.none),
  // A tap beside the bubble.
  ('T2 Android', _android, _G.tap, _q(_ownText, point: _beside), _O.menu),
  ('T2 iOS', _iOS, _G.tap, _q(_ownText, point: _beside), _O.menu),
  ('T2 web touch', _webTouch, _G.tap, _q(_ownText, point: _beside), _O.menu),
  // A long press on the bubble.
  ('T3 Android', _android, _G.longPress, _q(_ownText), _O.selection),
  ('T3 Android failed', _android, _G.longPress, _q(_failedText), _O.menu),
  (
    'T3 Android failed media',
    _android,
    _G.longPress,
    _q(_failedMedia, point: _media),
    _O.menu,
  ),
  (
    'T3 Android failed, in a selection',
    _android,
    _G.longPress,
    _q(_failedText, selection: _selected),
    _O.selection,
  ),
  (
    'T3 Android sending',
    _android,
    _G.longPress,
    _q(_sendingText),
    _O.selection,
  ),
  ('T3 iOS', _iOS, _G.longPress, _q(_ownText), _O.selection),
  ('T3 iOS failed', _iOS, _G.longPress, _q(_failedText), _O.menu),
  (
    'T3 iOS in a selection',
    _iOS,
    _G.longPress,
    _q(_ownText, selection: _selected),
    _O.selection,
  ),
  ('T3 web touch', _webTouch, _G.longPress, _q(_ownText), _O.selection),
  // A long press beside the bubble.
  (
    'T4 Android',
    _android,
    _G.longPress,
    _q(_ownText, point: _beside),
    _O.selection,
  ),
  ('T4 iOS', _iOS, _G.longPress, _q(_ownText, point: _beside), _O.selection),
  (
    'T4 web touch',
    _webTouch,
    _G.longPress,
    _q(_ownText, point: _beside),
    _O.selection,
  ),
  // The options dots of a media cell (Android draws them alone).
  ('T5 Android', _android, _G.tap, _q(_ownMedia, point: _options), _O.menu),
  // A secondary click on the bubble, and beside it.
  ('T6 iOS', _iOS, _G.secondaryClick, _q(_ownText), _O.menu),
  ('T6 desktop', _desktop, _G.secondaryClick, _q(_ownText), _O.menu),
  ('T6 web mouse', _webMouse, _G.secondaryClick, _q(_ownText), _O.menu),
  ('T7 iOS', _iOS, _G.secondaryClick, _q(_ownText, point: _beside), _O.menu),
  (
    'T7 desktop',
    _desktop,
    _G.secondaryClick,
    _q(_ownText, point: _beside),
    _O.menu,
  ),
  (
    'T7 web mouse',
    _webMouse,
    _G.secondaryClick,
    _q(_ownText, point: _beside),
    _O.menu,
  ),
  // A tap on the failed badge.
  ('T8 Android', _android, _G.tap, _q(_failedText, point: _badge), _O.menu),
  ('T8 iOS', _iOS, _G.tap, _q(_failedText, point: _badge), _O.menu),
  ('T8 desktop', _desktop, _G.tap, _q(_failedText, point: _badge), _O.none),
  ('T8 web touch', _webTouch, _G.tap, _q(_failedText, point: _badge), _O.menu),
  ('T8 web mouse', _webMouse, _G.tap, _q(_failedText, point: _badge), _O.none),
];

void main() {
  for (final (id, policy, gesture, query, outcome) in _triggers) {
    test('$id: ${gesture.name}', () {
      expect(policy.outcomeOf(gesture, query), outcome, reason: id);
    });
  }

  test('every trigger id is unique', () {
    final ids = [for (final (id, _, _, _, _) in _triggers) id];
    expect(ids.toSet(), hasLength(ids.length));
  });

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
        _E.forwardItem,
        _E.forwardSelected,
      ],
    );
    expect(MessageMenuPolicy.deniedBy(ProtectionFlags.none, _E.copy), isFalse);
  });
}
