/// The build's configuration: what a build without defines runs with, what a
/// define of a closed set refuses, and that the README lists every define.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// The build was given a value it has no meaning for: the error names the
// define, so a failed start says which flag to fix.
Matcher _refuses(String define) => throwsA(
  isA<ArgumentError>()
      .having((error) => error.name, 'the define', define)
      .having((error) => error.invalidValue, 'the value', 'typo'),
);

void main() {
  test(
    'a build without defines runs offline from the chat list, its disk '
    'caches on, and of the lab the debug tools of a debug or profile build',
    () {
      for (final config in [const AppConfig(), AppConfig.fromEnvironment()]) {
        expect(config.backend, AppBackend.fake);
        expect(config.bundledMessages, BundledMessages.commentsWithShowcase);
        expect(config.startAt, StartDestination.chatList);
        expect(config.supabaseUrl, 'http://127.0.0.1:54321');
        expect(config.supabasePublishableKey, isEmpty);
        expect(config.backendChatId, 1);
        expect(config.messageLengthMax, 4096);
        expect(config.uploadServer, isNull);
        expect(config.giphyApiKey, isEmpty);
        expect(config.speechKey, isEmpty);
        expect(config.corpusDirectory, isEmpty);
        expect(config.resolveHistoryLinkPreviews, isFalse);
        expect(config.wallpaper, WallpaperChoice.mask);
        expect(config.wallpaperArtwork, WallpaperArtwork.bundled);
        expect(config.glassLite, isFalse);
        expect(config.frameTextures, isFalse);
        expect(config.lottieWorkers, 0);
        expect(config.emojiArtVersion, isEmpty);
        expect(config.diskCache, isTrue);
        expect(config.lab.scrollLab, isFalse);
        expect(config.lab.panelTrace, isFalse);
        expect(config.lab.frameCounterGifs, isFalse);
        expect(config.lab.debugTools, !kReleaseMode);
      }
    },
  );

  test('one place reads which server the app is on: the initialization', () {
    final readers = [
      for (final entry in Directory('lib').listSync(recursive: true))
        if (entry case File(:final path) when path.endsWith('.dart'))
          if (RegExp(
            r'\bAppBackend\b|\bconfig\.backend\b',
          ).hasMatch(entry.readAsStringSync()))
            path.split('/').last,
    ]..sort();
    expect(readers, ['app_config.dart', 'initialize_dependencies.dart']);
  });

  test('any switch of the lab turns the lab on', () {
    expect(const LabConfig(debugTools: false).enabled, isFalse);
    expect(const LabConfig(debugTools: true).enabled, isTrue);
    expect(const LabConfig(debugTools: false, scrollLab: true).enabled, isTrue);
    expect(
      const LabConfig(debugTools: false, panelTrace: true).enabled,
      isTrue,
    );
    expect(
      const LabConfig(debugTools: false, frameCounterGifs: true).enabled,
      isTrue,
    );
  });

  test('CHAT_SOURCE names the backend: `backend` is Supabase, every bundled '
      'source the in-process server', () {
    expect(AppBackend.fromValue('backend'), AppBackend.supabase);
    for (final source in [
      '',
      'comments',
      'showcase',
      'comments+showcase',
      'sizes',
    ]) {
      expect(AppBackend.fromValue(source), AppBackend.fake, reason: source);
    }
    expect(() => AppBackend.fromValue('typo'), _refuses('CHAT_SOURCE'));
  });

  test('CHAT_SOURCE names the bundled messages', () {
    expect(
      {
        for (final value in [
          '',
          'comments',
          'showcase',
          'comments+showcase',
          'sizes',
        ])
          value: BundledMessages.fromValue(value),
      },
      {
        '': BundledMessages.commentsWithShowcase,
        'comments': BundledMessages.comments,
        'showcase': BundledMessages.showcase,
        'comments+showcase': BundledMessages.commentsWithShowcase,
        'sizes': BundledMessages.sizes,
      },
    );
    expect(() => BundledMessages.fromValue('typo'), _refuses('CHAT_SOURCE'));
  });

  test('START_AT names the first page', () {
    expect(StartDestination.fromValue(''), StartDestination.chatList);
    expect(StartDestination.fromValue('list'), StartDestination.chatList);
    expect(StartDestination.fromValue('chat'), StartDestination.chat);
    expect(() => StartDestination.fromValue('typo'), _refuses('START_AT'));
  });

  test('WALLPAPER and WALLPAPER_ARTWORK name the wallpaper', () {
    expect(WallpaperChoice.fromValue(''), WallpaperChoice.mask);
    for (final choice in WallpaperChoice.values) {
      expect(WallpaperChoice.fromValue(choice.name), choice);
    }
    expect(() => WallpaperChoice.fromValue('typo'), _refuses('WALLPAPER'));

    expect(WallpaperArtwork.fromValue(''), WallpaperArtwork.bundled);
    for (final artwork in WallpaperArtwork.values) {
      expect(WallpaperArtwork.fromValue(artwork.name), artwork);
    }
    expect(
      () => WallpaperArtwork.fromValue('typo'),
      _refuses('WALLPAPER_ARTWORK'),
    );
  });

  test('the README\'s launch flags are the defines, each in the words of its '
      'doc comment', () {
    final source = File(
      'lib/src/common/config/app_config.dart',
    ).readAsStringSync();
    final documented = {
      for (final match in RegExp(
        r"((?:^ *///.*\n)+) *static const [^;]*?\.fromEnvironment\(\s*'(\w+)'",
        multiLine: true,
      ).allMatches(source))
        match.group(2)!: match
            .group(1)!
            .split('\n')
            .map((line) => line.trim().replaceFirst(RegExp('^/// ?'), ''))
            .where((line) => line.isNotEmpty)
            .join(' '),
    };
    final reads = RegExp(
      r'\.fromEnvironment\(\s*'
      "'",
    ).allMatches(source);
    expect(documented, hasLength(reads.length), reason: 'each has a comment');

    final flags = {
      for (final match
          in RegExp(r'^\| `([A-Z_]+)` \| (.+) \|$', multiLine: true).allMatches(
            File('README.md').readAsStringSync().split('## Launch flags').last,
          ))
        match.group(1)!: match.group(2)!,
    };
    expect(flags, documented);
  });

  test('no other file of the app reads a define', () {
    final reads = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (RegExp(
            r'\b(?:String|bool|int)\.(?:from|has)Environment\b',
          ).hasMatch(file.readAsStringSync()))
            file.path,
    ];
    expect(reads, ['lib/src/common/config/app_config.dart']);
  });
}
