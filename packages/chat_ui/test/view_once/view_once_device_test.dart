/// The fake device of the view-once surface, held to the seam's contract.
library;

import 'package:chat_ui/testing.dart';

void main() {
  ViewOnceDeviceContract.run(() {
    final device = FakeViewOnceDevice();
    return ViewOnceDeviceHarness(
      device: device,
      isHidden: () => device.guarded?.isHidden ?? false,
      takeScreenshot: device.takeScreenshot,
      startRecording: device.startRecording,
      stopRecording: device.stopRecording,
    );
  });
}
