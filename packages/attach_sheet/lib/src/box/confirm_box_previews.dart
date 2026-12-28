import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_file_row.dart';
import 'package:attach_sheet/src/box/confirm_box_group_view.dart';
import 'package:attach_sheet/src/box/confirm_box_single.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' hide RichText;

/// The previews of a confirm box: the send plan's groups, as they will go.
class ConfirmBoxPreviews extends StatelessWidget {
  /// The previews of the box in scope, [width] wide.
  const ConfirmBoxPreviews({
    required this.width,
    required this.slots,
    super.key,
  });

  /// How wide they are.
  final double width;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final style = box.style;
    final plan = planSend(
      SendRequest(
        items: box.selection.items,
        caption: RichText.empty,
        options: box.panel.options.value,
      ),
      box.selection.policy,
      box.selection.limits,
    );
    final sends = switch (plan) {
      SendPlan$Ready(:final sends) => sends,
      SendPlan$Rejected() => const <PlannedSend>[],
    };
    final children = [
      for (final send in sends)
        ...switch (send) {
          PlannedSend$Group(:final items, form: SendForm.media) => [
            ConfirmBoxGroupView(items: items, width: width, slots: slots),
          ],
          PlannedSend$Single(:final item, form: SendForm.media) => [
            ConfirmBoxSingle(
              key: ValueKey(item.id),
              item: item,
              width: width,
              slots: slots,
            ),
          ],
          PlannedSend$Group(:final items) => [
            for (final item in items)
              ConfirmBoxFileRow(item: item, width: width, slots: slots),
          ],
          PlannedSend$Single(:final item) => [
            ConfirmBoxFileRow(item: item, width: width, slots: slots),
          ],
          PlannedSend$Text() => const <Widget>[],
        },
    ];
    return Column(
      key: const ValueKey('confirm-box-blocks'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) SizedBox(height: style.blockSpacing),
          child,
        ],
      ],
    );
  }
}
