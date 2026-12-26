import 'package:content_model/testing.dart';

void main() {
  QuietModesContract.run(() {
    final modes = FakeQuietModes();
    return QuietModesHarness(
      modes: modes,
      report: modes.report,
      close: modes.dispose,
    );
  });
}
