import 'dart:math' show min;

import 'package:attach_model/src/item/attach_item.dart';
import 'package:attach_model/src/item/attach_limits.dart';
import 'package:attach_model/src/policy/attach_policy.dart';
import 'package:attach_model/src/send/send_options.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// How a planned send goes: as media, as files, or as audio.
///
/// Items of one form share a send group; a change of form starts a new one.
enum SendForm {
  /// Photos, videos and animations shown as media.
  media,

  /// Documents, and media sent as files.
  file,

  /// Music and voice files.
  audio,
}

/// Which planned send carries the batch caption, per platform family.
enum CaptionPlacement {
  /// The first send's first item.
  firstSend,

  /// The first send's first item when the batch is grouped, else the last
  /// send.
  firstWhenGroupedElseLast,

  /// The first item of the last send when it is a media group, else the
  /// last item.
  lastMediaGroupElseLastItem,

  /// The first send's first item when there is one send; with more, a text
  /// send ahead of them and no caption on the media.
  firstSendOrTextAhead,
}

/// How the shared caption (the sheet's) and each item's own caption
/// relate, per platform family. What the picker viewer's caption edits for
/// the item shown, and what a plan sends.
enum ItemCaptions {
  /// The shared caption is the first item's own; every other item carries
  /// its own. While no other item has one, the viewer shows the shared
  /// caption on every item ("for all media"), and giving another item a
  /// different text ends that. A caption typed on an item not selected
  /// selects it; deselecting an item clears its caption; a reorder keeps
  /// each caption with its item, so the new first item's becomes the
  /// shared one.
  firstItem,

  /// The shared caption, while set, is every item's: the viewer shows it
  /// on every item and an edit edits it, and the plan places it once by
  /// [CaptionPlacement]. While it is empty each item keeps its own,
  /// selected or not, and sends it.
  forced,

  /// The shared caption is the last item's; every other item that goes as a
  /// file carries its own, one that goes as media none. The last item
  /// removed, the one before it takes the field with its own caption where
  /// the field is empty.
  files,

  /// One caption for the batch; items carry none.
  sharedOnly,
}

/// One **planned send**: a single item, a send group, or the caption sent
/// as text. The host makes each one message (or one grouped message).
@immutable
sealed class PlannedSend {
  const PlannedSend._();

  /// One item on its own, with the caption it carries: the batch caption,
  /// or the item's own.
  const factory PlannedSend.single(
    AttachItem item, {
    required SendForm form,
    RichText? caption,
  }) = PlannedSend$Single;

  /// A **send group** of two to ten items; [captionIndex] is the item that
  /// carries the batch [caption], when one does, and [itemCaptions] each
  /// item's own (null for none).
  factory PlannedSend.group(
    List<AttachItem> items, {
    required SendForm form,
    int? captionIndex,
    RichText? caption,
    List<RichText?>? itemCaptions,
  }) = PlannedSend$Group;

  /// The batch caption sent as text, ahead of the media.
  const factory PlannedSend.text(RichText caption) = PlannedSend$Text;
}

/// [PlannedSend.single].
final class PlannedSend$Single extends PlannedSend {
  /// One item.
  const PlannedSend$Single(this.item, {required this.form, this.caption})
    : super._();

  /// The item, as it is sent (what does not apply to its form
  /// cleared: a file's timer).
  final AttachItem item;

  /// How it goes.
  final SendForm form;

  /// The caption it carries: the batch caption, or the item's own.
  final RichText? caption;

  @override
  String toString() => 'PlannedSend.single(${item.id})';
}

/// [PlannedSend.group].
final class PlannedSend$Group extends PlannedSend {
  /// A send group.
  PlannedSend$Group(
    List<AttachItem> items, {
    required this.form,
    this.captionIndex,
    this.caption,
    List<RichText?>? itemCaptions,
  }) : items = List.unmodifiable(items),
       itemCaptions = List.unmodifiable(
         itemCaptions ?? List<RichText?>.filled(items.length, null),
       ),
       assert(items.length >= 2, 'a group of one is a single'),
       assert(
         itemCaptions == null || itemCaptions.length == items.length,
         'one own caption slot per item',
       ),
       assert(
         (captionIndex == null) == (caption == null),
         'a caption and its index come together',
       ),
       super._();

  /// The items, in selection order.
  final List<AttachItem> items;

  /// How they go.
  final SendForm form;

  /// The index into [items] of the item carrying [caption].
  final int? captionIndex;

  /// The batch caption, when this group carries it.
  final RichText? caption;

  /// Each item's own caption, in [items] order; null for none (and at
  /// [captionIndex], which the batch caption takes).
  final List<RichText?> itemCaptions;

  /// The caption item [index] carries: the batch caption at
  /// [captionIndex], else its own.
  RichText? captionOf(int index) =>
      index == captionIndex ? caption : itemCaptions[index];

  @override
  String toString() =>
      'PlannedSend.group(${items.map((i) => i.id).join(', ')})';
}

