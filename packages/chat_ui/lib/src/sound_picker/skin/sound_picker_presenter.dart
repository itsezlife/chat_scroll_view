import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_style.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_surface.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_words.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_actions.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show NoticeTone;
import 'package:flutter/material.dart' show MaterialPageRoute;
import 'package:flutter/widgets.dart';

/// Tells the user [notice], in [words], on the surface [context] is on.
typedef SoundPickerNoticePresenter =
    void Function(BuildContext context, SoundPickerNotice notice, String words);

/// Makes the route of a sound picker's page.
typedef SoundPickerPageRoute = Route<void> Function(WidgetBuilder builder);

/// Opens a sound picker on what its style has for the window: a page, a sheet
/// or a box. One is up at a time.
///
/// ```dart
/// final presenter = SoundPickerPresenter(
///   style: SoundPickerStyle.of(platform),
///   pickFile: files.pickTone,
///   onNotice: (context, notice, words) =>
///       Bulletins.of(context).show(words), // the picker's own
///   pageRoute: (builder) => AppPageRoute(builder: builder),
/// );
/// presenter.open(context, create: () => SoundPickerController(...));
/// ```
final class SoundPickerPresenter {
  /// Opens pickers in [style].
  SoundPickerPresenter({
    required this.style,
    this.slots = const SoundPickerSlots(),
    this.pickFile,
    this.onShare,
    this.onNotice,
    this.pageRoute = _page,
  });

  static Route<void> _page(WidgetBuilder builder) =>
      MaterialPageRoute(builder: builder);

  /// How they look.
  final SoundPickerStyle style;

  /// The parts the host draws.
  final SoundPickerSlots slots;

  /// Lets the user pick a file; null where the host has none, and nothing can
  /// be added.
  final ToneFilePicker? pickFile;

  /// Shares the files of tones; null where that is not offered.
  final ValueChanged<List<NoticeTone>>? onShare;

  /// Tells the user what went wrong. Its context is on the picker, so that
  /// feedback the host lays over each surface shows over it.
  final SoundPickerNoticePresenter? onNotice;

  /// The route of a page.
  final SoundPickerPageRoute pageRoute;

  /// Whether one is up.
  bool get isOpen => _isOpen;
  bool _isOpen = false;

  /// Opens the picker [create] makes, over [context]; completes as it is left.
  /// [create] is not called while one is up. The picker is disposed as it is
  /// left, which saves what its policy saves then.
  ///
  /// [title], [subtitle] and [picture] say whose sound it is. The keyboard
  /// goes down as it opens, and stays down as it is left.
  Future<void> open(
    BuildContext context, {
    required SoundPickerController Function() create,
    String? title,
    String? subtitle,
    WidgetBuilder? picture,
  }) async {
    if (_isOpen) return;
    _isOpen = true;
    final key = GlobalKey();
    final picker = create();
    final actions = SoundPickerActions(
      picker: picker,
      pickFile: pickFile,
      onShare: onShare,
      onNotice: (notice) => _tell(key.currentContext, notice),
    );
    final form = style.form.of(
      ChromeWidthClass.fromSize(MediaQuery.sizeOf(context)),
    );
    // On a page of its own the text root is here; a sheet's route has one.
    Widget surface(BuildContext context) => SoundPickerSurface(
      key: key,
      picker: picker,
      actions: actions,
      style: style,
      form: form,
      slots: slots,
      title: title,
      subtitle: subtitle,
      picture: picture,
      onLeave: () => _leave(key.currentContext),
    );
    Widget rooted(BuildContext context) =>
        ChromeTextRoot(child: Builder(builder: surface));
    final barrier = style.colors(ChromeThemeScope.paletteOf(context)).barrier;
    try {
      switch (form) {
        case SoundPickerForm.page:
          SurfaceKeyboard.closeForOpen();
          await Navigator.of(context).push(pageRoute(rooted));
        case SoundPickerForm.sheet:
          await ChromeSheetRoute.show<void>(
            context,
            opening: style.surface.sheetOpening,
            barrierColor: barrier,
            builder: surface,
          );
        case SoundPickerForm.box:
          await ChromeBoxLayer.open<void>(
            context,
            barrierColor: barrier,
            barrierLabel: ChromeStringsScope.soundPickerOf(context).close,
            transitionDuration: ChromeMotionScope.of(
              context,
            ).speed.scale(style.surface.boxOpening),
            builder: rooted,
          );
      }
    } finally {
      _isOpen = false;
      actions.dispose();
      picker.dispose();
    }
  }

  void _tell(BuildContext? surface, SoundPickerNotice notice) {
    if (surface == null || !surface.mounted) return;
    onNotice?.call(
      surface,
      notice,
      SoundPickerWords.of(ChromeStringsScope.soundPickerOf(surface), notice),
    );
  }

  void _leave(BuildContext? surface) {
    final route = surface == null ? null : ModalRoute.of(surface);
    if (surface == null || route == null || !route.isActive) return;
    final navigator = Navigator.of(surface);
    route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
  }
}
