import 'package:chat_scroll_view_example/src/feature/audio/data/tone_ports.dart';
import 'package:flutter/services.dart';

/// The notification tones of an Android device, as its ringtone manager lists
/// them (`MainActivity` answers).
final class SystemTones$Android implements SystemTones {
  /// Asks over the app's own channel.
  const SystemTones$Android();

  static const MethodChannel _channel = MethodChannel(
    'chat_scroll_view_example/tones',
  );

  @override
  Future<List<SystemTone>> list() async => [
    for (final tone
        in await _channel.invokeListMethod<Object?>('list') ?? const [])
      if (tone case {'uri': final String uri, 'title': final String title})
        (
          uri: Uri.parse(uri),
          title: title,
          file: switch (tone) {
            {'path': final String path} => Uri.file(path),
            _ => null,
          },
        ),
  ];

  @override
  Future<Uri?> bring(SystemTone tone) async =>
      switch (await _channel.invokeMethod<String>('copy', '${tone.uri}')) {
        final path? => Uri.file(path),
        null => null,
      };

  @override
  Future<Uri?> nameOf(Uri file) async =>
      switch (await _channel.invokeMethod<String>('name', file.toFilePath())) {
        final uri? => Uri.parse(uri),
        null => null,
      };
}
