/// A pure-Dart `package:listen` signal seen as Flutter foundation's
/// `Listenable` / `ValueListenable`.
///
/// The pure-Dart packages signal through `package:listen`; the Flutter
/// packages and hosts use foundation's family of the same names, which is a
/// different type. A Flutter package that consumes a pure-Dart seam's signal
/// adapts it here, at that boundary, and names no `listen` type itself.
library;

export 'src/listenable_bridge.dart';
