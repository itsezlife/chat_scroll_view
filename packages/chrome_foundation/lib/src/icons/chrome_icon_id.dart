/// A **chrome icon**: the semantic name of an icon, resolved to a painter by a
/// `ChromeIconRegistry`.
///
/// Composer actions and panel tabs refer to icons by id, never by glyph, so a
/// host can restyle one id everywhere with a single registration. The stock
/// ids below are what the chrome itself uses; a host adds its own by
/// registering a painter for any other string.
extension type const ChromeIconId._(String value) {
  /// A semantic icon id. Must not be empty.
  const ChromeIconId(this.value)
    : assert(value != '', 'an icon id must not be empty');

  /// The emoji page, or the emoji-panel toggle at rest.
  static const ChromeIconId emoji = ChromeIconId('emoji');

  /// The keyboard: the toggle that leaves the panel for the keyboard.
  static const ChromeIconId keyboard = ChromeIconId('keyboard');

  /// The stickers page.
  static const ChromeIconId stickers = ChromeIconId('stickers');

  /// The animated-image page.
  static const ChromeIconId gif = ChromeIconId('gif');

  /// Send.
  static const ChromeIconId send = ChromeIconId('send');

  /// Confirm, such as saving an edit.
  static const ChromeIconId confirm = ChromeIconId('confirm');

  /// Record a voice message.
  static const ChromeIconId voice = ChromeIconId('voice');

  /// Attach.
  static const ChromeIconId attach = ChromeIconId('attach');

  /// Add more media: a camera's viewer goes back to the camera for another
  /// shot.
  static const ChromeIconId addPhoto = ChromeIconId('addPhoto');

  /// Search.
  static const ChromeIconId search = ChromeIconId('search');

  /// Close or dismiss.
  static const ChromeIconId close = ChromeIconId('close');

  /// Delete the previous character.
  static const ChromeIconId backspace = ChromeIconId('backspace');

  /// Reply.
  static const ChromeIconId reply = ChromeIconId('reply');

  /// Edit.
  static const ChromeIconId edit = ChromeIconId('edit');

  /// Locked: an input the user may not use here.
  static const ChromeIconId lock = ChromeIconId('lock');

  /// Move up: what a choice of position moves above the text.
  static const ChromeIconId moveUp = ChromeIconId('moveUp');

  /// Move down: what a choice of position moves below the text.
  static const ChromeIconId moveDown = ChromeIconId('moveDown');

  /// Open the rest of what a short row shows, such as every reaction.
  static const ChromeIconId expand = ChromeIconId('expand');

  /// Enlarge, such as a preview's media.
  static const ChromeIconId enlarge = ChromeIconId('enlarge');

  /// Shrink, such as a preview's media.
  static const ChromeIconId shrink = ChromeIconId('shrink');

  /// Delete or remove.
  static const ChromeIconId delete = ChromeIconId('delete');

  /// Back: leave the page or the viewer.
  static const ChromeIconId back = ChromeIconId('back');

  /// More options: the button that opens an overflow menu.
  static const ChromeIconId more = ChromeIconId('more');

  /// Forward a message to another chat.
  static const ChromeIconId forward = ChromeIconId('forward');

  /// Share out of the app.
  static const ChromeIconId share = ChromeIconId('share');

  /// Save to the device, such as to its gallery or downloads.
  static const ChromeIconId save = ChromeIconId('save');

  /// Settings, such as a video's playback settings.
  static const ChromeIconId settings = ChromeIconId('settings');

  /// Play, such as a paused video's.
  static const ChromeIconId play = ChromeIconId('play');

  /// Pause, such as a playing video's.
  static const ChromeIconId pause = ChromeIconId('pause');

  /// Copy, such as a message's text or a file's name.
  static const ChromeIconId copy = ChromeIconId('copy');

  /// A link, such as a row that copies one.
  static const ChromeIconId link = ChromeIconId('link');

  /// Code, such as a row that copies a code block.
  static const ChromeIconId code = ChromeIconId('code');

  /// Add to favourites.
  static const ChromeIconId favourite = ChromeIconId('favourite');

  /// Remove from favourites.
  static const ChromeIconId unfavourite = ChromeIconId('unfavourite');

  /// Pin, such as a message to the top of its chat.
  static const ChromeIconId pin = ChromeIconId('pin');

  /// Try again, such as a message that failed to send.
  static const ChromeIconId retry = ChromeIconId('retry');

