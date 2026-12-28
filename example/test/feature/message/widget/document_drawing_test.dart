import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatScrollView;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/lab_backend.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';

/// An SVG document's drawing in an open chat: it takes the icon's place when
/// the file arrives, with nothing else making the row lay out again.
void main() {
  for (final MapEntry(key: where, value: body) in {
    'alone in its message': '![diagram](file:diagram)',
    'inside a text': 'see ![diagram](file:diagram) here',
  }.entries) {
    testWidgets('a document $where is drawn when its file arrives, without '
        'another layout', (tester) async {
      final chat = await _Chat.open(tester, body: body);
      final area = chat.view;
      final icon = await chat.pixels(area);

      // Another surface of the same file: the row itself is not touched.
      final binding = chat.dependencies.assets.attach(
        BundledDocuments.document('diagram')!.key,
        const AssetSpec(pixelWidth: 40, pixelHeight: 40),
        const AssetProfile(),
      );
      addTearDown(binding.detach);
      chat.server.requests.refusals.clear();
      final layouts = await chat.layoutsDuring(() async {
        binding.download();
        await chat.changed(area, from: icon);
      });

      expect(layouts, isEmpty);
      await chat.close();
    });
  }

  testWidgets('the tap on a file row that downloads the document draws it in '
      'the row and in the text above it', (tester) async {
    final chat = await _Chat.open(
      tester,
      body: '![diagram](file:diagram)',
      withFile: true,
    );
    final row = tester.getRect(find.byType(MediaRowCell));
    final inRow = Rect.fromLTWH(row.left, row.top, row.height, row.height);
    final inText = Rect.fromLTRB(
      chat.view.left,
      chat.view.top,
      chat.view.right,
      row.top - 10,
    );
    final rowIcon = await chat.pixels(inRow);
    final textIcon = await chat.pixels(inText);

    chat.server.requests.refusals.clear();
    await tester.tapAt(inRow.center);
    // The row's own control turns while it loads: the end is what counts.
    await chat.changed(inText, from: textIcon);
    await chat.changed(inRow, from: rowIcon);
    await chat.settle();

    expect(await chat.pixels(inText), isNot(orderedEquals(textIcon)));
    // The drawing's own dots, which neither the icon nor a control has.
    expect(await chat.hasDrawing(inRow), isTrue);
    expect(await chat.hasDrawing(inText), isTrue);
    await chat.close();
  });
}

/// An open chat whose server has refused every file so far, so that the
/// documents in it show their icons.
final class _Chat {
  _Chat._(this._tester, this.dependencies);

  final WidgetTester _tester;
  final Dependencies dependencies;
  final GlobalKey _picture = GlobalKey();

  late final server = LabBackend(dependencies.account).server!;

  static Future<_Chat> open(
    WidgetTester tester, {
    required String body,
    bool withFile = false,
  }) async {
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    final chat = _Chat._(tester, dependencies);
    chat.server.requests.refusals[ChatServerRequest.file] = 'closed';

    final document = BundledDocuments.document('diagram')!;
    final at = DateTime(2026, 12, 26);
    ChatMessage$User message(int id, String text, [List<MediaItem>? media]) =>
        ChatMessage$User(
          id: id,
          sender: 'Ada',
          createdAt: at,
          updatedAt: at,
          content: text,
          media: media ?? const [],
        );
    final source = GeneratedChatDataSource(messageCount: 2)
      ..upsertMessages([
        message(0, body),
        if (withFile)
          message(1, '', [
            MediaItem(
              id: const MediaItemId('1.0'),
              descriptor: ContentDescriptor(
                key: document.key,
                semanticKind: SemanticKind.unknown,
                mediaForm: MediaForm.vectorImage,
                fileName: document.name,
                mimeType: document.mimeType,
              ),
              kind: MediaItemKind.file,
            ),
          ])
        else
          message(1, 'below'),
      ]);
    await tester.pumpWidget(
      dependencies.inject(
        RepaintBoundary(
          key: chat._picture,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => AppChrome(
              dependencies: dependencies.chrome,
              child: MessageMarkdownTheme(child: ChatWidthTheme(child: child!)),
            ),
            home: ChatScreen(
              dependencies: dependencies.chat,
              chatId: const ChatId('chat'),
              kind: ChatDeliveryKind.group,
              chats: ChatRepository$Lab(
                dependencies.chat,
                source: () async => source,
              ),
              softKeyboard: keyboard,
              title: 'Team',
            ),
          ),
        ),
      ),
    );
    await chat.settle();
    expect(find.byType(ChatScrollView), findsOneWidget);
    return chat;
  }

  /// Between the header and the composer, where the messages are.
  Rect get view => _tester
      .getRect(find.byType(ChatScrollView))
      .deflate(1)
      .intersect(const Rect.fromLTRB(0, 70, 800, 540));

  Future<void> _step() async {
    // Real time: the decode runs in its worker.
    await _tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await _tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> settle() async {
    for (var i = 0; i < 40; i++) {
      await _step();
    }
  }

  /// Frames until [area] shows other pixels than [from].
  Future<void> changed(Rect area, {required Uint8List from}) async {
    for (var i = 0; i < 200; i++) {
      await _step();
      if (!listEquals(await pixels(area), from)) return;
    }
    fail('nothing was drawn in $area');
  }

  /// The render objects laid out while [body] runs.
  Future<List<String>> layoutsDuring(Future<void> Function() body) async {
    final layouts = <String>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message case final line? when line.startsWith('Laying out')) {
        layouts.add(line);
      } else {
        print(message, wrapWidth: wrapWidth);
      }
    };
    debugPrintLayouts = true;
    try {
      await body();
    } finally {
      debugPrintLayouts = false;
      debugPrint = print;
    }
    return layouts;
  }

  /// The RGBA pixels on screen in [area].
  Future<Uint8List> pixels(Rect area) async => (await _tester.runAsync(
    () async {
      final boundary =
          _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final width = image.width;
      image.dispose();
      final cut = BytesBuilder();
      for (var y = area.top.ceil(); y < area.bottom.floor(); y++) {
        cut.add(
          Uint8List.sublistView(
            data,
            (y * width + area.left.ceil()) * 4,
            (y * width + area.right.floor()) * 4,
          ),
        );
      }
      return cut.toBytes();
    },
  ))!;

  /// Whether the document's yellow dots are in [area].
  Future<bool> hasDrawing(Rect area) async {
    final data = await pixels(area);
    for (var i = 0; i < data.length; i += 4) {
      if (data[i] > 220 && data[i + 1] > 180 && data[i + 2] < 140) return true;
    }
    return false;
  }

  Future<void> close() async {
    await _tester.pumpWidget(const SizedBox());
    await _tester.pump(const Duration(seconds: 2));
  }
}
