import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_edit_hint.dart';
import 'package:attach_sheet/src/box/confirm_box_pictures.dart';
import 'package:attach_sheet/src/debug/attach_log.dart';
import 'package:attach_sheet/src/edit/attach_editor.dart';
import 'package:attach_sheet/src/files/intake_items.dart';
import 'package:attach_sheet/src/host/attach_caption_popup.dart';
import 'package:attach_sheet/src/host/attach_sheet_host.dart';
import 'package:attach_sheet/src/limits/attach_capabilities.dart';
import 'package:attach_sheet/src/panel/attach_interaction.dart';
import 'package:attach_sheet/src/panel/attach_send_controller.dart';
import 'package:attach_sheet/src/policy/attach_sheet_policy.dart';
import 'package:attach_sheet/src/policy/confirm_box_part_styles.dart';
import 'package:attach_sheet/src/policy/confirm_box_style.dart';
import 'package:attach_sheet/src/prepare/attach_preparation.dart';
import 'package:attach_sheet/src/sheet/attach_outcome.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show AttachStrings;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:mpx_library/mpx_library.dart';

/// Words of a confirm box in the chrome's language.
typedef ConfirmBoxWords = String Function(AttachStrings strings);

/// The button that ends a confirm box: Send, or Save for a message being
/// edited.
@immutable
final class ConfirmBoxSubmit {
  /// A button that says [label] and does [run].
  const ConfirmBoxSubmit({
    required this.label,
    required this.run,
    this.hasMenu = false,
  });

  /// What it says.
  final ConfirmBoxWords label;

  /// What it does.
  final VoidCallback run;

  /// Whether a right click on it opens the send menu.
  final bool hasMenu;
}

/// The state of one **confirm box**: the open's selection, the panel
/// (caption, options, send), and how files get in.
///
/// One box at a time: the host keeps the controller of the box that is
/// open and sends every later route (the dialog again, a drop, a paste) to
/// [addFiles] rather than opening a second box. [isOpen] says whether it is
/// still up.
///
/// `ConfirmBox.show` shows one. A box of the host's own listens with
/// [onOutcome] while it is up and closes with what comes, puts [submit] on its
/// button and [cancel] where it is given up, and shows [preparing]: what the
/// options remember, the preparation of the items and that a box ends once are
/// done here.
final class ConfirmBoxController {
  /// A box under [policy] over [selection].
  ConfirmBoxController({
    required this.policy,
    required this.selection,
    required this.intake,
    this.host = const AttachSheetHost(),
    RichText initialCaption = RichText.empty,
    this.store,
    this.preparation,
    this.isReplacing = false,
    this.saveDenial,
    bool? asFiles,
    IntakeItems? items,
    AttachCapabilities? capabilities,
    AttachEditor? editor,
    this.dropSource,
    this.onDropRefused,
    this.readFacts,
    KeyValueStore? hintStore,
  }) : items = items ?? IntakeItems(),
       style = _styleOf(policy, isReplacing: isReplacing) {
    panel = AttachSendController(
      selection: selection,
      policy: policy,
      host: host,
      initialCaption: initialCaption,
      initialOptions: SendOptions(asFiles: asFiles ?? false),
      onSend: (request) => unawaited(_send(request)),
      capabilities: capabilities,
      editor: editor,
      clipboard: host.captionClipboard,
      onPastedMedia: _pasted,
    );
    editHint = switch ((style.hint, hintStore)) {
      (final hint?, final store?) => ConfirmBoxEditHint(
        store,
        times: hint.times,
      ),
      _ => null,
    };
    _$initial = panel.options.value;
    _read(selection.items);
    selection.changes.addListener(_forgetError);
    panel.options.addListener(_forgetError);
    if (store case final store?) {
      unawaited(
        store.restore(_$initial).then((restored) {
          // An entry's choice (the "File" menu entry, the drop zone) wins
          // over what was remembered.
          final next = asFiles == null
              ? restored
              : restored.copyWith(asFiles: asFiles);
          _$initial = next;
          panel.options.value = next;
        }),
      );
    }
  }

