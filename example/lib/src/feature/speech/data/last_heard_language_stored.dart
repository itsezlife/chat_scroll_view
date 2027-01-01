import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:content_model/content_model.dart' show KeyValueStore;
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart' show SpokenLanguage;
import 'package:mpx_speech/mpx_speech.dart' show LastHeardLanguage;

/// The language the user was last heard in, kept on this device from one run to
/// the next. It goes nowhere else.
///
/// Null until [load] has read it. A language heard before that stays.
final class LastHeardLanguage$Stored implements LastHeardLanguage {
  /// Keeps it in [storage].
  LastHeardLanguage$Stored(KeyValueStore storage) : _storage = storage;

  /// The setting it is kept as.
  static const SettingDeclaration<SpokenLanguage?> setting = SettingDeclaration(
    namespace: 'speech_settings',
    key: 'last_heard_language',
    codec: SpokenLanguageCodec(),
    fallback: null,
  );

  final KeyValueStore _storage;
  SpokenLanguage? _language;
  StoredSetting<SpokenLanguage?>? _$setting;

  @override
  SpokenLanguage? get language => _language;

  @override
  set language(SpokenLanguage? language) {
    _language = language;
    _keep();
  }

  /// Reads what an earlier run heard.
  Future<void> load() async {
    final kept = _$setting = await setting.load(_storage);
    if (_language == null) {
      _language = kept.value.value;
    } else {
      _keep();
    }
  }

  void _keep() => unawaited(
    _$setting
        ?.set(_language)
        .catchError(
          (Object error, StackTrace stackTrace) =>
              l.w('The last heard language is not kept: $error', stackTrace),
        ),
  );

  /// Frees the setting.
  void dispose() => _$setting?.dispose();
}

/// A spoken language ↔ its tag. Decoding an empty text throws a
/// [FormatException].
final class SpokenLanguageCodec extends Codec<SpokenLanguage, String> {
  /// Creates the codec.
  const SpokenLanguageCodec();

  @override
  Converter<SpokenLanguage, String> get encoder =>
      const _SpokenLanguageEncoder();

  @override
  Converter<String, SpokenLanguage> get decoder =>
      const _SpokenLanguageDecoder();
}

final class _SpokenLanguageEncoder extends Converter<SpokenLanguage, String> {
  const _SpokenLanguageEncoder();

  @override
  String convert(SpokenLanguage input) => input.tag;
}

final class _SpokenLanguageDecoder extends Converter<String, SpokenLanguage> {
  const _SpokenLanguageDecoder();

  @override
  SpokenLanguage convert(String input) => input.isEmpty
      ? throw const FormatException('A language without a tag')
      : SpokenLanguage(input);
}
