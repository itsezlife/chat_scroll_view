/// Files dragged over the chat list's rows: the row lights up, opens the chat
/// when they are held there and when they are let go, and the chat gets them;
/// a chat that takes no files says so.
///
/// **Seam:** the chat list screen over the demo's account sync and a scripted
/// drop source, the chat a page that receives dropped files.
library;

import 'package:attach_sheet/attach_sheet.dart' show AttachSheetPolicy;
import 'package:bulletins/bulletins.dart' show BulletinSurface;
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/model/chat_list_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_drop_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_dropped_files.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_ui/chat_ui.dart' show HeldOpenScope;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/chat_list_rig.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const _photos = DropOffer(items: [DropOfferItem(name: 'a.jpg', size: 1)]);

const IntakeFile _file = IntakeFile(
  source: IntakeSource.path('/p/a.jpg'),
  name: 'a.jpg',
  size: 1,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late FakeDropSource source;
  late List<String> log;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpList(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(480, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    source = FakeDropSource();
    log = [];
    dependencies = (await tester.runAsync(
      () => createTestDependencies(accountSync: true),
    ))!;
    addTearDown(dependencies.dispose);
    final facts = dependencies.account.chatFacts;
    final list = await ChatListRig.dependenciesOver(
      chatList: dependencies.accountSync.chatList,
      unsent: ChatListUnsent(
        statusOf: (_) => null,
        tops: () => const {},
        wasSent: (_) => false,
        changes: ValueNotifier<int>(0),
      ),
      capabilitiesOf: (entry) => facts
          .of(entry.id)
          .value
          .facts
          .rights
          .resolve(
            DateTime.now(),
            kind: entry.kind,
            messageLength: AppConfig.defaultMessageLengthMax,
          ),
    );
    await tester.pumpWidget(
      dependencies.inject(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              AppChrome(dependencies: dependencies.chrome, child: child!),
          home: ChatListScreen(
            dependencies: list,
            dropSource: source,
            attachPolicy: const AttachSheetPolicy.desktop(),
            chat: (context, entry) => _Chat(
              title: entry.title,
              onFiles: (files) =>
                  log.add('${entry.id}: ${files.map((f) => f.name).join()}'),
              onRefused: (reason) => log.add('${entry.id}: ${reason.name}'),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await settle(tester);
  }

  Finder row(String id) => find.byKey(ValueKey<Object>(CachedChatId(id)));

  bool isLit(WidgetTester tester, String id) {
    final tokens = ChromeThemeScope.chatListOf(tester.element(row(id)));
    final fill = tester.widget<ColoredBox>(
      find.descendant(of: row(id), matching: find.byType(ColoredBox)).first,
    );
    return fill.color != tokens.background;
  }

  testWidgets('a row under the drag is lit; held there the chat opens, and '
      'let go without a move it takes the files', (tester) async {
    await pumpList(tester);
    final at = tester.getCenter(row('ada'));
    source.add(DropEnter(_photos, position: at));
    await tester.pump();
    expect(isLit(tester, 'ada'), isTrue);
    expect(isLit(tester, 'grace'), isFalse);

    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('chat Ada'), findsOneWidget);
    expect(log, isEmpty);

    source.drop([_file], at: at, offer: _photos);
    await settle(tester);
    expect(log, ['ada: a.jpg']);
    expect(find.text('chat Ada', skipOffstage: false), findsOneWidget);
  });

  testWidgets('a drop opens the chat at once; its files follow when they are '
      'read', (tester) async {
    await pumpList(tester);
    final release = DropRelease(position: tester.getCenter(row('ada')));
    source
      ..add(DropEnter(_photos, position: release.position))
      ..add(release);
    await settle(tester);
    expect(find.text('chat Ada'), findsOneWidget);
    source.add(DropDone(const [_file], release: release));
    await tester.pump();
    expect(log, ['ada: a.jpg']);

    // Back, and once more: the files are a new drop's.
    Navigator.of(tester.element(find.text('chat Ada'))).pop();
    await settle(tester);
    source.drop([_file], at: tester.getCenter(row('ada')), offer: _photos);
    await settle(tester);
    expect(log, ['ada: a.jpg', 'ada: a.jpg']);
  });

  testWidgets('a channel the user only reads stays dark, does not open, and '
      'says why', (tester) async {
    await pumpList(tester);
    final at = tester.getCenter(row('release-train'));
    source.add(DropEnter(_photos, position: at));
    await tester.pump();
    expect(isLit(tester, 'release-train'), isFalse);
    await tester.pump(const Duration(seconds: 2));
    source.drop([_file], at: at, offer: _photos);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(ChatDropStrings.of(TestL10n.en).notHere), findsOneWidget);
    expect(find.byType(_Chat), findsNothing);
    expect(log, isEmpty);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
  });

  testWidgets('a file that cannot be read is told in the chat it was to go '
      'to', (tester) async {
    await pumpList(tester);
    source.drop(
      const [],
      at: tester.getCenter(row('ada')),
      offer: _photos,
      refusals: const [DropRefusal.unreadable],
    );
    expect(log, isEmpty, reason: 'the chat has not slid in');
    await settle(tester);
    expect(log, ['ada: unreadable']);
    expect(
      find.text(
        ChatDropStrings.of(TestL10n.en).unreadable,
        skipOffstage: false,
      ),
      findsNothing,
      reason: 'not on the list, under the chat',
    );
  });
}

// A chat ready at once.
class _Chat extends StatefulWidget {
  const _Chat({
    required this.title,
    required this.onFiles,
    required this.onRefused,
  });

  final String title;
  final ValueChanged<List<IntakeFile>> onFiles;
  final ValueChanged<DropRefusal> onRefused;

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) HeldOpenScope.ready(context);
    });
  }

  @override
  Widget build(BuildContext context) => BulletinSurface(
    child: ChatDroppedFilesReceiver(
      onFiles: (_, files) => widget.onFiles(files),
      onRefused: widget.onRefused,
      child: Center(child: Text('chat ${widget.title}')),
    ),
  );
}
