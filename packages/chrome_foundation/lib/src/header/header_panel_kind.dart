/// What a row under a screen's header is about: the name the order and the
/// replacement rule of a header panel stack go by.
///
/// Open: a host names rows of its own (`HeaderPanelKind('storage-notice')`)
/// and places them in the order it gives the stack.
extension type const HeaderPanelKind(String name) {
  /// The chat list's folder tabs.
  static const HeaderPanelKind tabs = HeaderPanelKind('tabs');

  /// A chat's topics.
  static const HeaderPanelKind topics = HeaderPanelKind('topics');

  /// A notice of the application (a hint, a warning) over a list.
  static const HeaderPanelKind notice = HeaderPanelKind('notice');

  /// The pinned message.
  static const HeaderPanelKind pinned = HeaderPanelKind('pinned');

  /// Report, block or add the person.
  static const HeaderPanelKind report = HeaderPanelKind('report');

  /// Requests to join.
  static const HeaderPanelKind requests = HeaderPanelKind('requests');

  /// Open a closed topic again.
  static const HeaderPanelKind restartTopic = HeaderPanelKind('restartTopic');

  /// The call under way.
  static const HeaderPanelKind call = HeaderPanelKind('call');

  /// An export under way.
  static const HeaderPanelKind export = HeaderPanelKind('export');

  /// An import of history into the chat under way.
  static const HeaderPanelKind importing = HeaderPanelKind('importing');

  /// The chat's group call, to join.
  static const HeaderPanelKind groupCall = HeaderPanelKind('groupCall');

  /// Something playing.
  static const HeaderPanelKind playing = HeaderPanelKind('playing');

  /// Something playing that is listened to now, not in the background
  /// (speech, not music). The same row may turn from one kind to the other.
  static const HeaderPanelKind listening = HeaderPanelKind('listening');

  /// The locations being shared.
  static const HeaderPanelKind liveLocation = HeaderPanelKind('liveLocation');

  /// The bots that act in the chat.
  static const HeaderPanelKind bots = HeaderPanelKind('bots');

  /// An advertisement.
  static const HeaderPanelKind ad = HeaderPanelKind('ad');

  /// A hint about the chat.
  static const HeaderPanelKind hint = HeaderPanelKind('hint');

  /// The fee of writing to the person.
  static const HeaderPanelKind fee = HeaderPanelKind('fee');

  /// Translate the chat.
  static const HeaderPanelKind translate = HeaderPanelKind('translate');
}