  /// The family's values.
  final AttachSheetPolicy policy;

  /// The box's values.
  final ConfirmBoxStyle style;

  /// The open's selection (a desktop or web attach policy: no cap).
  final AttachSelection selection;

  /// The file dialog, for Add and Ctrl/Cmd+O.
  final FileIntake intake;

  /// Feedback and pickers.
  final AttachSheetHost host;

  /// Prepares a send before the box closes; null to leave it to the host.
  final AttachPreparation? preparation;

  /// Whether what is picked takes the place of an item already sent: the title
  /// says so. The [selection]'s limits hold the box to one item.
  final bool isReplacing;

  /// Why a message being edited cannot take an item now, as a file or as
  /// media; asked at Save, null saves it. The words show in the box, which
  /// stays open.
  final ConfirmBoxWords? Function(AttachItem item, {required bool asFile})?
  saveDenial;

  /// The box of a message being edited, where the style has one: it says Save
  /// and has no title, no way to take the item out and nothing of a send.
  ConfirmBoxEditStyle? get editStyle => isReplacing ? style.edit : null;

  static ConfirmBoxStyle _styleOf(
    AttachSheetPolicy policy, {
    required bool isReplacing,
  }) {
    final style = policy.confirmBox ?? ConfirmBoxStyle.$Desktop;
    return isReplacing ? style.editing : style;
  }

  /// What is wrong with an edit, under its caption; gone with the next change
  /// of the item. A host may set it.
  final ValueNotifier<ConfirmBoxWords?> error = ValueNotifier(null);

  void _forgetError() => error.value = null;

  /// The button that ends the box.
  late final ConfirmBoxSubmit submit = ConfirmBoxSubmit(
    label: editStyle == null
        ? (strings) => strings.sendAction
        : (strings) => strings.box.save,
    run: editStyle == null ? panel.send : _save,
    hasMenu: editStyle == null,
  );

  void _save() {
    // Saved already, or on its way: the panel ignores the press.
    if (panel.sent != null || panel.isWaiting.value) return;
    final item = selection.items.firstOrNull;
    if (item == null) return;
    final denial = saveDenial?.call(item, asFile: panel.options.value.asFiles);
    if (denial != null) {
      error.value = denial;
      return;
    }
    panel.send();
  }

  /// Opens the menu of the edited item; its preview sets it while it is up.
  @internal
  VoidCallback? itemMenu;

  /// The share of a send prepared so far; null while not preparing.
  final ValueNotifier<double?> preparing = ValueNotifier(null);

  /// Where the options are remembered (desktop: only with "Remember").
  final SendOptionStore? store;

  /// The intake files behind the items.
  final IntakeItems items;

  /// The drags over the box: a source of its own, not the one the chat under
  /// it hears; null for a box nothing is dropped on.
  final DropSource? dropSource;

  /// Called for each thing a drop on the box did not take, with why, and with
  /// [DropRefusal.notHere] for files that come, by whatever way, while the box
  /// prepares a send: what goes is what was in it at the press.
  final void Function(DropRefusal reason, IntakeFile? file)? onDropRefused;

  /// Reads what the intake does not tell of an item: how large its picture is,
  /// how long it plays (`AttachFactsReader.read`). Without it the box learns the
  /// ratio of a picture as it is drawn, and no video shows its length.
  final Future<AttachFacts> Function(AttachItem item)? readFacts;

  /// How many files are read at a time.
  static const int _lanes = 4;

  final Set<Future<void>> _reading = {};

  /// Completes once what is in the box is read, whatever came of it; at once
  /// when nothing is.
  Future<void> get factsRead async {
    while (_reading.isNotEmpty) {
      await Future.wait([..._reading]);
    }
  }

  /// Whether [factsRead] has something to wait for.
  bool get isReadingFacts => _reading.isNotEmpty;

