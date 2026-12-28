/// The viewport's cue hook: its default is the system's haptics, and a host
/// replaces it.
///
/// **Seam:** `ChatViewportCues.play`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('by default a held message vibrates and the strip clicks', () async {
    final calls = <Object?>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    ChatViewportCue.values.forEach(ChatViewportCues.play);
    await pumpEventQueue();
    expect(calls, [null, 'HapticFeedbackType.selectionClick']);
  });

  testWidgets('a held message names its cue to the player in place', (
    tester,
  ) async {
    final cues = <ChatViewportCue>[];
    ChatViewportCues.play = cues.add;
    addTearDown(() => ChatViewportCues.play = ChatViewportCues.system);
    final selection = ChatSelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SelectableMessage(
          id: 1,
          controller: selection,
          allowed: ChatSelectionAllowed.all,
          chromeBuilder: (context, state, child) =>
              GestureDetector(onLongPress: state.onLongPress, child: child),
          child: const SizedBox(width: 200, height: 60, child: Text('m')),
        ),
      ),
    );
    await tester.longPress(find.text('m'));
    expect(cues, [ChatViewportCue.messageHeld]);
    await tester.longPress(find.text('m'));
    expect(cues, hasLength(1), reason: 'a selected one is not felt again');
    await tester.pumpAndSettle();
  });
}
