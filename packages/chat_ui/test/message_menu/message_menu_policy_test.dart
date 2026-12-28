/// The message menu's entries: the whole table of a press on the bubble
/// (every message state under every right on every platform), then one case
/// per cell of what the point of the press, an inline hit and the selections
/// change, each asserting the ordered entries and whether the reaction row
/// shows; then the entries a host adds with data of its own.
///
/// With them, the triggers table: what each gesture at each point does on
/// each platform (the menu, a selection, or nothing), one case per cell.
///
/// **Seam:** `MessageMenuPolicy.outcomeOf` and `MessageMenuPolicy.answer`,
/// pure Dart: no widget is pumped and no platform is read.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_ui/src/message_menu/message_menu_policy.dart';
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
const _tone = MessageMenuSubject(hasMedia: true, canSaveTone: true);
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

// --- The whole table ---------------------------------------------------------

/// The state of the message under the press.
enum _State {
  ownText(_ownText),
  peerText(_peerText),
  ownMedia(_ownCaptioned),
  sticker(_sticker),
  gif(_gif),
  tone(_tone),
  editPending(_editPending),
  sendingText(_sendingText),
  sendingMedia(_sendingCaptioned),
  failedText(_failedText),
  failedMedia(
    MessageMenuSubject(
      delivery: MessageMenuDelivery.failed,
      hasText: true,
      hasMedia: true,
    ),
  );

  const _State(this.subject);

  final MessageMenuSubject subject;
}

/// What the user may do in the chat, and with its messages.
enum _Rights {
  open(WriteAccess.canWrite(), protects: false),
  readOnly(WriteAccess.readOnly(), protects: false),
  protected(WriteAccess.canWrite(), protects: true),
  readOnlyProtected(WriteAccess.readOnly(), protects: true);

  const _Rights(this.writeAccess, {required this.protects});

  final WriteAccess writeAccess;
  final bool protects;
}

/// The answer to a press on the bubble, for every state of the message under
/// every right on every platform: the entries in their order by name, a
/// leading `+` for the reaction row, nothing for no menu. What the point of
/// the press, an inline hit and the selections change is the cells' below.
typedef _Row = (
  _State state,
  _Rights rights, {
  String android,
  String iOS,
  String desktop,
  String webTouch,
  String webMouse,
});