  void _read(Iterable<AttachItem> items) {
    final read = readFacts;
    if (read == null) return;
    final unread = [
      for (final item in items)
        if (item.kind.isMedia &&
            (item.facts.dimensions == null ||
                (item.kind == AttachKind.video && item.facts.duration == null)))
          item,
    ];
    if (unread.isEmpty) return;
    late final Future<void> reading;
    reading = _readAll(unread, read).whenComplete(() {
      _reading.remove(reading);
    });
    _reading.add(reading);
  }

  // Told together: the layout they are in changes once.
  Future<void> _readAll(
    List<AttachItem> items,
    Future<AttachFacts> Function(AttachItem item) read,
  ) async {
    final facts = <AttachItemId, AttachFacts>{};
    final left = items.iterator;
    Future<void> lane() async {
      while (left.moveNext()) {
        final item = left.current;
        try {
          facts[item.id] = await read(item);
        } on Object catch (error) {
          AttachLog.log(AttachLog.panel, 'not measured: $error');
        }
      }
    }

    await Future.wait([for (var i = 0; i < _lanes; i++) lane()]);
    if (_isDisposed) return;
    // Nothing the user did: what the box says of an edit stays.
    final said = error.value;
    for (final MapEntry(key: id, value: read) in facts.entries) {
      selection.update(
        id,
        (item) => item.copyWith(
          facts: item.facts.measured(
            dimensions: read.dimensions,
            duration: read.duration,
          ),
        ),
      );
    }
    error.value = said;
  }

  /// The items' pictures and their sizes.
  late final ConfirmBoxPictures pictures = ConfirmBoxPictures(items);

  /// The host's emoji panel over the box; null for none, and for a footer
  /// without the button.
  late final AttachCaptionPopup? popup = _makePopup();
  bool _popupMade = false;
  AttachCaptionPopup? _makePopup() {
    _popupMade = true;
    // The island footer brings its own ways to an emoji.
    return style.footer == ConfirmBoxFooter.line
        ? host.createCaptionPopup(panel.caption)
        : null;
  }

  /// Whether to tell that a click on a photo edits it; null where the style
  /// has no such line or nothing keeps the count.
  late final ConfirmBoxEditHint? editHint;

  /// The caption, options and send.
  late final AttachSendController panel;

  bool _isDisposed = false;

  SendOptions _$initial = const SendOptions();
  ValueChanged<AttachOutcome>? _$onOutcome;
  bool _hasEnded = false;

  /// Whether "Remember" is ticked.
  final ValueNotifier<bool> remember = ValueNotifier(false);

  /// Whether the box is up, or about to be.
  bool get isOpen => _$onOutcome != null || _isOpening;
  bool _isOpening = false;

  /// Whether the box is on its way: [isOpen] before there is something to see.
  @internal
  set isOpening(bool isOpening) => _isOpening = isOpening;

  /// The options when the box opened, for "Remember"'s visibility.
  SendOptions get initialOptions => _$initial;

  /// Which options the box shows now.
  SendOptionVisibility get visibility => SendOptionVisibility(
    items: selection.items,
    caption: panel.caption.richText,
    options: panel.options.value,
    initial: _$initial,
    policy: selection.policy,
    limits: selection.limits,
  );

  /// Adds [files] to the box, classified as media or files; each refusal
  /// goes to the host. On the web an item already in the box (same name,
  /// size and modified time) is skipped. A box that takes one item takes the
  /// first of [files], and one that takes no media takes a picture as a file.
  /// An edit takes one file in the place of its item, whose spoiler it keeps,
  /// and none of several. While the box prepares a send it takes none, and
  /// says so ([onDropRefused]).
  void addFiles(Iterable<IntakeFile> files) {
    // A dialog or a read may end after the box has gone.
    if (_isDisposed) return;
    if (preparing.value != null) {
      if (files.isEmpty) return;
      return onDropRefused?.call(
        DropRefusal.notHere,
        files.length == 1 ? files.first : null,
      );
    }
    if (editStyle != null) return _put(files.toList());
    final limits = selection.limits;
    final added = <AttachItem>[];
    for (final file in limits.singleSelect ? files.take(1) : files) {
      if (style.dedupesByFacts && _holds(file)) continue;
      final item = items.itemOf(file, asMedia: _takesMedia);
      if (selection.contains(item.id)) continue;
      // Each file is its own attach: a denied kind is reported per file.
      if (selection.toggle(item) case AttachToggle$Refused(:final reason)) {
        panel.refused(item, reason, guarded: false);
      } else {
        added.add(item);
      }
    }
    _read(added);
  }

