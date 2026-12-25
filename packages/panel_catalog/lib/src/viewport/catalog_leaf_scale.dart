import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// How large a host has each cell drawn now, for a grid that comes in cell by
/// cell.
///
/// The grid asks at every paint, and paints again when this notifies. Only the
/// cells' content is scaled, about each cell's middle: headers, messages and
/// where a press lands stay as they are.
abstract interface class CatalogLeafScale implements Listenable {
  /// The size of the content of the cell at [cell], as a part of its own;
  /// nothing of a cell at 0 is drawn.
  ///
  /// [cell] is in the viewport's coordinates, its top the viewport's top.
  double scaleAt(Rect cell);
}
