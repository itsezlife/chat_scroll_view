/// The app's texts come from the ARB files: no widget or controller of a
/// feature spells one itself. The lab's texts are the developers' and stay
/// where they are.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Every string literal, comments first so an apostrophe in one starts none.
// An interpolation may hold literals of its own, one level deep.
final RegExp _token = RegExp(
  r"//[^\n]*|/\*[\s\S]*?\*/|'''[\s\S]*?'''|"
  r'"""[\s\S]*?"""|'
  r"r'[^'\n]*'|"
  r"'(?:\\.|\$\{(?:[^{}']|\{[^{}]*\}|'[^'\n]*')*\}|[^'\\\n])*'|"
  r'"(?:\\.|[^"\\\n])*"',
);

final RegExp _interpolation = RegExp(r'\$\{[^}]*\}|\$\w+');

// What reads as words: Cyrillic, a capitalized word, two words in a row, or
// a word beside a value ("edited $time").
final RegExp _words = RegExp(
  r'[А-Яа-яЁё]|^\s*[A-Z][a-z]+|[A-Za-z]{2,} [A-Za-z]{2,}',
);
final RegExp _wordBesideValue = RegExp(r'^[ ·,.:•]*[a-z]+ ?$');

// The statements whose literals nobody but a developer reads: logs, thrown
// errors, `toString`, debug labels and font names.
final RegExp _developers = RegExp(
  r'\.log\(|\bl\.[a-z]\(|\bthrow\b|\bassert\(|toString\(\) =>|'
  r'debugLabel:|ErrorDescription\(|ideKeyboard\(|fontFamily|Expando<',
);

final RegExp _import = RegExp(r'^\s*(import|export|part|library)\b');

// The demo chats' names and closing messages are fixtures: what a server
// would send, in the language it was written in.
final RegExp _demoChat = RegExp(r'ChatListEntry\([^()]*\)');

/// Literals that read as words and are none of the app's texts, by the file
/// they are in.
const Map<String, Set<String>> _allowed = {
  // A message the demo's server posts.
  'account/controller/account_sync.dart': {
    r"'Posted while you were away (${i + 1} of $count)'",
  },
  // The letters drawn ahead of the first chat.
  'app/widget/glyph_warmup.dart': {
    "'abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789 '",
    "'абвгдеёжзийклмнопрстуфхцчшщъыьэюя АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ '",
  },
  // The names of the demo's senders.
  'chat/widget/chat_screen.dart': {"'Hixie'"},
  'composer/widget/chat_draft_preview_bubble.dart': {"'Hixie'"},
  'message/widget/message_bubble.dart': {
    "'Hixie'",
    "'AlexV525'",
    "'ColdPaleLight'",
  },
  'outbox/controller/app_outbox.dart': {"'Hixie'"},
  'settings/widget/settings_page.dart': {"'Ada'", "'Hixie'"},
  // A line measured for its height.
  'message/widget/emoji_message/emoji_header_panel.dart': {"'Ag'"},
};

bool _readsAsText(String literal) {
  final words = literal
      .substring(1, literal.length - 1)
      .replaceAll(_interpolation, '');
  return _words.hasMatch(words) ||
      (literal.contains(r'$') && _wordBesideValue.hasMatch(words));
}

/// The literals of [source] that read as a text of the app.
Iterable<(int line, String literal)> _textsOf(String source) sync* {
  final fixtures = [
    for (final match in _demoChat.allMatches(source)) (match.start, match.end),
  ];
  for (final match in _token.allMatches(source)) {
    final literal = match[0]!;
    if (literal.startsWith('//') || literal.startsWith('/*')) continue;
    if (!_readsAsText(literal)) continue;
    if (fixtures.any((it) => it.$1 < match.start && match.end < it.$2)) {
      continue;
    }
    final before = source.substring(0, match.start);
    final line = before.substring(before.lastIndexOf('\n') + 1);
    final statement = before.substring(
      before.lastIndexOf(RegExp(r';|[{}]\n')) + 1,
    );
    if (_import.hasMatch(line) || _developers.hasMatch(statement)) continue;
    yield ('\n'.allMatches(before).length + 1, literal);
  }
}

void main() {
  const root = 'lib/src/feature/';

  test('no widget or controller spells a text itself', () {
    final spelled = <String>[];
    final unused = {
      for (final MapEntry(key: path, value: literals) in _allowed.entries)
        for (final literal in literals) (path, literal),
    };
    final files = Directory(root).listSync(recursive: true).whereType<File>();
    for (final file in files) {
      final path = file.path.replaceAll(r'\', '/').substring(root.length);
      if (!RegExp('/(widget|controller)/').hasMatch(path) ||
          path.startsWith('lab/') ||
          !path.endsWith('.dart') ||
          path.endsWith('.freezed.dart')) {
        continue;
      }
      for (final (line, literal) in _textsOf(file.readAsStringSync())) {
        if (_allowed[path]?.contains(literal) ?? false) {
          unused.remove((path, literal));
        } else {
          spelled.add('$path:$line: $literal');
        }
      }
    }
    expect(spelled, isEmpty, reason: 'put the text into the ARB files');
    expect(unused, isEmpty, reason: 'the allow-list names what is gone');
  });

  test('a text is found, a key and a log are not', () {
    List<String> found(String source) => [
      for (final (_, literal) in _textsOf(source)) literal,
    ];

    expect(found("Text('Select text')"), ["'Select text'"]);
    expect(found("Text('Копировать')"), ["'Копировать'"]);
    expect(found(r"label('edited $time')"), [r"'edited $time'"]);
    expect(found("ValueKey<String>('chat-header-back')"), isEmpty);
    expect(found("Log.log('the sheet is not held');"), isEmpty);
    expect(found("// the sender's Name\nfinal a = 'x';"), isEmpty);
  });
}