  void _put(List<IntakeFile> files) {
    if (files.length > 1) {
      error.value = (strings) => strings.box.oneFile;
      return;
    }
    if (files.isEmpty) return;
    final before = selection.items.firstOrNull;
    var item = items.itemOf(files.single, asMedia: _takesMedia);
    if (item.id == before?.id) return;
    if ((before?.spoiler ?? false) && item.effectiveKind.isMedia) {
      item = item.copyWith(spoiler: true);
    }
    if (selection.toggle(item) case AttachToggle$Refused(:final reason)) {
      return panel.refused(item, reason, guarded: false);
    }
    if (before != null) panel.editor?.drop(before);
    _read([item]);
  }

  bool get _takesMedia =>
      selection.limits.allowedKinds.any((kind) => kind.isMedia);

  bool _holds(IntakeFile file) => selection.items.any(
    (item) => switch (items.fileOf(item.id)) {
      final held? => held.dedupKey == file.dedupKey,
      null => false,
    },
  );

  /// Whether the box offers to edit [item]: a photo or a video of the box,
  /// with the host's editor, going as media.
  bool canEdit(AttachItem item) =>
      preparing.value == null &&
      !panel.options.value.asFiles &&
      (panel.editor?.canOpen(item) ?? false);

  /// Opens [item] in the editor over [context]; one at a time. One that
  /// cannot be opened is raised to the host.
  Future<void> edit(BuildContext context, AttachItem item) async {
    if (!canEdit(item)) return;
    if (item.effectiveKind == AttachKind.photo) editHint?.editorOpened();
    _forgetError();
    final opened = await panel.editor?.open(context, item) ?? true;
    if (!opened) host.interaction(const AttachInteraction.editNotOpened());
  }

  /// Takes the item [id] out of the box, and its edit with it.
  void remove(AttachItemId id) {
    for (final item in selection.items) {
      if (item.id != id) continue;
      selection.remove(id);
      panel.editor?.drop(item);
      return;
    }
  }

  /// Whether [item] goes as a file: it has a name and, where the policy's
  /// captions are the files' own, a caption.
  bool isFile(AttachItem item) =>
      panel.options.value.asFiles || !item.effectiveKind.isMedia;

  /// Whether [item] may be given a caption of its own.
  bool canCaption(AttachItem item) =>
      isFile(item) &&
      !isReplacing &&
      selection.policy.itemCaptions == ItemCaptions.files;

  /// The name of [item] without its ending, and the ending with its dot.
  static ({String stem, String ending}) nameOf(AttachItem item) {
    final name = item.facts.name ?? '';
    final dot = name.lastIndexOf('.');
    return dot <= 0
        ? (stem: name, ending: '')
        : (stem: name.substring(0, dot), ending: name.substring(dot));
  }

  /// Names the item [id] [stem], its ending kept. False for a name that is
  /// empty or, with the ending, over [ConfirmBoxStyle.nameLimit].
  bool rename(AttachItemId id, String stem) {
    final next = stem.trim();
    if (next.isEmpty) return false;
    for (final item in selection.items) {
      if (item.id != id) continue;
      final name = '$next${nameOf(item).ending}';
      if (name.length > style.nameLimit) return false;
      selection.update(id, (i) => i.copyWith(facts: i.facts.renamed(name)));
    }
    return true;
  }

