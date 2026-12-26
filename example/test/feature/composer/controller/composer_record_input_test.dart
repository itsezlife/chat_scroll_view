/// The composer's text as a recording touches it, held to the seam's contract.
///
/// **Seam:** `ComposerRecordInput` of a mounted `ChatScreen`, its keyboard
/// where the text input asked for it.
library;

import 'package:chat_scroll_view_example/src/feature/audio/widget/chat_record_layer.dart';
import 'package:chat_ui/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The keyboard comes with the type the field was attached with; a later one
  // does not raise it.
  bool isAsked(WidgetTester tester) {
    if (!tester.testTextInput.isVisible) return false;
    final attach = tester.testTextInput.log.lastWhere(
      (call) => call.method == 'TextInput.setClient',
    );
    final config = (attach.arguments as List<Object?>)[1]! as Map;
    return (config['inputType']! as Map)['name'] != 'TextInputType.none';
  }

  ChatRecordInputContract.run((tester) async {
    final rig = await SoundScreenRig.pump(tester);
    final input = tester
        .widget<ChatRecordLayer>(find.byType(ChatRecordLayer))
        .input;
    Future<void> settle() async {
      await rig.settle(4);
      rig.keyboard.rest(isAsked(tester) ? 300 : 0);
      await rig.settle();
    }

    // A wide chat opens with the focus in its field.
    input.releaseFocus();
    await settle();
    return ChatRecordInputHarness(
      input: input,
      settle: settle,
      close: rig.leave,
    );
  });
}
