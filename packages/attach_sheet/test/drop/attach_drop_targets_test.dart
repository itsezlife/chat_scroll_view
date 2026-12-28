/// Files dragged over places that lead to a chat (the rows of a chat list).
///
/// **Seam:** [AttachDropTargets] over a scripted drop source: which place is
/// lit, when one opens, what a drop on it does, what is refused and how.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

const _photos = DropOffer(items: [DropOfferItem(name: 'a.jpg', size: 1)]);
const _link = DropOffer(
  hasFiles: false,
  items: [DropOfferItem(isLocalFile: false)],
);

const IntakeFile _file = IntakeFile(
  source: IntakeSource.path('/p/a.jpg'),
  name: 'a.jpg',
  size: 1,
);

// Rows 100 tall; the third takes no files, below 300 there is none.
Offset _row(int index, [double dx = 10]) => Offset(dx, index * 100 + 50);

final class _Rig {
  _Rig(this.tester);

  final WidgetTester tester;
  final source = FakeDropSource();
  final log = <String>[];
  int? lit;
  int shift = 0;

  Future<void> pump({
    AttachSheetPolicy policy = const AttachSheetPolicy.desktop(),
    DropTargetsPolicy? targets,
    int? maxFileBytes,
    bool tells = true,
  }) => tester.pumpWidget(
    AttachDropTargets<int>(
      source: source,
      policy: policy,
      targets: targets,
      maxFileBytes: maxFileBytes,
      targetAt: (at) => at.dy < 300 ? at.dy ~/ 100 + shift : null,
      takes: (row) => row != 2,
      onLit: (row) => lit = row,
      onOpen: (row) => log.add('open $row'),
      onRelease: (row) => log.add('release $row'),
      onDrop: (files, row) => log.add('drop ${files.length} on $row'),
      onRefused: tells
          ? (reason, row) => log.add('${reason.name} ${row ?? ''}'.trim())
          : null,
      child: const SizedBox.expand(),
    ),
  );

  void over(Offset at, [DropOffer offer = _photos]) =>
      source.add(DropOver(position: at, offer: offer));

  void enter(Offset at, [DropOffer offer = _photos]) =>
      source.add(DropEnter(offer, position: at));
}

