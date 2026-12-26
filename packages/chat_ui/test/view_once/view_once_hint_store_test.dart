/// The hint counts that go with the app, held to the seam's contract.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';

void main() => ViewOnceHintStoreContract.run(ViewOnceHintStore$Memory.new);
