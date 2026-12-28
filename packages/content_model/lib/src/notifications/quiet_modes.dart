import 'package:listen/listen.dart';

/// A state of the user or of their system in which it asks apps to be
/// quiet.
enum QuietMode {
  /// The system's own switch: do not disturb, a focus, quiet hours, an
  /// inhibited notification service.
  doNotDisturb,

  /// Something is shown to others or fills the screen: a presentation, a
  /// full-screen game.
  presenting,

  /// The screen is locked.
  locked,

  /// The user is not at the device.
  away,
}

/// The seam that tells which [QuietMode]s hold on this device.
///
/// It is for the sounds the app plays itself: a notification the system
/// draws already obeys them. Which of them silence a notice is
/// `NotificationPolicy.quietModes`; an implementation only reports, except
/// that it leaves out a mode the user told the app to pass over.
///
/// A platform that cannot tell reports none.
abstract interface class QuietModes {
  /// The modes that hold now. It answers at once, with none until the system
  /// has answered, and tells its listeners when the modes change, never when
  /// the same ones are reported again.
  ValueListenable<Set<QuietMode>> get active;
}
