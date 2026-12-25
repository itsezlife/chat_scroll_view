import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeAlert, ChromeInk, ChromeInkKind;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart'
    show MediaDimensions, TypefaceKey, VideoOutput;
import 'package:mpx_editor/mpx_editor.dart';

/// The media editor in the app's words: its own look, with every label in
/// the language of the app's chrome strings, and the app's press feedback.
abstract final class DemoEditorSkin {
  /// The editor's skin on the platform of [context].
  static EditorSkin of(BuildContext context) =>
      EditorSkin(lookFor(EditPolicyScope.environmentOf(context)));

  /// The preset of [environment] with the app's words.
  static EditorLook lookFor(EditEnvironment environment) {
    final preset = EditorLook.forEnvironment(environment);
    return preset.copyWith(
      labels: _labels,
      colours: _colours,
      press: preset.press.copyWith(builder: () => _pressed),
      draw: preset.draw.copyWith(labels: _draw),
    );
  }

  // Every button, menu and sheet of the editor presses as the chat's do.
  static Widget _pressed(BuildContext context, EditorPressFeedback press) {
    final kind = ChromeInkKind.forPlatform(defaultTargetPlatform);
    final ink = ChromeInk(
      kind: kind,
      onTap: press.onPressed,
      color: switch (kind) {
        ChromeInkKind.highlight => press.tokens.pressFill,
        ChromeInkKind.ripple || ChromeInkKind.pointer => press.splash,
      },
      hoverColor: press.tokens.hoverFill,
      circleRadius: press.radius,
      // A row's plate may be opaque: over its words it would hide them.
      behindChild: press.radius == null,
      borderRadius: BorderRadius.circular(press.corners),
      child: press.child,
    );
    return switch (press.onHeld) {
      final onHeld? => GestureDetector(onLongPress: onHeld, child: ink),
      null => ink,
    };
  }

  /// Asks before changes are dropped, in the app's own alert over the editor
  /// ([EditSlots.confirmDiscard]).
  static Future<bool> confirmDiscard(
    BuildContext context,
    EditDiscardReason reason,
  ) async =>
      await ChromeAlert.show(
        context,
        title: _labels.discardTitle,
        message: _labels.discardText,
        confirm: _labels.discard,
        cancel: _labels.cancel,
      ) ??
      false;

  /// What to say of content that moved in the editor and is not in the result
  /// as it was.
  static String motionLost(MotionLoss loss) => switch (loss) {
    MotionLoss.still => _labels.motionStill,
    MotionLoss.order => _labels.motionReordered,
  };

  static const EditorLabels _labels = EditorLabels(
    done: 'Готово',
    cancel: 'Отмена',
    reset: 'Сбросить',
    auto: 'Авто',
    undo: 'Отменить',
    redo: 'Повторить',
    discardTitle: 'Отменить изменения',
    discardText: 'Вы точно хотите отменить все изменения?',
    discard: 'Не сохранять',
    notOpened: 'Не удалось открыть',
    notEncodable: 'На этом устройстве это видео нельзя изменить',
    notRestored: 'Не удалось открыть прошлые изменения',
    notFinished: 'Изменения не сохранены',
    videoTooLarge: 'Видео слишком большое для отправки',
    paintFull: 'Больше рисовать нельзя: нет места',
    photoQuality: 'Высокое качество',
    photoHd: 'HD',
    photoSd: 'SD',
    frame: 'Обрезка',
    wheel: 'Выравнивание',
    turn: 'Повернуть',
    mirror: 'Отразить',
    ratios: 'Соотношение сторон',
    ratioFree: 'Свободно',
    ratioOriginal: 'Оригинал',
    ratioSquare: 'Квадрат',
    corners: 'Углы',
    cornersHint: 'Выберите, насколько скруглить углы.',
    cornersLarge: 'Большие',
    cornersMedium: 'Средние',
    cornersSmall: 'Маленькие',
    cornersNone: 'Без скругления',
    adjust: 'Коррекция',
    tints: 'Оттенки',
    blur: 'Размытие',
    curves: 'Кривые',
    skin: 'Сглаживание кожи',
    enhance: 'Улучшение',
    exposure: 'Экспозиция',
    contrast: 'Контраст',
    saturation: 'Насыщенность',
    warmth: 'Теплота',
    fade: 'Выцветание',
    highlights: 'Света',
    shadows: 'Тени',
    vignette: 'Виньетка',
    grain: 'Зерно',
    sharpen: 'Резкость',
    brightness: 'Яркость',
    tintShadows: 'Тени',
    tintHighlights: 'Света',
    intensity: 'Интенсивность',
    none: 'Нет',
    blurOff: 'Выкл.',
    blurRadial: 'Круговое',
    blurLinear: 'Линейное',
    curveAll: 'Все',
    curveRed: 'Красный',
    curveGreen: 'Зелёный',
    curveBlue: 'Синий',
    brush: 'Рисунок',
    shapes: 'Фигуры',
    text: 'Текст',
    stickers: 'Стикеры',
    allColours: 'Все цвета',
    trim: 'Обрезка по времени',
    mute: 'Без звука',
    quality: 'Качество',
    cover: 'Обложка',
    muted: 'Видео отправится без звука',
    unmuted: 'Видео отправится со звуком',
    qualityFixed: 'Видео слишком маленькое для выбора качества',
    qualityLow: 'Низкое',
    qualityHigh: 'Высокое',
    play: 'Воспроизвести',
    pause: 'Пауза',
    qualityWhole: 'Оригинал',
    setCover: 'Выбрать обложку',
    coverFromPhotos: 'Из галереи',
    trimStart: 'Начало',
    trimEnd: 'Конец',
    position: 'Позиция',
    describeVideo: _videoLine,
    cutout: 'Вырезать',
    cutoutHint: 'Нажмите на объект, чтобы вырезать его',
    undoCut: 'Вернуть фон',
    erase: 'Стереть',
    restore: 'Восстановить',
    outline: 'Контур',
    brushSize: 'Размер',
    notCutOut: 'Не удалось вырезать объект',
    motionStill: 'Анимация здесь не проигрывается',
    motionReordered: 'Порядок некоторых элементов изменился',
  );