/// [PlannedSend.text].
final class PlannedSend$Text extends PlannedSend {
  /// The caption as text.
  const PlannedSend$Text(this.caption) : super._();

  /// The batch caption.
  final RichText caption;

  @override
  String toString() => 'PlannedSend.text()';
}

/// Why a send cannot be planned.
enum SendRejection {
  /// No items and no caption.
  empty,

  /// The caption is longer than the attach limits allow.
  captionTooLong,

  /// An item with a self-destruct timer was asked to be scheduled.
  timerWithSchedule,

  /// A schedule was asked for where the attach limits allow none.
  scheduleNotAllowed,
}

/// The **send plan**: the pure result of planning a send.
@immutable
sealed class SendPlan {
  const SendPlan._();
}

/// A plan the host can send: [sends] in order, every item once.
final class SendPlan$Ready extends SendPlan {
  /// A plan of [sends].
  SendPlan$Ready({
    required List<PlannedSend> sends,
    required this.caption,
    required this.options,
  }) : sends = List.unmodifiable(sends),
       super._();

  /// The planned sends, in order.
  final List<PlannedSend> sends;

  /// The batch caption the plan placed; empty for none.
  final RichText caption;

  /// The options the request was planned with, which preparation reads
  /// (high quality, as files, the video preset) and the host sends with
  /// (silent, schedule, caption above).
  final SendOptions options;
}

/// A send the plan refused.
final class SendPlan$Rejected extends SendPlan {
  /// A refusal for [rejection].
  const SendPlan$Rejected(this.rejection) : super._();

  /// Why.
  final SendRejection rejection;

  @override
  String toString() => 'SendPlan.rejected(${rejection.name})';
}

/// The length of [text]'s plain text in code points (`plain.runes.length`),
/// the unit of the message length budget (ADR 034).
int _codePoints(RichText? text) => text?.plain.runes.length ?? 0;

/// Plans [request] under [policy] and [limits]: cuts the items into planned
/// sends and places the caption.
///
/// Pure. Every item appears once, in selection order. Items share a send
/// group of at most [AttachPolicy.maxGroupSize] (or [AttachLimits.albumSize]
/// when that is smaller) when their form matches and
/// grouping is on; an item with a timer and an animation sent as media are
/// never grouped, and [AttachPolicy.ungroupsBatch] can turn grouping off for
/// the whole batch. Under "as files", timers are cleared. Spoilers never
/// change the grouping.
///
/// An item of kind file goes as a file whatever the options say, a library
/// photo or video picked that way too: it groups with files, and a timer or
/// a spoiler set on it is cleared.
SendPlan planSend(
  SendRequest request,
  AttachPolicy policy,
  AttachLimits limits,
) {
  final options = request.options;
  final caption = request.caption;
  if (request.items.isEmpty && caption.isEmpty) {
    return const SendPlan$Rejected(SendRejection.empty);
  }
  if (_codePoints(caption) > limits.captionLength ||
      request.items.any(
        (item) => _codePoints(item.caption) > limits.captionLength,
      )) {
    return const SendPlan$Rejected(SendRejection.captionTooLong);
  }
  final asFiles = options.asFiles && limits.sendAsFileAllowed;
  final items = [
    for (final item in request.items)
      _asSent(item, asFiles: asFiles, limits: limits),
  ];
  if (options.schedule != null) {
    if (!limits.scheduleAllowed) {
      return const SendPlan$Rejected(SendRejection.scheduleNotAllowed);
    }
    if (items.any((item) => item.timer != null)) {
      return const SendPlan$Rejected(SendRejection.timerWithSchedule);
    }
  }
  if (items.isEmpty) {
    return SendPlan$Ready(
      sends: [PlannedSend.text(caption)],
      caption: caption,
      options: options,
    );
  }

  // One-send mode groups whatever the options say: an album is one unit.
  final grouped =
      (options.grouped || limits.oneSend) &&
      limits.groupingAllowed &&
      !items.any((item) => policy.ungroupsBatch(item, asFiles: asFiles));
  final runs = _runs(
    items,
    asFiles: asFiles,
    grouped: grouped,
    maxSize: min(policy.maxGroupSize, limits.albumSize),
  );
  final own = _ownCaptions(
    items,
    caption,
    policy.itemCaptions,
    asFiles: asFiles,
  );
  return SendPlan$Ready(
    sends: _placeCaption(
      runs,
      caption,
      policy.captionPlacement,
      grouped,
      own: own,
    ),
    caption: caption,
    options: options,
  );
}

// --- Machinery ---

/// One run of items that go together, before the caption is placed.
typedef _Run = ({List<AttachItem> items, SendForm form});