const List<_Row> _table = [
  (
    _State.ownText,
    _Rights.open,
    android: '+ reply copy forward pin edit delete',
    iOS: '+ reply copy edit pin forward delete select',
    desktop: '+ reply edit pin copy forward delete select',
    webTouch: '+ reply edit copy pin forward select delete',
    webMouse: '+ reply edit copy pin forward select delete',
  ),
  (
    _State.ownText,
    _Rights.readOnly,
    android: '+ copy forward pin edit delete',
    iOS: '+ copy edit pin forward delete select',
    desktop: '+ reply edit pin copy forward delete select',
    webTouch: '+ reply edit copy pin forward select delete',
    webMouse: '+ reply edit copy pin forward select delete',
  ),
  (
    _State.ownText,
    _Rights.protected,
    android: '+ reply pin edit delete',
    iOS: '+ reply edit pin delete select',
    desktop: '+ reply edit pin delete select',
    webTouch: '+ reply edit pin select delete',
    webMouse: '+ reply edit pin select delete',
  ),
  (
    _State.ownText,
    _Rights.readOnlyProtected,
    android: '+ pin edit delete',
    iOS: '+ edit pin delete select',
    desktop: '+ edit pin delete select',
    webTouch: '+ edit pin select delete',
    webMouse: '+ edit pin select delete',
  ),
  (
    _State.peerText,
    _Rights.open,
    android: '+ reply copy forward pin delete',
    iOS: '+ reply copy pin forward delete select',
    desktop: '+ reply pin copy forward delete select',
    webTouch: '+ reply copy pin forward select delete',
    webMouse: '+ reply copy pin forward select delete',
  ),
  (
    _State.peerText,
    _Rights.readOnly,
    android: '+ copy forward pin delete',
    iOS: '+ copy pin forward delete select',
    desktop: '+ reply pin copy forward delete select',
    webTouch: '+ reply copy pin forward select delete',
    webMouse: '+ reply copy pin forward select delete',
  ),
  (
    _State.peerText,
    _Rights.protected,
    android: '+ reply pin delete',
    iOS: '+ reply pin delete select',
    desktop: '+ reply pin delete select',
    webTouch: '+ reply pin select delete',
    webMouse: '+ reply pin select delete',
  ),
  (
    _State.peerText,
    _Rights.readOnlyProtected,
    android: '+ pin delete',
    iOS: '+ pin delete select',
    desktop: '+ pin delete select',
    webTouch: '+ pin select delete',
    webMouse: '+ pin select delete',
  ),
  (
    _State.ownMedia,
    _Rights.open,
    android: '+ reply copy media forward pin edit delete',
    iOS: '+ reply copy media edit pin forward delete select',
    desktop: '+ reply edit pin copy forward delete select',
    webTouch: '+ reply edit copy pin media forward select delete',
    webMouse: '+ reply edit copy pin media forward select delete',
  ),
  (
    _State.ownMedia,
    _Rights.readOnly,
    android: '+ copy media forward pin edit delete',
    iOS: '+ copy media edit pin forward delete select',
    desktop: '+ reply edit pin copy forward delete select',
    webTouch: '+ reply edit copy pin media forward select delete',
    webMouse: '+ reply edit copy pin media forward select delete',
  ),
  (
    _State.ownMedia,
    _Rights.protected,
    android: '+ reply media pin edit delete',
    iOS: '+ reply media edit pin delete select',
    desktop: '+ reply edit pin delete select',
    webTouch: '+ reply edit pin media select delete',
    webMouse: '+ reply edit pin media select delete',
  ),
  (
    _State.ownMedia,
    _Rights.readOnlyProtected,
    android: '+ media pin edit delete',
    iOS: '+ media edit pin delete select',
    desktop: '+ edit pin delete select',
    webTouch: '+ edit pin media select delete',
    webMouse: '+ edit pin media select delete',
  ),
  (
    _State.sticker,
    _Rights.open,
    android: '+ reply viewPack addFavourite forward pin delete',
    iOS: '+ addFavourite reply pin viewPack forward delete select',
    desktop: '+ reply pin viewPack addFavourite forward delete select',
    webTouch: '+ reply addFavourite pin forward select delete',
    webMouse: '+ reply addFavourite pin forward select delete',
  ),
  (
    _State.sticker,
    _Rights.readOnly,
    android: '+ viewPack addFavourite forward pin delete',
    iOS: '+ addFavourite pin viewPack forward delete select',
    desktop: '+ reply pin viewPack addFavourite forward delete select',
    webTouch: '+ reply addFavourite pin forward select delete',
    webMouse: '+ reply addFavourite pin forward select delete',
  ),
  (
    _State.sticker,
    _Rights.protected,
    android: '+ reply viewPack addFavourite pin delete',
    iOS: '+ addFavourite reply pin viewPack delete select',
    desktop: '+ reply pin viewPack addFavourite delete select',
    webTouch: '+ reply addFavourite pin select delete',
    webMouse: '+ reply addFavourite pin select delete',
  ),
  (
    _State.sticker,
    _Rights.readOnlyProtected,
    android: '+ viewPack addFavourite pin delete',
    iOS: '+ addFavourite pin viewPack delete select',
    desktop: '+ pin viewPack addFavourite delete select',
    webTouch: '+ addFavourite pin select delete',
    webMouse: '+ addFavourite pin select delete',
  ),
  (
    _State.gif,
    _Rights.open,
    android: '+ reply saveGif forward pin delete',
    iOS: '+ reply pin saveGif forward delete select',
    desktop: '+ reply pin saveGif forward delete select',
    webTouch: '+ reply saveGif pin forward select delete',
    webMouse: '+ reply saveGif pin forward select delete',
  ),
  (
    _State.gif,
    _Rights.readOnly,
    android: '+ saveGif forward pin delete',
    iOS: '+ pin saveGif forward delete select',
    desktop: '+ reply pin saveGif forward delete select',
    webTouch: '+ reply saveGif pin forward select delete',
    webMouse: '+ reply saveGif pin forward select delete',
  ),
  (
    _State.gif,
    _Rights.protected,
    android: '+ reply pin delete',
    iOS: '+ reply pin delete select',
    desktop: '+ reply pin delete select',
    webTouch: '+ reply pin select delete',
    webMouse: '+ reply pin select delete',
  ),
  (
    _State.gif,
    _Rights.readOnlyProtected,
    android: '+ pin delete',
    iOS: '+ pin delete select',
    desktop: '+ pin delete select',
    webTouch: '+ pin select delete',
    webMouse: '+ pin select delete',
  ),
  (
    _State.tone,
    _Rights.open,
    android: '+ saveTone reply media forward pin delete',
    iOS: '+ saveTone reply media pin forward delete select',
    desktop: '+ reply pin saveTone forward delete select',
    webTouch: '+ reply pin media forward select delete',
    webMouse: '+ reply pin media forward select delete',
  ),
  (
    _State.tone,
    _Rights.readOnly,
    android: '+ saveTone media forward pin delete',
    iOS: '+ saveTone media pin forward delete select',
    desktop: '+ reply pin saveTone forward delete select',
    webTouch: '+ reply pin media forward select delete',
    webMouse: '+ reply pin media forward select delete',
  ),
  (
    _State.tone,
    _Rights.protected,
    android: '+ reply media pin delete',
    iOS: '+ reply media pin delete select',
    desktop: '+ reply pin delete select',
    webTouch: '+ reply pin media select delete',
    webMouse: '+ reply pin media select delete',
  ),
  (
    _State.tone,
    _Rights.readOnlyProtected,
    android: '+ media pin delete',
    iOS: '+ media pin delete select',
    desktop: '+ pin delete select',
    webTouch: '+ pin media select delete',
    webMouse: '+ pin media select delete',
  ),
  (
    _State.editPending,
    _Rights.open,
    android: 'copy cancelEditing',
    iOS: '+ reply copy edit pin forward cancelEditing select',
    desktop: '+ reply edit pin copy forward cancelEditing select',
    webTouch: '+ reply edit copy pin forward select cancelEditing',
    webMouse: '+ reply edit copy pin forward select cancelEditing',
  ),
  (
    _State.editPending,
    _Rights.readOnly,
    android: 'copy cancelEditing',
    iOS: '+ copy edit pin forward cancelEditing select',
    desktop: '+ reply edit pin copy forward cancelEditing select',
    webTouch: '+ reply edit copy pin forward select cancelEditing',
    webMouse: '+ reply edit copy pin forward select cancelEditing',
  ),
  (
    _State.editPending,
    _Rights.protected,
    android: 'cancelEditing',
    iOS: '+ reply edit pin cancelEditing select',
    desktop: '+ reply edit pin cancelEditing select',
    webTouch: '+ reply edit pin select cancelEditing',
    webMouse: '+ reply edit pin select cancelEditing',
  ),
  (
    _State.editPending,
    _Rights.readOnlyProtected,
    android: 'cancelEditing',
    iOS: '+ edit pin cancelEditing select',
    desktop: '+ edit pin cancelEditing select',
    webTouch: '+ edit pin select cancelEditing',
    webMouse: '+ edit pin select cancelEditing',
  ),
  (
    _State.sendingText,
    _Rights.open,
    android: 'copy cancelSending',
    iOS: 'copy cancelSending select',
    desktop: 'copy deleteUnsent',
    webTouch: 'copy',
    webMouse: 'copy',
  ),
  (
    _State.sendingText,
    _Rights.readOnly,
    android: 'copy cancelSending',
    iOS: 'copy cancelSending select',
    desktop: 'copy deleteUnsent',
    webTouch: 'copy',
    webMouse: 'copy',
  ),
  (
    _State.sendingText,
    _Rights.protected,
    android: 'cancelSending',
    iOS: 'cancelSending select',
    desktop: 'deleteUnsent',
    webTouch: '',
    webMouse: '',
  ),
  (
    _State.sendingText,
    _Rights.readOnlyProtected,
    android: 'cancelSending',
    iOS: 'cancelSending select',
    desktop: 'deleteUnsent',
    webTouch: '',
    webMouse: '',
  ),
  (
    _State.sendingMedia,
    _Rights.open,
    android: 'copy cancelSending',
    iOS: 'copy cancelSending select',
    desktop: 'copy cancelSending',
    webTouch: 'copy',
    webMouse: 'copy',
  ),
  (
    _State.sendingMedia,
    _Rights.readOnly,
    android: 'copy cancelSending',
    iOS: 'copy cancelSending select',
    desktop: 'copy cancelSending',
    webTouch: 'copy',
    webMouse: 'copy',
  ),
  (
    _State.sendingMedia,
    _Rights.protected,
    android: 'cancelSending',
    iOS: 'cancelSending select',
    desktop: 'cancelSending',
    webTouch: '',
    webMouse: '',
  ),
  (
    _State.sendingMedia,
    _Rights.readOnlyProtected,
    android: 'cancelSending',
    iOS: 'cancelSending select',
    desktop: 'cancelSending',
    webTouch: '',
    webMouse: '',
  ),
  (
    _State.failedText,
    _Rights.open,
    android: 'retry copy deleteUnsent',
    iOS: 'copy deleteUnsent select',
    desktop: 'copy deleteUnsent',
    webTouch: 'copy deleteUnsent',
    webMouse: 'copy deleteUnsent',
  ),
  (
    _State.failedText,
    _Rights.readOnly,
    android: 'retry copy deleteUnsent',
    iOS: 'copy deleteUnsent select',
    desktop: 'copy deleteUnsent',
    webTouch: 'copy deleteUnsent',
    webMouse: 'copy deleteUnsent',
  ),
  (
    _State.failedText,
    _Rights.protected,
    android: 'retry deleteUnsent',
    iOS: 'deleteUnsent select',
    desktop: 'deleteUnsent',
    webTouch: 'deleteUnsent',
    webMouse: 'deleteUnsent',
  ),
  (
    _State.failedText,
    _Rights.readOnlyProtected,
    android: 'retry deleteUnsent',
    iOS: 'deleteUnsent select',
    desktop: 'deleteUnsent',
    webTouch: 'deleteUnsent',
    webMouse: 'deleteUnsent',
  ),
  (
    _State.failedMedia,
    _Rights.open,
    android: 'retry deleteUnsent',
    iOS: 'copy deleteUnsent select',
    desktop: 'copy deleteUnsent',
    webTouch: 'copy deleteUnsent',
    webMouse: 'copy deleteUnsent',
  ),
  (
    _State.failedMedia,
    _Rights.readOnly,
    android: 'retry deleteUnsent',
    iOS: 'copy deleteUnsent select',
    desktop: 'copy deleteUnsent',
    webTouch: 'copy deleteUnsent',
    webMouse: 'copy deleteUnsent',
  ),
  (
    _State.failedMedia,
    _Rights.protected,
    android: 'retry deleteUnsent',
    iOS: 'deleteUnsent select',
    desktop: 'deleteUnsent',
    webTouch: 'deleteUnsent',
    webMouse: 'deleteUnsent',
  ),
  (
    _State.failedMedia,
    _Rights.readOnlyProtected,
    android: 'retry deleteUnsent',
    iOS: 'deleteUnsent select',
    desktop: 'deleteUnsent',
    webTouch: 'deleteUnsent',
    webMouse: 'deleteUnsent',
  ),
];

