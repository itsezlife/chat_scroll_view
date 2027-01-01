/// Where the models of speech come from, for what the privacy text says.
enum SpeechModelOrigin {
  /// The public repository of `mpx_speech`, on Hugging Face.
  publicRepository,

  /// The host's own.
  host,
}

/// What the privacy text speaks about. The words are
/// `SpeechStrings.privacyPoint`.
enum SpeechPrivacyTopic {
  /// Speech is written down here and is sent nowhere.
  onDevice,

  /// A server may hear a recording.
  server,

  /// The models come from Hugging Face, which sees the address they are fetched
  /// from.
  publicModels,

  /// The models come from the app's own server.
  hostModels,

  /// The user says which languages are here, and deletes them.
  ownChoice;

  /// What there is to say where recordings [mayLeaveDevice] and the models are
  /// from [origin].
  static List<SpeechPrivacyTopic> of({
    required bool mayLeaveDevice,
    required SpeechModelOrigin origin,
  }) => [
    if (mayLeaveDevice) server else onDevice,
    switch (origin) {
      SpeechModelOrigin.publicRepository => publicModels,
      SpeechModelOrigin.host => hostModels,
    },
    ownChoice,
  ];
}
