/// One of the device's own notification tones.
///
/// [uri] is how the system names it, the same at every launch; [file] is
/// where the app can read it, or null when only the system can.
typedef SystemTone = ({Uri uri, String title, Uri? file});

/// The device's own notification tones. A device with none to give is
/// [SystemTones.none].
abstract interface class SystemTones {
  /// The tones of a device whose own are not the app's to list.
  const factory SystemTones.none() = _NoSystemTones;

  /// The tones now, in the system's order. Throws when the system does not
  /// answer.
  Future<List<SystemTone>> list();

  /// Makes a file of [tone] the app can read, for one that has none;
  /// completes with where, or null when it cannot be read.
  Future<Uri?> bring(SystemTone tone);

  /// Names the app's own [file] so that a notification the system plays finds
  /// it; null where the system plays no file of an app's.
  Future<Uri?> nameOf(Uri file);
}

final class _NoSystemTones implements SystemTones {
  const _NoSystemTones();

  @override
  Future<List<SystemTone>> list() async => const [];

  @override
  Future<Uri?> bring(SystemTone tone) async => null;

  @override
  Future<Uri?> nameOf(Uri file) async => null;
}

/// Where the files of the tones the user added are kept.
abstract interface class ToneFiles {
  /// None: where a page or a test keeps no tones.
  const factory ToneFiles.none() = _NoToneFiles;

  /// Copies the file at [from] (a `file:` or a `data:` URI) in as [name].
  /// Throws when it cannot.
  Future<void> keep(Uri from, String name);

  /// Where the file [name] is, or null when it is gone.
  Future<Uri?> find(String name);

  /// Deletes the file [name]; one that is not there is none the less gone.
  Future<void> drop(String name);
}

final class _NoToneFiles implements ToneFiles {
  const _NoToneFiles();

  @override
  Future<void> keep(Uri from, String name) =>
      Future.error(UnsupportedError('No tones are kept here'));

  @override
  Future<Uri?> find(String name) async => null;

  @override
  Future<void> drop(String name) async {}
}
