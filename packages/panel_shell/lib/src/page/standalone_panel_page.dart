import 'package:chrome_foundation/chrome_foundation.dart' show ChromeIconId;
import 'package:flutter/widgets.dart';
import 'package:panel_shell/src/controller/panel_shell_controller.dart';
import 'package:panel_shell/src/event/panel_event.dart';
import 'package:panel_shell/src/page/panel_page.dart';
import 'package:panel_shell/src/page/panel_page_host.dart';
import 'package:panel_shell/src/widgets/panel_search_field.dart';
import 'package:panel_shell/src/widgets/panel_search_field_metrics.dart';

/// The connection of one page shown on a surface of its own, with no shell
/// around it: no tabs, no other page, no presentation and nothing remembered.
///
/// The page is built against [host] below [fieldScope], and is on screen and
/// at rest from the start. Its search and its events are those of a page in a
/// shell. Who creates it MUST [dispose] it; after that every call is a silent
/// no-op.
final class StandalonePanelPage {
  /// The page [id], which offers [capabilities].
  StandalonePanelPage({
    required String id,
    PageCapabilities capabilities = PageCapabilities.none,
  }) : _shell = PanelShellController.ofOne(
         PanelPage(
           id: id,
           // Never drawn: nothing shows the page's tab, and its owner builds
           // the page.
           tab: PanelTab(icon: ChromeIconId.search, labelKey: id),
           builder: (_, _) => const SizedBox.shrink(),
           capabilities: capabilities,
         ),
       )..updatePresence(visible: true, opening: false);

  final PanelShellController _shell;

  /// What the page is built against.
  late final PanelPageHost host = _shell.hostFor(_shell.pages.single.id);

  /// What the page asks for: a pick, a copy.
  Stream<PanelEvent> get events => _shell.events;

  /// Closes the search, forgetting its query.
  void closeSearch() => _shell.closeSearch();

  /// Takes the focus off the search field; the search stays open.
  void releaseSearchFocus() => _shell.releaseSearchFocus();

  /// Closes an open search; whether there was one to close.
  bool handleBack() => _shell.handleBack();

  /// [child] with what its inline search field needs, the field's text under
  /// [contextMenuBuilder] and the field as [metrics] measure it.
  Widget fieldScope({
    required Widget child,
    EditableTextContextMenuBuilder? contextMenuBuilder,
    PanelSearchFieldMetrics metrics = const PanelSearchFieldMetrics(),
  }) => PanelSearchFieldScope(
    controller: _shell,
    contextMenuBuilder: contextMenuBuilder,
    metrics: metrics,
    child: child,
  );

  /// Lets go of the page's controllers, its [host] with them.
  void dispose() => _shell.dispose();
}