  /// Opens the file dialog and adds what comes back; one dialog at a time.
  Future<void> pickAndAdd() => _pick(
    () async => addFiles(
      await intake.pickFiles(multiple: !selection.limits.singleSelect),
    ),
  );

  bool _picking = false;
  Future<void> _pick(Future<void> Function() pick) async {
    if (_picking) return;
    _picking = true;
    try {
      await pick();
    } finally {
      _picking = false;
    }
  }

  Future<bool> _pasted(List<PastedMedia> media) async {
    final files = await host.filesOfPasted(media);
    if (_isDisposed || files.isEmpty) return false;
    addFiles(files);
    return true;
  }

  /// Reads the clipboard's files and adds them.
  Future<void> paste(ClipboardReader reader) async =>
      addFiles(await reader.readFiles());

  /// Replaces the item [id] with one file from the dialog, in its place.
  Future<void> replace(AttachItemId id) => _pick(() => _replace(id));

  Future<void> _replace(AttachItemId id) async {
    final picked = await intake.pickFiles(multiple: false);
    if (picked.isEmpty) return;
    if (editStyle != null) return addFiles(picked);
    final file = items.itemOf(picked.first, asMedia: _takesMedia);
    // The same file again keeps its edit.
    final next = panel.editor?.edited(file) ?? file;
    final replaced = [
      for (final item in selection.items)
        if (item.id == id && item.id != next.id) item,
    ];
    selection.restore(
      AttachSelectionSnapshot([
        for (final item in selection.items) item.id == id ? next : item,
      ]),
    );
    if (panel.editor case final editor?) replaced.forEach(editor.drop);
    _read([next]);
  }

  /// Ticks or clears "Group items"; nothing where the rights forbid it.
  set grouped(bool grouped) {
    if (!selection.limits.groupingAllowed) return;
    panel.options.value = panel.options.value.copyWith(grouped: grouped);
  }

  /// Ticks or clears "Send as documents"; a choice the rights forbid
  /// reverts.
  set asFiles(bool asFiles) {
    if (asFiles && !selection.limits.sendAsFileAllowed) return;
    panel.options.value = panel.options.value.copyWith(asFiles: asFiles);
  }

  /// Hears how the box ends, once: a send with its items prepared, or a cancel
  /// with the caption to give back. What shows the box sets it while it is up,
  /// which makes it [isOpen], and null as it goes.
  // What is set is not read by anyone else.
  // ignore: avoid_setters_without_getters
  set onOutcome(ValueChanged<AttachOutcome>? onOutcome) {
    _$onOutcome = onOutcome;
    if (onOutcome != null) _hasEnded = false;
  }

  /// Gives the box up, also while it prepares a send.
  void cancel() => _end(AttachOutcome.cancelled(panel.caption.richText));

  void _end(AttachOutcome outcome) {
    final onOutcome = _$onOutcome;
    if (_hasEnded || onOutcome == null) return;
    _hasEnded = true;
    onOutcome(outcome);
  }

  // Send waits for every item to be prepared, but for the edited videos: the
  // message shows how far those are.
  Future<void> _send(SendRequest request) async {
    if (preparing.value != null || _hasEnded || _$onOutcome == null) return;
    if (store case final store?) {
      unawaited(store.save(request.options, remember: remember.value));
    }
    final preparation = this.preparation;
    if (preparation == null) return _end(AttachOutcome.send(request));
    preparing.value = 0;
    final prepared = await preparation.prepareAll(
      request,
      leavesEditedVideos: true,
      onProgress: (share) {
        if (!_isDisposed) preparing.value = share;
      },
    );
    if (_isDisposed) return;
    preparing.value = null;
    _end(AttachOutcome.send(request, prepared: prepared));
  }

  /// Releases the panel.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    selection.changes.removeListener(_forgetError);
    error.dispose();
    if (_popupMade) popup?.dispose();
    editHint?.dispose();
    pictures.dispose();
    panel.dispose();
    remember.dispose();
    preparing.dispose();
  }
}
