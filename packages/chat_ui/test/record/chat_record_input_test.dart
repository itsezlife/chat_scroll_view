/// The fake text field of a recording, held to the seam's contract.
library;

import 'package:chat_ui/testing.dart';

void main() => ChatRecordInputContract.run(
  (tester) => ChatRecordInputHarness(input: FakeChatRecordInput()),
);
