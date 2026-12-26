import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  ContentOpenedReportContract.run(() {
    final report = FakeContentOpenedReport();
    return ContentOpenedReportHarness(
      report: report,
      delivered: (chat) => report.delivered[chat] ?? const {},
      link: ({required up}) => report.online = up,
    );
  });

  test('FakeContentOpenedReport fails with its failure, keeping nothing', () {
    final report = FakeContentOpenedReport()..failure = Exception('full');

    expect(report.opened(const CachedChatId('a'), const {1}), throwsException);
    expect(report.calls, isEmpty);
  });
}