/// Each item's own caption as it is sent, by item id: under
/// [ItemCaptions.firstItem] every item's but the first's (the batch caption
/// is that one, when set); under [ItemCaptions.forced] every item's while
/// no batch caption is set; under [ItemCaptions.files] those of the items sent
/// as files, but for the last (the batch caption is that one, when set); under
/// [ItemCaptions.sharedOnly] none.
Map<AttachItemId, RichText> _ownCaptions(
  List<AttachItem> items,
  RichText caption,
  ItemCaptions rule, {
  required bool asFiles,
}) {
  bool takes(int i) => switch (rule) {
    ItemCaptions.sharedOnly => false,
    ItemCaptions.forced => caption.isEmpty,
    ItemCaptions.firstItem => i > 0 || caption.isEmpty,
    ItemCaptions.files =>
      _formOf(items[i], asFiles: asFiles) != SendForm.media &&
          (i < items.length - 1 || caption.isEmpty),
  };
  return {
    for (var i = 0; i < items.length; i++)
      if (takes(i))
        items[i].id: ?switch (items[i].caption) {
          final own? when !own.isEmpty => own,
          _ => null,
        },
  };
}

AttachItem _asSent(
  AttachItem item, {
  required bool asFiles,
  required AttachLimits limits,
}) {
  // Neither applies to an item that is a file of its own kind.
  final isFile = item.kind == AttachKind.file;
  final clearTimer = asFiles || isFile || !limits.timerAllowed;
  final clearSpoiler = isFile || !limits.spoilerAllowed;
  if (!(clearTimer && item.timer != null) && !(clearSpoiler && item.spoiler)) {
    return item;
  }
  return item.copyWith(
    clearTimer: clearTimer,
    spoiler: clearSpoiler ? false : null,
  );
}

SendForm _formOf(AttachItem item, {required bool asFiles}) =>
    switch (item.effectiveKind) {
      AttachKind.audio => SendForm.audio,
      AttachKind.file => SendForm.file,
      AttachKind.photo ||
      AttachKind.video ||
      AttachKind.animation => asFiles ? SendForm.file : SendForm.media,
    };

List<_Run> _runs(
  List<AttachItem> items, {
  required bool asFiles,
  required bool grouped,
  required int maxSize,
}) {
  final runs = <_Run>[];
  _Run? open;
  for (final item in items) {
    final form = _formOf(item, asFiles: asFiles);
    // A timer or an animation shown as media always goes alone, on every
    // platform; the batch-wide rules are the policy's.
    final alone =
        !grouped ||
        item.timer != null ||
        (form == SendForm.media && item.isAnimated);
    if (alone) {
      open = null;
      runs.add((items: [item], form: form));
      continue;
    }
    if (open case final run?
        when run.form == form && run.items.length < maxSize) {
      run.items.add(item);
      continue;
    }
    open = (items: [item], form: form);
    runs.add(open);
  }
  return runs;
}

List<PlannedSend> _placeCaption(
  List<_Run> runs,
  RichText caption,
  CaptionPlacement placement,
  bool grouped, {
  required Map<AttachItemId, RichText> own,
}) {
  PlannedSend send(_Run run, {int? captionIndex, RichText? caption}) =>
      _sendOf(run, own, captionIndex: captionIndex, caption: caption);
  if (caption.isEmpty) return [for (final run in runs) send(run)];
  final last = runs.length - 1;
  switch (placement) {
    case CaptionPlacement.firstSend:
      return [
        for (var i = 0; i < runs.length; i++)
          send(runs[i], captionIndex: i == 0 ? 0 : null, caption: caption),
      ];
    case CaptionPlacement.firstWhenGroupedElseLast:
      final target = grouped ? 0 : last;
      return [
        for (var i = 0; i < runs.length; i++)
          send(
            runs[i],
            captionIndex: i != target
                ? null
                : grouped
                ? 0
                : runs[i].items.length - 1,
            caption: caption,
          ),
      ];
    case CaptionPlacement.lastMediaGroupElseLastItem:
      final lastRun = runs[last];
      final mediaGroup =
          lastRun.form == SendForm.media && lastRun.items.length > 1;
      return [
        for (var i = 0; i < runs.length; i++)
          send(
            runs[i],
            captionIndex: i != last
                ? null
                : mediaGroup
                ? 0
                : lastRun.items.length - 1,
            caption: caption,
          ),
      ];
    case CaptionPlacement.firstSendOrTextAhead:
      if (runs.length > 1) {
        return [PlannedSend.text(caption), for (final run in runs) send(run)];
      }
      return [send(runs.single, captionIndex: 0, caption: caption)];
  }
}

PlannedSend _sendOf(
  _Run run,
  Map<AttachItemId, RichText> own, {
  int? captionIndex,
  RichText? caption,
}) {
  final carried = captionIndex == null ? null : caption;
  if (run.items.length == 1) {
    final item = run.items.single;
    return PlannedSend.single(
      item,
      form: run.form,
      caption: carried ?? own[item.id],
    );
  }
  final index = carried == null ? null : captionIndex;
  return PlannedSend.group(
    run.items,
    form: run.form,
    captionIndex: index,
    caption: carried,
    itemCaptions: [
      for (var i = 0; i < run.items.length; i++)
        i == index ? null : own[run.items[i].id],
    ],
  );
}
