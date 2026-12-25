import 'dart:convert';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_records.dart';
import 'package:chat_ui/chat_ui.dart' show ChatReadingPositionStore;
import 'package:content_model/content_model.dart';

/// Saved reading position of each chat: one [ChatCenterBand] per chat id,
/// kept on the device across launches ([ChatRecords]).
final class ChatCenterBandStore implements ChatReadingPositionStore {
  /// A store over [storage].
  ChatCenterBandStore(KeyValueStore storage)
    : _records = ChatRecords(storage, namespace: namespace);

  /// The key-value namespace of every record.
  static const String namespace = 'chat_center_band';

  /// The schema version of a record; a record of another version is ignored.
  static const int version = 1;

  final ChatRecords _records;

  /// The Center Band saved for [chatId], or `null` when none is saved or the
  /// record cannot be read.
  ///
  /// Throws an [ArgumentError] for a [chatId] outside the key-value name
  /// alphabet.
  Future<ChatCenterBand?> read(ChatId chatId) async {
    final stored = await _records.read(chatId);
    if (stored == null || stored.version != version) return null;
    try {
      return const ChatCenterBandCodec().decode(stored.value);
    } on FormatException {
      return null;
    }
  }

  /// Saves [centerBand] for the chat whose [ChatId] is [chatKey], or removes
  /// the saved one when [centerBand] is `null`.
  ///
  /// [read] sees the write as soon as this is called; the returned future
  /// completes when it reaches the platform store.
  @override
  Future<void> write(String chatKey, ChatCenterBand? centerBand) =>
      _records.write(ChatId(chatKey), switch (centerBand) {
        final band? => StoredValue(
          const ChatCenterBandCodec().encode(band),
          version: version,
        ),
        null => null,
      });
}

/// A [ChatCenterBand] ↔ the text a [ChatCenterBandStore] keeps:
/// `<message id>:<offset from the message's top>`.
///
/// Decoding throws a [FormatException] for text that is not a whole number
/// and a finite one around one colon.
final class ChatCenterBandCodec extends Codec<ChatCenterBand, String> {
  /// The codec.
  const ChatCenterBandCodec();

  @override
  Converter<ChatCenterBand, String> get encoder => const _Encoder();

  @override
  Converter<String, ChatCenterBand> get decoder => const _Decoder();
}

final class _Encoder extends Converter<ChatCenterBand, String> {
  const _Encoder();

  @override
  String convert(ChatCenterBand input) =>
      '${input.messageId}:${input.offsetFromMessageTop}';
}

final class _Decoder extends Converter<String, ChatCenterBand> {
  const _Decoder();

  @override
  ChatCenterBand convert(String input) {
    if (input.split(':') case [final id, final offset]) {
      if ((int.tryParse(id), double.tryParse(offset)) case (
        final messageId?,
        final offsetFromMessageTop?,
      ) when offsetFromMessageTop.isFinite) {
        return ChatCenterBand(
          messageId: messageId,
          offsetFromMessageTop: offsetFromMessageTop,
        );
      }
    }
    throw FormatException('Expected <message id>:<offset>', input);
  }
}
