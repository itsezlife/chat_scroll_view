/// Which chrome the message menu takes in the app.
enum MessageMenuLook {
  /// The Android rows ([MessageMenuRow]) on the message menu glass, popping
  /// up from the corner by the press: both phones' menu.
  android,

  /// The pointer menu's rows and card, growing from the pointer.
  desktop,

  /// The viewport package's own rows and card, with the platform's appear
  /// motion.
  package,
}
