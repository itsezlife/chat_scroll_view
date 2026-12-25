import 'package:chat_scroll_view/src/chat_scroll/chat_data_source.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_common.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_scroll_controller.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../chat_message.dart';

// A fresh own row lands at the tail: the list pins it (every row moves up by
// its height) and the host slides the rows from that height below their
// place back to it, so on screen they translate up together. A row the
// slide brings into the viewport stays built and painted for every frame of
// it, at the slide's offset.

const double _rowHeight = 100;
const double _freshHeight = 400;
const int _history = 20;
const Duration _slideDuration = Duration(milliseconds: 320);

IChatMessage _msg(int id) => ChatMessage$User(
  id: id,
  sender: id == _history ? 'me' : 'peer',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  content: 'm$id',
);

class _Source extends ChatDataSource {
  _Source() {
    for (var i = 0; i < _history; i++) {
      upsertMessage(_msg(i));
    }
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: _history - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const [];
}

// The host's slide: from the fresh row's height to 0, linear.
final class _Slide extends ChangeNotifier implements ValueListenable<double> {
  _Slide(TickerProvider vsync) {
    _controller = AnimationController(vsync: vsync, duration: _slideDuration)
      ..addListener(notifyListeners);
  }

  late final AnimationController _controller;
  double _from = 0;

  @override
  double get value =>
      _controller.isAnimating ? _from * (1 - _controller.value) : 0;

  void start(double height) {
    _from = height;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

// The host's slide, while mounted.
_Slide? _liveSlide;

class _PaintProbe extends SingleChildRenderObjectWidget {
  const _PaintProbe({
    required this.id,
    this.onFirstLayout,
    super.key,
    super.child,
  });

  final int id;
  final ValueChanged<double>? onFirstLayout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPaintProbe(id, onFirstLayout);
}

class _RenderPaintProbe extends RenderProxyBox {
  _RenderPaintProbe(this.id, this.onFirstLayout);

  final int id;
  final ValueChanged<double>? onFirstLayout;
  bool _laidOut = false;

  @override
  void performLayout() {
    super.performLayout();
    if (_laidOut) return;
    _laidOut = true;
    onFirstLayout?.call(size.height);
  }

  // Its own layer: the row is in this frame's layer tree only when the
  // viewport painted it.
  @override
  bool get isRepaintBoundary => true;

  @override
  bool hitTestSelf(Offset position) => true;
}

class _Host extends StatefulWidget {
  const _Host({required this.source, required this.controller});

  final ChatDataSource source;
  final ChatScrollController controller;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final _Slide slide = _liveSlide = _Slide(this);

  @override
  void dispose() {
    slide.dispose();
    _liveSlide = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 400,
        height: 600,
        child: ChatScrollView(
          dataSource: widget.source,
          controller: widget.controller,
          isSelfMessage: (message) => message.sender == 'me',
          rowSlide: slide,
          messageBuilder: (context, id, message, status, runLayout) =>
              _PaintProbe(
                key: ValueKey(('row', id)),
                id: id,
                onFirstLayout: message?.sender == 'me' ? slide.start : null,
                child: SizedBox(
                  height: id == _history ? _freshHeight : _rowHeight,
                ),
              ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('the rows above the tail stay built and painted while a fresh '
      'own row slides them up', (tester) async {
    final source = _Source();
    final controller = ChatScrollController()..jumpTo(_history - 1);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);

    await tester.pumpWidget(_Host(source: source, controller: controller));
    await tester.pump();
    expect(controller.isAtTail.value, isTrue);

    // Rows 14..19 fill the viewport, 14 at the top.
    final before = {
      for (var id = 14; id < _history; id++)
        id: tester.getTopLeft(find.byKey(ValueKey(('row', id)))).dy,
    };
    expect(before[14], 0);

    source.insertMessage(_msg(_history), reason: 'send');
    var frames = 0;
    var started = false;
    final lastTop = Map.of(before);
    while (true) {
      await tester.pump(const Duration(milliseconds: 16));
      frames++;
      final slid = _liveSlide!.value;
      started |= slid > 0;
      expect(started, isTrue, reason: 'the fresh row starts the slide');
      for (final MapEntry(key: id, value: top0) in before.entries) {
        // The list pins the fresh row (rows up by its height) and the slide
        // draws them [slid] lower: the insert frame keeps every row where
        // it was.
        final expected = top0 - _freshHeight + slid;
        if (expected + _rowHeight <= 0) continue;
        final finder = find.byKey(ValueKey(('row', id)));
        expect(
          finder,
          findsOneWidget,
          reason: 'row $id at $expected is in the viewport (frame $frames)',
        );
        expect(
          tester.layers,
          contains(tester.renderObject(finder).debugLayer),
          reason: 'row $id at $expected is painted (frame $frames)',
        );
        final top = tester.getTopLeft(finder).dy;
        expect(top, moreOrLessEquals(expected), reason: 'row $id at the slide');
        expect(top, lessThanOrEqualTo(lastTop[id]!), reason: 'row $id rises');
        lastTop[id] = top;
        // A press lands on the row where it is drawn.
        final centre = tester.getCenter(finder);
        if (centre.dy > 0 && centre.dy < 600) {
          final hit = tester.hitTestOnBinding(centre);
          expect(
            hit.path.map((entry) => entry.target),
            contains(tester.renderObject(finder)),
            reason: 'row $id is hit where it is drawn (frame $frames)',
          );
        }
      }
      if (slid == 0) break;
    }
  });
}
