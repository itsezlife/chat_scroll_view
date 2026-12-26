import 'dart:convert';

import 'package:http/http.dart' as http;

/// Answers as the speech service gives them.
abstract final class DeepgramAnswers {
  /// Heard [text], each of [words] from its second on.
  static http.Response heard(String text, List<(String, num)> words) =>
      http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'metadata': {'duration': 2.5, 'channels': 1},
            'results': {
              'channels': [
                {
                  'detected_language': 'ru',
                  'alternatives': [
                    {
                      'transcript': text,
                      'confidence': 0.99,
                      'words': [
                        for (final (word, from) in words)
                          {
                            'word': word.toLowerCase(),
                            'punctuated_word': word,
                            'start': from,
                            'end': from + 0.3,
                            'confidence': 0.98,
                          },
                      ],
                    },
                  ],
                },
              ],
            },
          }),
        ),
        200,
        headers: const {'content-type': 'application/json'},
      );

  /// Refused with [status].
  static http.Response refused(int status) => http.Response(
    jsonEncode({
      'err_code': 'SOME_CODE',
      'err_msg': 'words for a person',
      'request_id': '0',
    }),
    status,
  );
}