  // `1280x720, 0:08, ~2,3 МБ`: the lengths and sizes of the app's strings.
  static String _videoLine(VideoOutput output) {
    final MediaDimensions(:width, :height) = output.compression.size;
    final media = demoChromeStrings.media;
    return [
      '${width}x$height',
      media.duration(output.duration),
      if (output.estimatedBytes case final bytes?) '~${media.size(bytes)}',
    ].join(', ');
  }

  static const ColorLabels _colours = ColorLabels(
    grid: 'Сетка',
    spectrum: 'Спектр',
    sliders: 'Ползунки',
    red: 'Красный',
    green: 'Зелёный',
    blue: 'Синий',
    opacity: 'Непрозрачность',
    hex: 'Цвет в HEX #',
    eyedropper: 'Взять цвет с изображения',
    done: 'Готово',
    cancel: 'Отмена',
    close: 'Закрыть',
    color: 'Цвет',
  );

  static const EditorDrawLabels _draw = EditorDrawLabels(
    pen: 'Ручка',
    marker: 'Маркер',
    neon: 'Неон',
    arrowBrush: 'Кисть-стрелка',
    eraser: 'Ластик',
    blur: 'Размытие',
    size: 'Размер',
    colour: 'Цвет',
    clear: 'Очистить рисунок',
    clearText: 'Очистить',
    addShape: 'Добавить фигуру',
    rectangle: 'Прямоугольник',
    ellipse: 'Круг',
    star: 'Звезда',
    bubble: 'Облачко',
    arrow: 'Стрелка',
    filled: 'С заливкой',
    addText: 'Добавить текст',
    textHint: 'Ваш текст',
    emoji: 'Эмодзи',
    keyboard: 'Клавиатура',
    style: 'Стиль',
    styleFilled: 'С заливкой',
    styleSemi: 'Полупрозрачный',
    styleFramed: 'С обводкой',
    stylePlain: 'Обычный',
    typeface: 'Шрифт',
    typefaces: {
      TypefaceKey('default'): 'Обычный',
      TypefaceKey('italic'): 'Курсив',
      TypefaceKey('serif'): 'С засечками',
      TypefaceKey('condensed'): 'Узкий',
      TypefaceKey('mono'): 'Моноширинный',
      TypefaceKey('hand'): 'Рукописный',
    },
    align: 'Выравнивание',
    alignStart: 'По началу',
    alignCenter: 'По центру',
    alignEnd: 'По концу',
    sticker: 'Стикер',
    photo: 'Фото',
    menu: 'Действия',
    back: 'Назад',
    delete: 'Удалить',
    edit: 'Изменить',
    flip: 'Отразить',
    bringForward: 'На передний план',
    duplicate: 'Дублировать',
  );
}
