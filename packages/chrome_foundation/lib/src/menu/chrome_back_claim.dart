import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The claim on a page's back of a surface that is over the page without a
/// route of its own (a chrome menu, a peek): while it is held the page may
/// not pop, and a back goes to the newest claim.
///
/// The route tells a refused pop to everything registered on it, the page's
/// own [PopScope] included. A page whose scope steps back or leaves by itself
/// asks [isHeldOn] first, and does nothing under a claim.
final class ChromeBackClaim extends PopEntry<Object?> {
  /// Claims the back of [page], which [onBack] then hears; a surface over no
  /// page (null) claims nothing.
  ChromeBackClaim.hold(this._page, {required VoidCallback onBack})
    : _onBack = onBack {
    final page = _page;
    if (page == null) return;
    (_claims[page] ??= []).add(this);
    page.registerPopEntry(this);
  }

  static final Expando<List<ChromeBackClaim>> _claims = Expando();

  final ModalRoute<Object?>? _page;
  final VoidCallback _onBack;
  final ValueNotifier<bool> _$canPop = ValueNotifier<bool>(false);
  bool _released = false;

  /// Whether a surface over [page] has its back.
  static bool isHeldOn(ModalRoute<Object?>? page) =>
      page != null && (_claims[page]?.isNotEmpty ?? false);

  @override
  ValueListenable<bool> get canPopNotifier => _$canPop;

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    if (didPop || _released) return;
    if (_page case final page? when identical(_claims[page]?.last, this)) {
      _onBack();
    }
  }

  /// Gives the back to the page again; a second call does nothing.
  ///
  /// It holds until the event is over: the back that closed the surface is
  /// still being told to the page's other entries.
  void release() {
    if (_released) return;
    _released = true;
    scheduleMicrotask(() {
      if (_page case final page?) {
        _claims[page]?.remove(this);
        page.unregisterPopEntry(this);
      }
      _$canPop.dispose();
    });
  }
}