  /// Select, such as a message to start a selection.
  static const ChromeIconId select = ChromeIconId('select');

  /// Select a run, such as every message up to this one.
  static const ChromeIconId selectUpTo = ChromeIconId('selectUpTo');

  /// Clear a selection.
  static const ChromeIconId deselect = ChromeIconId('deselect');

  /// Select text, such as within a selected message.
  static const ChromeIconId selectText = ChromeIconId('selectText');

  /// A record of events, such as a message's log.
  static const ChromeIconId log = ChromeIconId('log');

  /// Save to the device's gallery.
  static const ChromeIconId saveImage = ChromeIconId('saveImage');

  /// Save to a place the user picks.
  static const ChromeIconId saveAs = ChromeIconId('saveAs');

  /// Show where a file is, such as its folder.
  static const ChromeIconId folder = ChromeIconId('folder');

  /// An image, such as a row that copies one.
  static const ChromeIconId image = ChromeIconId('image');

  /// Take a pin off, such as a chat's from the top of the list.
  static const ChromeIconId unpin = ChromeIconId('unpin');

  /// Mute, such as a chat's notifications.
  static const ChromeIconId mute = ChromeIconId('mute');

  /// Unmute, such as a chat's notifications.
  static const ChromeIconId unmute = ChromeIconId('unmute');

  /// Move to the archive.
  static const ChromeIconId archive = ChromeIconId('archive');

  /// Take out of the archive.
  static const ChromeIconId unarchive = ChromeIconId('unarchive');

  /// Mark as read, such as a chat.
  static const ChromeIconId markRead = ChromeIconId('markRead');

  /// Mark as unread, such as a chat.
  static const ChromeIconId markUnread = ChromeIconId('markUnread');

  /// The user's own saved messages: a bookmark.
  static const ChromeIconId saved = ChromeIconId('saved');

  /// A message still on its way: a clock.
  static const ChromeIconId sending = ChromeIconId('sending');

  /// A message the server has: one check.
  static const ChromeIconId sent = ChromeIconId('sent');

  /// A message the others read: two checks.
  static const ChromeIconId read = ChromeIconId('read');

  /// A chat whose notifications are off, as a mark beside its title: a
  /// speaker crossed out.
  static const ChromeIconId muted = ChromeIconId('muted');

  /// A pinned item, as a mark beside small text (a chat's date in its
  /// list): a filled, tilted pin. The action of pinning is [pin].
  static const ChromeIconId pinned = ChromeIconId('pinned');

  /// A row that can be dragged to a new place: two bars.
  static const ChromeIconId reorder = ChromeIconId('reorder');

  /// A message that mentions the user, as a mark beside small text (a
  /// chat's unread mention in its list): an at sign.
  static const ChromeIconId mention = ChromeIconId('mention');

  /// Unread reactions to the user's messages, as a mark beside small text
  /// (a chat's in its list): a filled heart. A favourite is [favourite].
  static const ChromeIconId reaction = ChromeIconId('reaction');

  /// A camera, such as a button that opens one.
  static const ChromeIconId camera = ChromeIconId('camera');

  /// A video, or a file that holds one: a strip of film.
  static const ChromeIconId video = ChromeIconId('video');

  /// Audio, or a file that is played: a note.
  static const ChromeIconId audio = ChromeIconId('audio');

  /// A file with no picture of its own: a sheet with a folded corner.
  static const ChromeIconId file = ChromeIconId('file');

  /// Hide under a spoiler, such as media before it is sent: sparkles.
  static const ChromeIconId spoiler = ChromeIconId('spoiler');

  /// On to what follows, such as a row that opens a further page: a
  /// chevron pointing to the right. A right-to-left surface shows
  /// [previous] in its place.
  static const ChromeIconId next = ChromeIconId('next');

  /// Back to what came before, such as a title that leaves a further page:
  /// a chevron pointing to the left. A right-to-left surface shows [next]
  /// in its place.
  static const ChromeIconId previous = ChromeIconId('previous');

  /// Look at something before acting on it, such as the selected items.
  static const ChromeIconId preview = ChromeIconId('preview');

  /// Open in another app.
  static const ChromeIconId openExternal = ChromeIconId('openExternal');

  /// Take a group apart, such as an album into messages of its own.
  static const ChromeIconId ungroup = ChromeIconId('ungroup');