/// An answer in the table's words.
String _said(MessageMenuAnswer answer) => [
  if (answer.reactions) '+',
  for (final entry in answer.entries) entry.name,
].join(' ');

/// The entries a host adds with its own data, after the message's own: its
/// log of the message, then the packs of the message's custom emoji. `true`
/// where the menu has the packs' entry.
final List<
  (String, MessageMenuPolicy, MessageMenuQuery, {bool logs, bool packs})
>
_hostEntries = [
  for (final (name, policy) in const [
    ('Android', _android),
    ('iOS', _iOS),
    ('desktop', _desktop),
    ('web touch', _webTouch),
    ('web mouse', _webMouse),
  ]) ...[
    ('$name, sent', policy, _hosted(), logs: true, packs: true),
    (
      '$name, an edit on its way',
      policy,
      _hosted(editPending: true),
      logs: true,
      packs: true,
    ),
    // The server does not have the message: its packs wait.
    (
      '$name, sending',
      policy,
      _hosted(delivery: MessageMenuDelivery.sending),
      logs: true,
      packs: false,
    ),
    (
      '$name, failed',
      policy,
      _hosted(delivery: MessageMenuDelivery.failed),
      logs: true,
      packs: false,
    ),
    // Over a selection the menu is the selection's.
    (
      '$name, selected',
      policy,
      _hosted(selection: MessageMenuSelection.pressedSelected),
      logs: false,
      packs: false,
    ),
    (
      '$name, not selected',
      policy,
      _hosted(selection: MessageMenuSelection.pressedNotSelected),
      logs: false,
      packs: false,
    ),
    // Beside the bubble under the pointer's selection policy the packs go;
    // under the touch one they stay.
    (
      '$name, beside, selecting by pointer',
      policy,
      _hosted(point: _beside, selectsByPointer: true),
      logs: true,
      packs: false,
    ),
    (
      '$name, beside, selecting by touch',
      policy,
      _hosted(point: _beside),
      logs: true,
      packs: true,
    ),
  ],
  // No menu gets no entry of the host's either.
  (
    'web touch, a link',
    _webTouch,
    _hosted(hit: MessageMenuInlineHit.link),
    logs: false,
    packs: false,
  ),
  (
    'desktop, beside a message on its way',
    _desktop,
    _hosted(delivery: MessageMenuDelivery.sending, point: _beside),
    logs: false,
    packs: false,
  ),
];