void main() {
  testWidgets('the row under the drag is lit at once, and one alone', (
    tester,
  ) async {
    final rig = _Rig(tester);
    await rig.pump();
    rig.enter(_row(0));
    expect(rig.lit, 0);
    rig.over(_row(1));
    expect(rig.lit, 1);
    rig.over(_row(2));
    expect(rig.lit, null, reason: 'it takes no files');
    rig.over(_row(1));
    expect(rig.lit, 1);
    rig.over(_row(5));
    expect(rig.lit, null, reason: 'no row there');
    rig
      ..over(_row(0))
      ..source.add(const DropLeave());
    expect(rig.lit, null);
  });

  testWidgets('a drag resting on a row for a second opens it, once; each move '
      'counts anew', (tester) async {
    final rig = _Rig(tester);
    await rig.pump();
    rig.enter(_row(0));
    await tester.pump(const Duration(milliseconds: 900));
    rig.over(_row(0, 11));
    await tester.pump(const Duration(milliseconds: 900));
    expect(rig.log, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(rig.log, ['open 0']);
    rig.over(_row(0, 12));
    await tester.pump(const Duration(seconds: 3));
    expect(rig.log, ['open 0'], reason: 'the drag has not left it');
    rig
      ..over(_row(1))
      ..over(_row(0));
    await tester.pump(const Duration(seconds: 1));
    expect(rig.log, ['open 0', 'open 0']);
  });

  testWidgets('a drag that goes on, leaves, is let go or rests where no files '
      'go opens nothing', (tester) async {
    final rig = _Rig(tester);
    await rig.pump();
    rig.enter(_row(0));
    await tester.pump(const Duration(milliseconds: 500));
    rig.over(_row(2));
    await tester.pump(const Duration(seconds: 2));
    rig
      ..over(_row(1))
      ..source.add(const DropLeave());
    await tester.pump(const Duration(seconds: 2));
    rig
      ..enter(_row(1))
      ..source.add(const DropRelease());
    await tester.pump(const Duration(seconds: 2));
    expect(rig.log, ['release 1']);
    rig.log.clear();
    rig.enter(_row(0), _link);
    expect(rig.lit, null, reason: 'a link is nothing to send');
    await tester.pump(const Duration(seconds: 2));
    expect(rig.log, isEmpty);
  });

  testWidgets('rows that move under a resting drag light the one there now, '
      'which gets its own second', (tester) async {
    final rig = _Rig(tester);
    await rig.pump();
    rig.enter(_row(0));
    rig.shift = 1;
    await tester.pump(const Duration(seconds: 1));
    expect(rig.log, isEmpty);
    expect(rig.lit, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(rig.log, ['open 1']);
  });

  testWidgets('a drop goes to the row it was let go on, also when the rows '
      'moved before the files were read', (tester) async {
    final rig = _Rig(tester);
    await rig.pump();
    rig.source.drop([_file], at: _row(1), offer: _photos);
    expect(rig.log, ['release 1', 'drop 1 on 1']);
    expect(rig.lit, null);

    rig.log.clear();
    const release = DropRelease(position: Offset(10, 50));
    rig
      ..enter(_row(0))
      ..source.add(release)
      ..shift = 1
      ..source.add(const DropDone([_file], release: release));
    expect(rig.log, ['release 0', 'drop 1 on 0']);
  });

  testWidgets('what is refused is told with why, and nothing is read', (
    tester,
  ) async {
    final rig = _Rig(tester);
    await rig.pump(maxFileBytes: 10);
    const large = DropOffer(items: [DropOfferItem(name: 'a.mov', size: 11)]);
    for (final (offer, at, answer, told) in [
      (_photos, _row(2), DropAnswer.refuse, ['notHere 2']),
      (large, _row(0), DropAnswer.refuse, ['tooLarge']),
      (_link, _row(0), DropAnswer.ignore, <String>[]),
      (_photos, _row(5), DropAnswer.ignore, <String>[]),
    ]) {
      rig.log.clear();
      expect(rig.source.answerTo(offer, at), answer);
      rig.source.drop([_file], at: at, offer: offer);
      expect(rig.log, told);
    }

    rig.log.clear();
    rig.source.drop(
      const [],
      at: _row(0),
      offer: _photos,
      refusals: const [DropRefusal.unreadable],
    );
    expect(rig.log, ['release 0', 'unreadable']);

    await rig.pump(tells: false);
    expect(
      rig.source.answerTo(_photos, _row(2)),
      DropAnswer.ignore,
      reason: 'a host that says nothing leaves it to the pointer',
    );
  });

  testWidgets('a host changes the wait, or takes the drops away', (
    tester,
  ) async {
    final rig = _Rig(tester);
    await rig.pump(
      targets: DropTargetsPolicy.$Desktop.copyWith(
        opensAfter: () => const Duration(milliseconds: 300),
      ),
    );
    rig.enter(_row(0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(rig.log, ['open 0']);

    await rig.pump(
      targets: DropTargetsPolicy.$Desktop.copyWith(opensAfter: () => null),
    );
    rig.over(_row(1));
    expect(rig.lit, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(rig.log, ['open 0']);

    await rig.pump(targets: DropTargetsPolicy.none);
    expect(find.byType(IntakeDropRegion), findsNothing);
  });

  test('only the desktop drags to rows', () {
    expect(
      const AttachSheetPolicy.desktop().dropTargets.opensAfter,
      const Duration(seconds: 1),
    );
    for (final policy in const [
      AttachSheetPolicy.android(),
      AttachSheetPolicy.ios(),
      AttachSheetPolicy.web(),
    ]) {
      expect(policy.dropTargets.takesDrops, isFalse, reason: '$policy');
    }
  });
}
