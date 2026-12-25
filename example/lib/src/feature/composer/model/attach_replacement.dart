import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart' show AttachCapabilities;
import 'package:content_model/content_model.dart' show RichText;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// Puts [send]'s item into the message being edited, with its caption as the
/// text: from [prepared], or from [source] in the edit's own job.
typedef AttachReplaceCommit =
    void Function(
      PlannedSend$Single send, {
      PreparedMedia? prepared,
      PublishSource? source,
    });

/// An open of the picker that brings a sent message new media instead of a
/// send: one item of the kinds the message takes, with the message's text as
/// its caption. It reads and writes no attach draft and no remembered send
/// option, and gives no keyboard back when it closes.
final class AttachReplacement {
  /// An open that ends in [commit], or in [onCancelled].
  const AttachReplacement({
    required this.capabilities,
    required this.limits,
    required this.caption,
    required this.commit,
    this.onCancelled,
    this.denial,
    this.spoiler = false,
    this.offersMedia = true,
    this.offersFiles = true,
  });

  /// The chat's rights as the message narrows them: what it does not take is
  /// denied with the reason.
  final AttachCapabilities capabilities;

  /// One item, with none of the options of a send.
  final AttachLimits limits;

  /// The message's text as it is edited now.
  final RichText caption;

  /// Whether the page of photos and videos stands: an album of files takes
  /// none.
  final bool offersMedia;

  /// Whether the page of files stands: an album of photos takes none.
  final bool offersFiles;

  /// Whether what is picked goes as a file whatever it is.
  bool get asFile => !offersMedia && limits.sendAsFileAllowed;

  /// Whether what is picked starts behind a spoiler, as the media it replaces.
  final bool spoiler;

  /// Why what is picked cannot take the place now, in words; asked at Save by
  /// a box for edits, which shows them and stays.
  final String? Function(AttachItem item, {required bool asFile})? denial;

  /// Takes the item at Done.
  final AttachReplaceCommit commit;

  /// Takes the caption back when the picker closes without an item.
  final ValueChanged<RichText>? onCancelled;
}