  /// The higher quality of a picture or a video.
  static const ChromeIconId highQuality = ChromeIconId('highQuality');

  /// What is gone some time after it is seen: a stopwatch.
  static const ChromeIconId timer = ChromeIconId('timer');

  /// Hide from sight, such as a picture of an album before it is sent: an eye
  /// crossed out. The entry of a menu that covers media is [spoiler].
  static const ChromeIconId hide = ChromeIconId('hide');

  /// Go to the next unread reaction, a control of its own: an outlined
  /// heart. The mark beside text is [reaction].
  static const ChromeIconId nextReaction = ChromeIconId('nextReaction');

  /// Change to the other camera while recording.
  static const ChromeIconId switchCamera = ChromeIconId('switchCamera');

  /// A camera's light, on.
  static const ChromeIconId flash = ChromeIconId('flash');

  /// A camera's light, off.
  static const ChromeIconId flashOff = ChromeIconId('flashOff');

  /// Opened only once: a one in a ring that is half broken.
  static const ChromeIconId viewOnce = ChromeIconId('viewOnce');

  /// Burning down: something that plays once, as it plays.
  static const ChromeIconId flame = ChromeIconId('flame');

  /// To the previous track.
  static const ChromeIconId skipPrevious = ChromeIconId('skipPrevious');

  /// To the next track.
  static const ChromeIconId skipNext = ChromeIconId('skipNext');

  /// Repeat what plays, over and over.
  static const ChromeIconId repeat = ChromeIconId('repeat');

  /// Repeat one track.
  static const ChromeIconId repeatOne = ChromeIconId('repeatOne');

  /// Play in a random order.
  static const ChromeIconId shuffle = ChromeIconId('shuffle');

  /// Play in the reversed order.
  static const ChromeIconId reversed = ChromeIconId('reversed');

  /// The volume, while it is low.
  static const ChromeIconId volumeLow = ChromeIconId('volumeLow');

  /// The volume.
  static const ChromeIconId volumeHigh = ChromeIconId('volumeHigh');

  /// Another device that what plays can sound on.
  static const ChromeIconId cast = ChromeIconId('cast');

  /// Adding something: a plus.
  static const ChromeIconId add = ChromeIconId('add');

  /// A language: a globe.
  static const ChromeIconId language = ChromeIconId('language');

  /// Every id the stock registry paints.
  static const List<ChromeIconId> stockIds = [
    emoji,
    keyboard,
    stickers,
    gif,
    send,
    confirm,
    voice,
    attach,
    addPhoto,
    search,
    close,
    backspace,
    reply,
    edit,
    lock,
    moveUp,
    moveDown,
    expand,
    enlarge,
    shrink,
    delete,
    back,
    more,
    forward,
    share,
    save,
    settings,
    play,
    pause,
    copy,
    link,
    code,
    favourite,
    unfavourite,
    pin,
    retry,
    select,
    selectUpTo,
    deselect,
    selectText,
    log,
    saveImage,
    saveAs,
    folder,
    image,
    unpin,
    mute,
    unmute,
    archive,
    unarchive,
    markRead,
    markUnread,
    saved,
    sending,
    sent,
    read,
    muted,
    pinned,
    reorder,
    mention,
    reaction,
    camera,
    video,
    audio,
    file,
    spoiler,
    next,
    previous,
    preview,
    openExternal,
    ungroup,
    highQuality,
    timer,
    hide,
    nextReaction,
    switchCamera,
    flash,
    flashOff,
    viewOnce,
    flame,
    skipPrevious,
    skipNext,
    repeat,
    repeatOne,
    shuffle,
    reversed,
    volumeLow,
    volumeHigh,
    cast,
    add,
    language,
  ];

  /// The stock ids painted as filled outlines rather than font glyphs:
  /// they cross-fade into another icon, never morph.
  static const List<ChromeIconId> markIds = [pinned, reorder, reaction];

  /// The stock ids painted as one stroked path of their own: a control's form
  /// of a mark, a camera's and a player's controls. They cross-fade into a font glyph.
  static const List<ChromeIconId> strokeIds = [
    nextReaction,
    switchCamera,
    flash,
    flashOff,
    viewOnce,
    flame,
    skipPrevious,
    skipNext,
    repeat,
    repeatOne,
    shuffle,
    reversed,
    volumeLow,
    volumeHigh,
    cast,
    add,
    language,
  ];
}