MessageMenuQuery _hosted({
  MessageMenuDelivery delivery = MessageMenuDelivery.sent,
  bool editPending = false,
  MessageMenuPoint point = MessageMenuPoint.bubble,
  MessageMenuInlineHit hit = MessageMenuInlineHit.none,
  MessageMenuSelection selection = MessageMenuSelection.none,
  bool selectsByPointer = false,
}) => MessageMenuQuery(
  subject: MessageMenuSubject(
    delivery: delivery,
    hasText: true,
    editPending: editPending,
    hasEmojiPacks: true,
  ),
  point: point,
  hit: hit,
  selection: selection,
  selectsByPointer: selectsByPointer,
  hasLogs: true,
);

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
  test('the table has every state under every right, once', () {
    expect(
      [for (final row in _table) (row.$1, row.$2)],
      [
        for (final state in _State.values)
          for (final rights in _Rights.values) (state, rights),
      ],
    );
  });

  for (final row in _table) {
    test('${row.$1.name}, ${row.$2.name}', () {
      final query = _q(
        row.$1.subject,
        writeAccess: row.$2.writeAccess,
        protection: row.$2.protects ? _protected : ProtectionFlags.none,
      );
      expect(
        (
          android: _said(_android.answer(query)),
          iOS: _said(_iOS.answer(query)),
          desktop: _said(_desktop.answer(query)),
          webTouch: _said(_webTouch.answer(query)),
          webMouse: _said(_webMouse.answer(query)),
        ),
        (
          android: row.android,
          iOS: row.iOS,
          desktop: row.desktop,
          webTouch: row.webTouch,
          webMouse: row.webMouse,
        ),
      );
    });
  }

  for (final (id, policy, query, :logs, :packs) in _hostEntries) {
    test("the host's entries: $id", () {
      final entries = policy.answer(query).entries;
      expect(
        [
          for (final entry in entries)
            if (entry case _E.logs || _E.emojiPacks) entry,
        ],
        [if (logs) _E.logs, if (packs) _E.emojiPacks],
      );
      // After every entry of the message's own.
      expect(entries.skipWhile((e) => e != _E.logs && e != _E.emojiPacks), [
        if (logs) _E.logs,
        if (packs) _E.emojiPacks,
      ]);
    });
  }

  test('a host with neither a log nor packs gets neither entry', () {
    expect(_android.answer(_q(_ownText)).entries, isNot(contains(_E.logs)));
    expect(
      _android.answer(_q(_ownText)).entries,
      isNot(contains(_E.emojiPacks)),
    );
  });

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

  test("a press on the audio itself offers the tone before the item's own "
      'rows, on a desktop', () {
    expect(
      _said(
        _desktop.answer(
          const MessageMenuQuery(subject: _tone, point: MessageMenuPoint.media),
        ),
      ),
      '+ reply pin saveTone media forward delete select',
    );
  });

  test('a message the server does not have is never a tone', () {
    for (final delivery in [
      MessageMenuDelivery.sending,
      MessageMenuDelivery.failed,
    ]) {
      for (final policy in [_android, _iOS, _desktop, _webTouch, _webMouse]) {
        final entries = policy
            .answer(
              MessageMenuQuery(
                subject: MessageMenuSubject(
                  delivery: delivery,
                  hasMedia: true,
                  canSaveTone: true,
                ),
              ),
            )
            .entries;
        expect(entries, isNot(contains(_E.saveTone)));
      }
    }
  });

  group('what goes once it was opened', () {
    // One item of each kind reads the same: a voice message, a round video, a
    // photo, a video; an own one is editable while its caption is.
    const platforms = {
      'android': _android,
      'iOS': _iOS,
      'desktop': _desktop,
      'web touch': _webTouch,
      'web mouse': _webMouse,
    };
    const goes = MessageMenuSubject(
      hasMedia: true,
      canSaveTone: true,
      life: MessageMenuLife.goes,
    );
    const ownCaptioned = MessageMenuSubject(
      hasText: true,
      hasMedia: true,
      editable: true,
      life: MessageMenuLife.goes,
    );
    const gone = MessageMenuSubject(
      hasText: true,
      hasMedia: true,
      editable: true,
      editPending: true,
      canSaveTone: true,
      life: MessageMenuLife.gone,
    );

    void table(
      String name,
      MessageMenuQuery query,
      Map<String, String> expected,
    ) => test(name, () {
      expect({
        for (final MapEntry(key: platform, value: policy) in platforms.entries)
          platform: _said(policy.answer(query)),
      }, expected);
    });

    table('not opened yet', _q(goes), {
      'android': 'reply pin delete',
      'iOS': 'reply pin delete select',
      'desktop': 'reply pin delete select',
      'web touch': 'reply pin delete',
      'web mouse': 'reply pin delete',
    });
    table('not opened yet, the own one under a caption', _q(ownCaptioned), {
      'android': 'reply copy pin edit delete',
      'iOS': 'reply copy edit pin delete select',
      'desktop': 'reply edit pin copy delete select',
      'web touch': 'reply edit copy pin delete',
      'web mouse': 'reply edit copy pin delete',
    });
    table(
      'not opened yet, a chat the user may not write in',
      _q(goes, writeAccess: _readOnly),
      {
        'android': 'pin delete',
        'iOS': 'pin delete select',
        'desktop': 'pin delete select',
        'web touch': 'pin delete',
        'web mouse': 'pin delete',
      },
    );
    table('a line, with one person', _q(gone), {
      'android': 'reply delete',
      'iOS': 'reply delete',
      'desktop': 'reply delete',
      'web touch': 'reply pin delete',
      'web mouse': 'reply pin delete',
    });
    table(
      'a line, in a group',
      const MessageMenuQuery(subject: gone, isGroup: true),
      {
        'android': 'reply pin delete',
        'iOS': 'reply delete',
        'desktop': 'reply delete',
        'web touch': 'reply pin delete',
        'web mouse': 'reply pin delete',
      },
    );
    table('a line, pressed beside it', _q(gone, point: _beside), {
      'android': 'reply delete',
      'iOS': 'reply delete',
      'desktop': 'reply delete',
      'web touch': 'reply pin delete',
      'web mouse': 'reply pin delete',
    });
    table(
      'a line, while messages are selected',
      _q(gone, selection: MessageMenuSelection.pressedNotSelected),
      {
        'android': '',
        'iOS': '',
        'desktop': 'reply delete',
        'web touch': '',
        'web mouse': 'reply pin delete',
      },
    );

    test('a line is not selected: a long press is its menu, or nothing', () {
      MessageMenuGestureOutcome longPress(
        MessageMenuPolicy policy,
        MessageMenuSubject subject, {
        MessageMenuSelection selection = MessageMenuSelection.none,
      }) => policy.outcomeOf(
        MessageMenuGesture.longPress,
        _q(subject, selection: selection),
      );
      expect(
        {
          for (final MapEntry(key: platform, value: policy)
              in platforms.entries)
            platform: longPress(policy, gone),
        },
        {
          'android': MessageMenuGestureOutcome.menu,
          'iOS': MessageMenuGestureOutcome.menu,
          'desktop': MessageMenuGestureOutcome.menu,
          'web touch': MessageMenuGestureOutcome.none,
          'web mouse': MessageMenuGestureOutcome.none,
        },
      );
      expect(longPress(_android, goes), MessageMenuGestureOutcome.selection);
      expect(longPress(_webTouch, goes), MessageMenuGestureOutcome.none);
    });
  });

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
        _E.saveTone,
        _E.forward,
        _E.forwardItem,
        _E.forwardSelected,
      ],
    );
    expect(MessageMenuPolicy.deniedBy(ProtectionFlags.none, _E.copy), isFalse);
  });
}
