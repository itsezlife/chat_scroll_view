// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Chat Scroll View';

  @override
  String get settingsLanguageSection => 'Язык';

  @override
  String settingsLanguage(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'system': 'Как в системе',
      'russian': 'Русский',
      'english': 'English',
      'other': '$language',
    });
    return '$_temp0';
  }

  @override
  String panelTabLabel(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'emoji': 'Эмодзи',
      'stickers': 'Стикеры',
      'gif': 'GIF',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String panelCategoryTitle(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'people': 'Смайлики и люди',
      'nature': 'Животные и природа',
      'food': 'Еда и напитки',
      'travel': 'Путешествия и места',
      'activity': 'Активности',
      'objects': 'Предметы',
      'symbols': 'Символы',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get panelRecentlyUsedTitle => 'Недавние';

  @override
  String get panelFavouriteStickersTitle => 'Избранные';

  @override
  String get panelSearchResultsTitle => 'Результат поиска';

  @override
  String get panelSearchHint => 'Поиск';

  @override
  String get panelSearchEmpty => 'Эмодзи не найдены';

  @override
  String get panelClearRecentsTitle => 'Очистить недавние эмодзи';

  @override
  String get panelClearRecentsMessage =>
      'Вы хотите очистить все недавние эмодзи?';

  @override
  String get panelClearAction => 'Очистить';

  @override
  String get panelCancelAction => 'Отмена';

  @override
  String get panelCopyAction => 'Копировать';

  @override
  String get panelRemoveRecentAction => 'Удалить из недавних';

  @override
  String get panelClearRecentAction => 'Очистить недавние';

  @override
  String get panelColorAllTitle => 'Выберите тон кожи по умолчанию';

  @override
  String get panelGifsEmpty => 'GIF не найдены';

  @override
  String get panelStickersEmpty => 'Стикеров пока нет';

  @override
  String get panelGifsFailed => 'Не удалось загрузить GIF';

  @override
  String get panelRetryAction => 'Повторить';

  @override
  String get panelClearRecentStickersTitle => 'Очистить недавние стикеры';

  @override
  String get panelClearRecentStickersMessage =>
      'Вы хотите очистить все недавние стикеры?';

  @override
  String get panelSendStickerAction => 'Отправить стикер';

  @override
  String get panelSendEmojiAction => 'Отправить эмодзи';

  @override
  String get panelSendGifAction => 'Отправить GIF';

  @override
  String get panelSendWithoutSoundAction => 'Отправить без звука';

  @override
  String get panelAddToFavouritesAction => 'Добавить в избранное';

  @override
  String get panelRemoveFromFavouritesAction => 'Удалить из избранного';

  @override
  String get panelViewPackAction => 'Показать набор';

  @override
  String get panelDeleteFromRecentAction => 'Удалить из недавних';

  @override
  String get panelCopyEmojiAction => 'Копировать эмодзи';

  @override
  String get panelSaveGifAction => 'Сохранить в GIF';

  @override
  String get panelDeleteGifAction => 'Удалить';

  @override
  String get panelRemovePackAction => 'Удалить набор';

  @override
  String panelUnavailableTab(String label) {
    return '$label, недоступно';
  }

  @override
  String get composerMessageHint => 'Сообщение';

  @override
  String get composerSendAction => 'Отправить';

  @override
  String get composerConfirmEditAction => 'Сохранить изменения';

  @override
  String get composerRecordVoiceAction => 'Записать голосовое сообщение';

  @override
  String get composerAttachAction => 'Прикрепить';

  @override
  String get composerShowPanelAction => 'Показать панель эмодзи';

  @override
  String get composerShowKeyboardAction => 'Показать клавиатуру';

  @override
  String get composerDismissHeaderAction => 'Отмена';

  @override
  String get composerPastePlainAction => 'Вставить без форматирования';

  @override
  String composerReplyTo(String name) {
    return 'Ответ для $name';
  }

  @override
  String get composerEditingMessage => 'Редактирование сообщения';

  @override
  String composerUnavailableAction(String label) {
    return '$label, недоступно';
  }

  @override
  String composerSlowModeStarted(String countdown) {
    return 'Медленный режим: отправить снова можно через $countdown';
  }

  @override
  String get composerSlowModeEnded => 'Можно отправить сообщение';

  @override
  String get draftOptionsLinkTitle => 'Предпросмотр ссылки';

  @override
  String get draftOptionsLinkSubtitle => 'Вы можете настроить ссылку';

  @override
  String get draftOptionsMoveUp => 'Переместить вверх';

  @override
  String get draftOptionsMoveDown => 'Переместить вниз';

  @override
  String get draftOptionsEnlargePhoto => 'Увеличить фото';

  @override
  String get draftOptionsShrinkPhoto => 'Уменьшить фото';

  @override
  String get draftOptionsEnlargeVideo => 'Увеличить видео';

  @override
  String get draftOptionsShrinkVideo => 'Уменьшить видео';

  @override
  String get draftOptionsApplyChanges => 'Применить изменения';

  @override
  String get draftOptionsDoNotPreview => 'Не показывать превью';

  @override
  String get draftOptionsRemovePreview => 'Убрать превью';

  @override
  String get draftOptionsChooseLinkHint => 'Нажмите на ссылку, чтобы выбрать';

  @override
  String get draftOptionsSave => 'Сохранить';

  @override
  String get draftOptionsCancel => 'Отмена';

  @override
  String get draftOptionsDismiss => 'Закрыть';

  @override
  String get draftOptionsLoadingPreview => 'Загрузка превью';

  @override
  String get draftOptionsPreviewLoaded => 'Превью загружено';

  @override
  String get formattingQuoteAction => 'Цитата';

  @override
  String get formattingSpoilerAction => 'Спойлер';

  @override
  String get formattingBoldAction => 'Жирный';

  @override
  String get formattingItalicAction => 'Курсив';

  @override
  String get formattingMonoAction => 'Моноширинный';

  @override
  String get formattingStrikethroughAction => 'Зачёркнутый';

  @override
  String get formattingUnderlineAction => 'Подчёркнутый';

  @override
  String get formattingCreateLinkAction => 'Создать ссылку';

  @override
  String get formattingEditLinkAction => 'Изменить ссылку';

  @override
  String get formattingRemoveLinkAction => 'Удалить ссылку';

  @override
  String get formattingCodeBlockAction => 'Блок кода';

  @override
  String formattingHeadingAction(int level) {
    return 'Заголовок $level';
  }

  @override
  String get formattingHorizontalRuleAction => 'Разделитель';

  @override
  String get formattingBulletListAction => 'Маркированный список';

  @override
  String get formattingNumberedListAction => 'Нумерованный список';

  @override
  String get formattingClearFormattingAction => 'Очистить форматирование';

  @override
  String get formattingMoreAction => 'Ещё';

  @override
  String get formattingBackAction => 'Назад';

  @override
  String get formattingBulletListItem => 'Пункт маркированного списка';

  @override
  String formattingNumberedListItem(int number) {
    return 'Пункт нумерованного списка $number';
  }

  @override
  String get editMenuUndoAction => 'Отменить';

  @override
  String get editMenuRedoAction => 'Повторить';

  @override
  String get editMenuCutAction => 'Вырезать';

  @override
  String get editMenuCopyAction => 'Копировать';

  @override
  String get editMenuPasteAction => 'Вставить';

  @override
  String get editMenuDeleteAction => 'Удалить';

  @override
  String get editMenuSelectAllAction => 'Выделить всё';

  @override
  String get editMenuFormattingMenu => 'Форматирование';

  @override
  String get editMenuBoldAction => 'Жирный';

  @override
  String get editMenuItalicAction => 'Курсив';

  @override
  String get editMenuUnderlineAction => 'Подчёркнутый';

  @override
  String get editMenuStrikethroughAction => 'Зачёркнутый';

  @override
  String get editMenuQuoteAction => 'Цитата';

  @override
  String get editMenuMonospaceAction => 'Моноширинный';

  @override
  String get editMenuSpoilerAction => 'Спойлер';

  @override
  String get editMenuCreateLinkAction => 'Создать ссылку';

  @override
  String get editMenuEditLinkAction => 'Изменить ссылку';

  @override
  String get editMenuClearFormattingAction => 'Очистить форматирование';

  @override
  String get editMenuPastePlainAction => 'Вставить без форматирования';

  @override
  String get editMenuCodeBlockAction => 'Блок кода';

  @override
  String get editMenuRemoveLinkAction => 'Удалить ссылку';

  @override
  String get editMenuBulletListAction => 'Маркированный список';

  @override
  String get editMenuNumberedListAction => 'Нумерованный список';

  @override
  String get editMenuSpellingMenu => 'Проверка орфографии';

  @override
  String get editMenuAddToDictionaryAction => 'Добавить в словарь';

  @override
  String get editMenuIgnoreWordAction => 'Пропустить слово';

  @override
  String get editMenuRemoveFromDictionaryAction => 'Удалить из словаря';

  @override
  String packSheetAddStickers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Добавить $count стикеров',
      many: 'Добавить $count стикеров',
      few: 'Добавить $count стикера',
      one: 'Добавить $count стикер',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveStickers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить $count стикеров',
      many: 'Удалить $count стикеров',
      few: 'Удалить $count стикера',
      one: 'Удалить $count стикер',
    );
    return '$_temp0';
  }

  @override
  String packSheetAddMasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Добавить $count масок',
      many: 'Добавить $count масок',
      few: 'Добавить $count маски',
      one: 'Добавить $count маску',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveMasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить $count масок',
      many: 'Удалить $count масок',
      few: 'Удалить $count маски',
      one: 'Удалить $count маску',
    );
    return '$_temp0';
  }

  @override
  String packSheetAddEmoji(int count) {
    return 'Добавить $count эмодзи';
  }

  @override
  String packSheetRemoveEmoji(int count) {
    return 'Удалить $count эмодзи';
  }

  @override
  String packSheetAddEmojiPacks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Добавить $count наборов эмодзи',
      many: 'Добавить $count наборов эмодзи',
      few: 'Добавить $count набора эмодзи',
      one: 'Добавить $count набор эмодзи',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveEmojiPacks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить $count наборов эмодзи',
      many: 'Удалить $count наборов эмодзи',
      few: 'Удалить $count набора эмодзи',
      one: 'Удалить $count набор эмодзи',
    );
    return '$_temp0';
  }

  @override
  String packSheetEmojiCount(int count) {
    return '$count эмодзи';
  }

  @override
  String get packSheetAddPackAction => 'Добавить';

  @override
  String get packSheetRemovePackAction => 'Удалить';

  @override
  String get packSheetAddStickersLabel => 'Добавить стикеры';

  @override
  String get packSheetAddEmojiLabel => 'Добавить эмодзи';

  @override
  String get packSheetRemoveStickersLabel => 'Удалить стикеры';

  @override
  String get packSheetRemoveEmojiLabel => 'Удалить эмодзи';

  @override
  String get packSheetCloseAction => 'Закрыть';

  @override
  String get packSheetShareAction => 'Поделиться';

  @override
  String get packSheetCopyLinkAction => 'Копировать ссылку';

  @override
  String get packSheetMoreOptionsLabel => 'Другие действия';

  @override
  String get packSheetLinkCopied => 'Ссылка скопирована в буфер обмена';

  @override
  String get packSheetStickersNotFound => 'Стикеры не найдены';

  @override
  String get packSheetEmojiNotFound => 'Набор эмодзи не найден.';

  @override
  String get packSheetStickersAdded => 'Стикеры добавлены.';

  @override
  String packSheetStickersAddedInfo(String title) {
    return 'Набор «$title» добавлен в ваши стикеры.';
  }

  @override
  String get packSheetMasksAdded => 'Маски добавлены.';

  @override
  String packSheetMasksAddedInfo(String title) {
    return 'Набор «$title» добавлен в ваши маски.';
  }

  @override
  String get packSheetEmojiAdded => 'Эмодзи добавлены.';

  @override
  String packSheetEmojiAddedInfo(String title) {
    return 'Набор «$title» добавлен в ваши эмодзи.';
  }

  @override
  String packSheetEmojiPacksAddedInfo(int count) {
    return 'Добавлено наборов эмодзи: $count.';
  }

  @override
  String get packSheetStickersRemoved => 'Стикеры удалены.';

  @override
  String packSheetStickersRemovedInfo(String title) {
    return 'Набора «$title» больше нет в ваших стикерах.';
  }

  @override
  String get packSheetMasksRemoved => 'Маски удалены.';

  @override
  String packSheetMasksRemovedInfo(String title) {
    return 'Набора «$title» больше нет в ваших масках.';
  }

  @override
  String get packSheetEmojiRemoved => 'Эмодзи удалены.';

  @override
  String packSheetEmojiRemovedInfo(String title) {
    return 'Набора «$title» больше нет в ваших эмодзи.';
  }

  @override
  String packSheetEmojiPacksRemovedInfo(int count) {
    return 'Удалено наборов эмодзи: $count.';
  }

  @override
  String get packSheetStickersArchived => 'Стикеры в архиве.';

  @override
  String packSheetStickersArchivedInfo(String title) {
    return 'Набор «$title» перемещён в архив.';
  }

  @override
  String get packSheetMasksArchived => 'Маски в архиве.';

  @override
  String packSheetMasksArchivedInfo(String title) {
    return 'Набор «$title» перемещён в архив.';
  }

  @override
  String get packSheetEmojiArchived => 'Эмодзи в архиве.';

  @override
  String packSheetEmojiArchivedInfo(String title) {
    return 'Набор «$title» перемещён в архив.';
  }

  @override
  String get packSheetUndoAction => 'Отменить';

  @override
  String get bulletinUndoAction => 'Отменить';

  @override
  String get bulletinDismissAction => 'Закрыть';

  @override
  String get attachDiscardSelectionTitle => 'Отменить выбор?';

  @override
  String get attachLibraryHighQuality => 'HD';

  @override
  String get attachDiscardSelectionMessage => 'Закрыть меню вложений?';

  @override
  String get attachDiscardSelectionConfirm => 'Отменить';

  @override
  String get attachDiscardSelectionKeep => 'Назад';

  @override
  String get attachCancelSelectionTitle => 'Отменить выбор?';

  @override
  String get attachCancelSelectionConfirm => 'Да';

  @override
  String get attachCancelSelectionKeep => 'Нет';

  @override
  String get attachGalleryTab => 'Галерея';

  @override
  String get attachFilesTab => 'Файл';

  @override
  String get attachPermissionNeeded => 'Нужен доступ';

  @override
  String get attachCaptionPlaceholder => 'Добавить подпись…';

  @override
  String get attachSendAction => 'Отправить';

  @override
  String get attachMoreOptions => 'Ещё';

  @override
  String get attachSendSilently => 'Отправить без звука';

  @override
  String get attachSchedule => 'Отложить';

  @override
  String get attachSendWhenOnline => 'Отправить, когда будет в сети';

  @override
  String get attachCaptionAbove => 'Подпись сверху';

  @override
  String get attachCaptionBelow => 'Подпись снизу';

  @override
  String get attachOpenExternal => 'Открыть во внешнем приложении';

  @override
  String get attachSendAsFile => 'Отправить как файл';

  @override
  String get attachSendAsFiles => 'Отправить как файлы';

  @override
  String get attachSendWithoutGrouping => 'Отправить без группировки';

  @override
  String get attachEnableSpoiler => 'Скрыть под спойлер';

  @override
  String get attachDisableSpoiler => 'Убрать спойлер';

  @override
  String get attachHighQuality => 'Отправить в высоком качестве';

  @override
  String get attachStandardQuality => 'Отправить в стандартном качестве';

  @override
  String get attachSendInHd => 'Отправить в HD';

  @override
  String get attachLibraryPhoto => 'Фото';

  @override
  String get attachLibraryVideo => 'Видео';

  @override
  String get attachLibraryOpen => 'Открыть';

  @override
  String get attachLibrarySelect => 'Выбрать';

  @override
  String get attachLibraryGif => 'GIF';

  @override
  String get attachLibraryNoAccess => 'Разрешите доступ к фото и видео';

  @override
  String get attachLibraryAllowAccess => 'Разрешить';

  @override
  String get attachLibraryEmpty => 'Нет фото и видео';

  @override
  String get attachChooseFromGallery => 'Выбрать из галереи';

  @override
  String get attachChooseFromFiles => 'Выбрать из файлов';

  @override
  String get attachRecentFiles => 'Недавние файлы';

  @override
  String get attachSendPhoto => 'Отправить фото';

  @override
  String get attachSendVideo => 'Отправить видео';

  @override
  String get attachSendFile => 'Отправить файл';

  @override
  String get attachSendGif => 'Отправить GIF';

  @override
  String get attachGroupItems => 'Группировать';

  @override
  String get attachSendAsDocuments => 'Отправить как документы';

  @override
  String get attachRemember => 'Запомнить';

  @override
  String get attachAddItems => 'Добавить';

  @override
  String get attachCancelAction => 'Отмена';

  @override
  String get attachDeleteItem => 'Удалить';

  @override
  String get attachReplaceItem => 'Заменить';

  @override
  String get attachEditItem => 'Изменить';

  @override
  String get attachSetTimer => 'Таймер удаления';

  @override
  String get attachSendAsMedia => 'Отправить как медиа';

  @override
  String get attachGroupAll => 'Группировать все';

  @override
  String get attachUngroupAll => 'Разгруппировать все';

  @override
  String attachPhotosSelected(int count) {
    return 'Выбрано фото: $count';
  }

  @override
  String attachFilesSelected(int count) {
    return 'Выбрано файлов: $count';
  }

  @override
  String attachSendPhotos(int count) {
    return 'Отправить $count фото';
  }

  @override
  String attachSendVideos(int count) {
    return 'Отправить $count видео';
  }

  @override
  String attachSendFiles(int count) {
    return 'Отправить $count файлов';
  }

  @override
  String get attachAlbumAllMedia => 'Галерея';

  @override
  String get attachAlbumAllPhotos => 'Все фото';

  @override
  String get attachAlbumAllVideos => 'Все видео';

  @override
  String get attachAlbumCamera => 'Камера';

  @override
  String get attachAlbumFavourites => 'Избранное';

  @override
  String get attachLibraryDeniedTitle => 'Доступ к медиа';

  @override
  String get attachLibraryOpenSettings => 'Открыть настройки';

  @override
  String get attachLibraryCamera => 'Камера';

  @override
  String get attachLibraryRestricted => 'Доступ к медиатеке ограничен';

  @override
  String get attachLibraryLimited =>
      'Вы открыли доступ только к части фото и видео';

  @override
  String get attachLibraryManage => 'Управлять';

  @override
  String get attachLibrarySelectMore => 'Выбрать ещё фото';

  @override
  String get attachLibraryChangeSettings => 'Изменить настройки';

  @override
  String get attachLibraryPartial => 'Доступны только выбранные фото и видео';

  @override
  String get attachLibraryCameraDenied => 'Разрешите доступ к камере';

  @override
  String monthName(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      'january': 'Январь',
      'february': 'Февраль',
      'march': 'Март',
      'april': 'Апрель',
      'may': 'Май',
      'june': 'Июнь',
      'july': 'Июль',
      'august': 'Август',
      'september': 'Сентябрь',
      'october': 'Октябрь',
      'november': 'Ноябрь',
      'december': 'Декабрь',
      'other': '$month',
    });
    return '$_temp0';
  }

  @override
  String attachLibraryMonth(String month, String year) {
    return '$month $year';
  }

  @override
  String get attachMediaNotAllowed => 'Отправка медиа здесь запрещена';

  @override
  String get attachCaptureClose => 'Закрыть';

  @override
  String get attachCaptureShutter => 'Снять';

  @override
  String get attachCaptureSwitchCamera => 'Сменить камеру';

  @override
  String get attachCaptureFlash => 'Вспышка';

  @override
  String get attachCaptureVideoNotAllowed => 'Здесь нельзя отправлять видео';

  @override
  String get attachCaptureVideoMode => 'Видео';

  @override
  String get attachCapturePhotoMode => 'Фото';

  @override
  String get attachCaptureMicrophoneDenied =>
      'Чтобы снимать видео, разрешите доступ к микрофону в настройках';

  @override
  String attachCapturedPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count фотографий',
      many: '$count фотографий',
      few: '$count фотографии',
      one: '$count фотография',
    );
    return '$_temp0';
  }

  @override
  String attachCapturedVideos(int count) {
    return '$count видео';
  }

  @override
  String attachCapturedMedia(int count) {
    return '$count медиа';
  }

  @override
  String get attachCaptionAddPhoto => 'Добавить фото';

  @override
  String attachSelectedPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Выбрано $count фотографий',
      many: 'Выбрано $count фотографий',
      few: 'Выбрано $count фотографии',
      one: 'Выбрана $count фотография',
    );
    return '$_temp0';
  }

  @override
  String attachSelectedVideos(int count) {
    return 'Выбрано $count видео';
  }

  @override
  String attachSelectedMedia(int count) {
    return 'Выбрано $count медиа';
  }

  @override
  String get attachSelectionPreviewTitle => 'Предпросмотр сообщения';

  @override
  String get attachCloseSheet => 'Закрыть';

  @override
  String get mediaPhotoKind => 'Фото';

  @override
  String get mediaVideoKind => 'Видео';

  @override
  String get mediaAnimationKind => 'GIF';

  @override
  String get mediaFileKind => 'Файл';

  @override
  String byteSize(String unit, String value) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'b': '$value Б',
      'kb': '$value КБ',
      'mb': '$value МБ',
      'gb': '$value ГБ',
      'other': '$value',
    });
    return '$_temp0';
  }

  @override
  String get mediaDownloading => 'Загрузка';

  @override
  String mediaDownloadingPercent(int percent) {
    return 'Загрузка, $percent%';
  }

  @override
  String get mediaDownloadAction => 'Скачать';

  @override
  String get mediaCancelDownloadAction => 'Отменить загрузку';

  @override
  String get mediaOptionsAction => 'Другие действия';

  @override
  String get mediaPagePreview => 'Предпросмотр страницы';

  @override
  String get mediaFileDownload => 'СКАЧАТЬ';

  @override
  String get mediaFileOpenWith => 'ОТКРЫТЬ В';

  @override
  String get mediaFileCancel => 'ОТМЕНА';

  @override
  String get connectionWaitingForNetwork => 'Ожидание сети…';

  @override
  String get connectionConnecting => 'Соединение…';

  @override
  String get connectionUpdating => 'Обновление…';

  @override
  String get chatListDraft => 'Черновик';

  @override
  String get chatListYou => 'Вы';

  @override
  String get chatListArchivedChats => 'Архив';

  @override
  String get chatListLoadMoreFailed => 'Не удалось загрузить чаты';

  @override
  String get chatListRetry => 'Повторить';

  @override
  String weekdayShort(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      'monday': 'пн',
      'tuesday': 'вт',
      'wednesday': 'ср',
      'thursday': 'чт',
      'friday': 'пт',
      'saturday': 'сб',
      'sunday': 'вс',
      'other': '$weekday',
    });
    return '$_temp0';
  }

  @override
  String monthShort(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      'january': 'янв.',
      'february': 'февр.',
      'march': 'мар.',
      'april': 'апр.',
      'may': 'мая',
      'june': 'июн.',
      'july': 'июл.',
      'august': 'авг.',
      'september': 'сент.',
      'october': 'окт.',
      'november': 'нояб.',
      'december': 'дек.',
      'other': '$month',
    });
    return '$_temp0';
  }

  @override
  String chatListDayMonth(String day, String month) {
    return '$day $month';
  }

  @override
  String numericDate(String day, String month, String year) {
    return '$day.$month.$year';
  }

  @override
  String chatListUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count непрочитанных сообщений',
      many: '$count непрочитанных сообщений',
      few: '$count непрочитанных сообщения',
      one: '$count непрочитанное сообщение',
    );
    return '$_temp0';
  }

  @override
  String get chatListMentioned => 'Упоминание';

  @override
  String get chatListReacted => 'Непрочитанные реакции';

  @override
  String get chatListMarkedUnread => 'Отмечен непрочитанным';

  @override
  String get chatListPinned => 'Закреплён';

  @override
  String get chatListMuted => 'Без звука';

  @override
  String get chatListSending => 'Отправляется';

  @override
  String get chatListSent => 'Отправлено';

  @override
  String get chatListRead => 'Прочитано';

  @override
  String get chatListFailed => 'Не отправлено';

  @override
  String get chatListPhoto => 'Фотография';

  @override
  String get chatListVideo => 'Видео';

  @override
  String get chatListGif => 'GIF';

  @override
  String get chatListSticker => 'Стикер';

  @override
  String get chatListFile => 'Файл';

  @override
  String get chatListVoice => 'Голосовое сообщение';

  @override
  String get chatListRoundVideo => 'Видеосообщение';

  @override
  String get chatListLocation => 'Геопозиция';

  @override
  String get chatListContact => 'Контакт';

  @override
  String get chatListAlbum => 'Альбом';

  @override
  String chatListPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count фотографий',
      many: '$count фотографий',
      few: '$count фотографии',
      one: '$count фотография',
    );
    return '$_temp0';
  }

  @override
  String chatListMedia(int count) {
    return '$count медиа';
  }

  @override
  String get chatListHeaderTitle => 'Чаты';

  @override
  String get chatListHeaderSearch => 'Поиск';

  @override
  String get chatListHeaderMoreOptions => 'Ещё';

  @override
  String get chatListHeaderSettings => 'Настройки';

  @override
  String get chatListFolderAllChats => 'Все чаты';

  @override
  String get chatListFolderAll => 'Все';

  @override
  String get chatListFolderReorder => 'Изменить порядок';

  @override
  String get chatListFolderEditFolder => 'Изменить папку';

  @override
  String get chatListFolderEditFolders => 'Настроить папки';

  @override
  String get chatListFolderMuteAll => 'Выключить уведомления';

  @override
  String get chatListFolderUnmuteAll => 'Включить уведомления';

  @override
  String get chatListFolderMarkAllAsRead => 'Прочитать все';

  @override
  String get chatListFolderDelete => 'Удалить';

  @override
  String get chatListFolderDeleteTitle => 'Удалить папку';

  @override
  String get chatListFolderDeleteQuestion =>
      'Вы точно хотите удалить эту папку?';

  @override
  String get chatListFolderDone => 'Готово';

  @override
  String get chatListFolderRemove => 'Удалить папку';

  @override
  String get chatListFolderEmptyTitle => 'Чатов не найдено';

  @override
  String get chatListFolderEmptyMessage => 'В этой папке пока нет чатов.';

  @override
  String get chatListFolderAddToFolder => 'Добавить в папку';

  @override
  String chatListFolderAddedChat(String folder) {
    return 'Чат добавлен в «$folder»';
  }

  @override
  String chatListFolderAddedChats(int count, String folder) {
    return 'Чатов добавлено в «$folder»: $count';
  }

  @override
  String get chatListFolderFolderLimit => 'Достигнут лимит папок.';

  @override
  String get chatListFolderChatLimit =>
      'В эту папку нельзя добавить больше чатов.';

  @override
  String get chatListSwipeArchive => 'В архив';

  @override
  String get chatListSwipeUnarchive => 'Из архива';

  @override
  String get chatListSwipePin => 'Закрепить';

  @override
  String get chatListSwipeUnpin => 'Открепить';

  @override
  String get chatListSwipeRead => 'Прочитано';

  @override
  String get chatListSwipeUnread => 'Не прочитано';

  @override
  String get chatListSwipeMute => 'Без звука';

  @override
  String get chatListSwipeUnmute => 'Со звуком';

  @override
  String get chatListSwipeDelete => 'Удалить';

  @override
  String get chatListSwipeHideArchive => 'Скрыть';

  @override
  String get chatListSwipePinArchive => 'Закрепить';

  @override
  String get chatListActionMarkAsRead => 'Пометить как прочитанное';

  @override
  String get chatListActionMarkAsUnread => 'Пометить как непрочитанное';

  @override
  String get chatListActionPin => 'Закрепить';

  @override
  String get chatListActionUnpin => 'Открепить';

  @override
  String get chatListActionMute => 'Выключить уведомления';

  @override
  String get chatListActionUnmute => 'Включить уведомления';

  @override
  String get chatListActionArchive => 'Архивировать';

  @override
  String get chatListActionUnarchive => 'Вернуть из архива';

  @override
  String get chatListActionDelete => 'Удалить';

  @override
  String get chatListActionCancel => 'Отмена';

  @override
  String get chatListActionClearSelection => 'Снять выделение';

  @override
  String get chatListActionDeleteChatTitle => 'Удалить чат';

  @override
  String chatListActionDeleteChatQuestion(String name) {
    return 'Вы точно хотите удалить чат с **$name**?';
  }

  @override
  String get chatListActionDeleteSavedQuestion =>
      'Вы точно хотите удалить **Избранное**?';

  @override
  String chatListActionAlsoDeleteFor(String name) {
    return 'Также удалить для $name';
  }

  @override
  String get chatListActionDeleteChatButton => 'Удалить чат';

  @override
  String get chatListActionLeaveGroupTitle => 'Покинуть группу';

  @override
  String chatListActionDeleteAndLeaveGroupQuestion(String title) {
    return 'Вы точно хотите удалить группу **$title** и покинуть её?';
  }

  @override
  String get chatListActionLeaveChannelTitle => 'Покинуть канал';

  @override
  String chatListActionLeaveChannelQuestion(String title) {
    return 'Вы точно хотите покинуть **$title**?';
  }

  @override
  String get chatListActionLeaveChannelButton => 'Покинуть канал';

  @override
  String chatListActionDeleteChatsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить $count чатов',
      many: 'Удалить $count чатов',
      few: 'Удалить $count чата',
      one: 'Удалить $count чат',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionDeleteChatsQuestion =>
      'Вы точно хотите удалить выбранные чаты?';

  @override
  String get chatListActionDeleteForBothSides => 'Удалить у всех, где возможно';

  @override
  String get chatListActionChatDeleted => 'Чат удалён';

  @override
  String get chatListActionChatsDeleted => 'Чаты удалены.';

  @override
  String get chatListActionLeftGroup => 'Вы покинули группу.';

  @override
  String get chatListActionLeftChannel => 'Вы покинули канал.';

  @override
  String get chatListActionUndo => 'Отменить';

  @override
  String get chatListActionNotificationsMuted => 'Уведомления выключены';

  @override
  String chatListActionNotificationsMutedFor(String duration) {
    return 'Уведомления выключены на $duration';
  }

  @override
  String get chatListActionNotificationsUnmuted => 'Уведомления включены';

  @override
  String get chatListActionChatArchived => 'Чат перенесён в архив.';

  @override
  String chatListActionChatsArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чатов в архиве.',
      many: '$count чатов в архиве.',
      few: '$count чата в архиве.',
      one: '$count чат в архиве.',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionChatUnarchived => 'Чат возвращён из архива.';

  @override
  String chatListActionChatsUnarchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чатов возвращено из архива.',
      many: '$count чатов возвращено из архива.',
      few: '$count чата возвращено из архива.',
      one: '$count чат возвращено из архива.',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionPinLimitReached =>
      'Больше нельзя закрепить чаты наверху списка.';

  @override
  String get chatListActionChatPinned => 'Чат закреплён';

  @override
  String chatListActionChatsPinned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чатов закреплено',
      many: '$count чатов закреплено',
      few: '$count чата закреплено',
      one: '$count чат закреплено',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionChatUnpinned => 'Чат откреплён';

  @override
  String chatListActionChatsUnpinned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чатов откреплено',
      many: '$count чатов откреплено',
      few: '$count чата откреплено',
      one: '$count чат откреплено',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionNotifications => 'Уведомления';

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count часов',
      many: '$count часов',
      few: '$count часа',
      one: '$count час',
    );
    return '$_temp0';
  }

  @override
  String chatListActionMuteFor(String duration) {
    return 'Выключить на $duration';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дней',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionMuteForever => 'Выключить';

  @override
  String get chatListArchiveMarkAllAsRead => 'Прочитать все';

  @override
  String get chatListArchiveHide => 'Скрыть над списком';

  @override
  String get chatListArchivePin => 'Закрепить в списке';

  @override
  String get chatListArchiveHidden => 'Архив скрыт';

  @override
  String get chatListArchiveHiddenHint => 'Потяните вниз, чтобы увидеть архив.';

  @override
  String get chatListArchiveHiddenInMenu => 'Архив можно открыть из меню.';

  @override
  String get chatListArchivePinned => 'Архив закреплен';

  @override
  String get chatListArchivePullDown => 'Тяните для вывода архива';

  @override
  String get chatListArchiveRelease => 'Отпустите для вывода архива';

  @override
  String get chatListArchiveSwipeToHide =>
      'Смахните архив влево, чтобы скрыть его.';

  @override
  String get chatListArchiveHelpTitle => 'Это Ваш архив';

  @override
  String get chatListArchiveHelpSubtitle =>
      'Архивированные чаты остаются в архиве, когда приходят новые сообщения.';

  @override
  String get chatListArchiveHelpArchivedTitle => 'Архив чатов';

  @override
  String get chatListArchiveHelpArchivedText =>
      'Чат можно перенести в архив и обратно, проведя по нему влево.';

  @override
  String get chatListArchiveHelpHidingTitle => 'Скрытие архива';

  @override
  String get chatListArchiveHelpHidingText =>
      'Архив можно скрыть с главного экрана, проведя по нему влево.';

  @override
  String get chatListArchiveHelpDone => 'Понятно';

  @override
  String presenceAction(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'typing': 'печатает',
      'recordingVoice': 'записывает голосовое сообщение',
      'recordingRound': 'записывает видеосообщение',
      'uploadingPhoto': 'отправляет фото',
      'uploadingVideo': 'отправляет видео',
      'uploadingFile': 'отправляет файл',
      'uploadingAudio': 'отправляет аудио',
      'uploadingRound': 'отправляет видеосообщение',
      'choosingSticker': 'выбирает стикер',
      'choosingLocation': 'выбирает место',
      'choosingContact': 'выбирает контакт',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String presenceActionOf(String action, String name) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'typing': '$name печатает',
      'recordingVoice': '$name записывает голосовое сообщение',
      'recordingRound': '$name записывает видеосообщение',
      'uploadingPhoto': '$name отправляет фото',
      'uploadingVideo': '$name отправляет видео',
      'uploadingFile': '$name отправляет файл',
      'uploadingAudio': '$name отправляет аудио',
      'uploadingRound': '$name отправляет видеосообщение',
      'choosingSticker': '$name выбирает стикер',
      'choosingLocation': '$name выбирает место',
      'choosingContact': '$name выбирает контакт',
      'other': '$name',
    });
    return '$_temp0';
  }

  @override
  String presenceTwoTyping(String first, String second) {
    return '$first, $second печатают';
  }

  @override
  String presenceManyTyping(String first, String second, int more) {
    return '$first, $second и ещё $more печатают';
  }

  @override
  String get presenceOnline => 'в сети';

  @override
  String presenceLastSeenAt(String time) {
    return 'был(а) в $time';
  }

  @override
  String presenceLastSeenYesterdayAt(String time) {
    return 'был(а) вчера в $time';
  }

  @override
  String presenceLastSeenDateAt(String date, String time) {
    return 'был(а) $date в $time';
  }

  @override
  String get presenceLastSeenRecently => 'был(а) недавно';

  @override
  String get presenceLastSeenWithinWeek => 'был(а) на этой неделе';

  @override
  String get presenceLastSeenWithinMonth => 'был(а) в этом месяце';

  @override
  String get presenceLastSeenLongAgo => 'был(а) давно';

  @override
  String presenceMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count участников',
      many: '$count участников',
      few: '$count участника',
      one: '$count участник',
    );
    return '$_temp0';
  }

  @override
  String presenceMembersOnline(String members, int online) {
    return '$members, $online в сети';
  }

  @override
  String get presenceOnlineLabel => 'В сети';

  @override
  String get presenceLastSeenPrivacyTitle => 'Последняя активность';

  @override
  String get presenceLastSeenPrivacyQuestion =>
      'Кто видит время моего последнего входа?';

  @override
  String presenceLastSeenAudience(String who) {
    String _temp0 = intl.Intl.selectLogic(who, {
      'nobody': 'Никто',
      'other': 'Все',
    });
    return '$_temp0';
  }

  @override
  String get presenceLastSeenMyContacts => 'Мои контакты';

  @override
  String get presenceLastSeenPrivacyInfo =>
      'Вы не будете видеть время последнего входа и статус «в сети» тех, с кем не делитесь своим. Вместо этого будет показано примерное время (недавно, на этой неделе, в этом месяце).';

  @override
  String get notificationNewMessage => 'Новое сообщение';

  @override
  String get notificationReply => 'Ответить';

  @override
  String notificationSummary(String messages, String chats) {
    return '$messages из $chats';
  }

  @override
  String notificationNewMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых сообщений',
      many: '$count новых сообщений',
      few: '$count новых сообщения',
      one: '$count новое сообщение',
    );
    return '$_temp0';
  }

  @override
  String notificationFromChats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count чатов',
      many: '$count чатов',
      few: '$count чатов',
      one: '$count чата',
    );
    return '$_temp0';
  }

  @override
  String notificationSenderInChat(String sender, String chat) {
    return '$sender @ $chat';
  }

  @override
  String notificationSenderLine(String sender, String text) {
    return '$sender: $text';
  }

  @override
  String get notificationPrivateChats => 'Личные чаты';

  @override
  String get notificationGroups => 'Группы';

  @override
  String get notificationChannels => 'Каналы';

  @override
  String get notificationInApp => 'Уведомления в приложении';

  @override
  String get notificationOther => 'Другое';

  @override
  String get notificationBannerHint => 'Открывает чат';

  @override
  String get reactionPicker => 'Реакции';

  @override
  String get reactionExpand => 'Больше реакций';

  @override
  String get reactionRecentlyUsed => 'Недавние';

  @override
  String get reactionPopular => 'Популярные';

  @override
  String get reactionNothingFound => 'Реакции не найдены';

  @override
  String reactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count реакций',
      many: '$count реакций',
      few: '$count реакции',
      one: '$count реакция',
    );
    return '$_temp0';
  }

  @override
  String get reactionEveryone => 'Все';

  @override
  String get reactionBack => 'Назад';

  @override
  String get suggestionsSlow => 'Ищем…';

  @override
  String get suggestionsFailed => 'Не загрузилось. Нажмите, чтобы повторить';

  @override
  String get reactionLoadFailed => 'Не загрузилось. Нажмите, чтобы повторить';

  @override
  String reactionTodayAt(String time) {
    return 'сегодня в $time';
  }

  @override
  String reactionYesterdayAt(String time) {
    return 'вчера в $time';
  }

  @override
  String reactionDateAt(String date, String time) {
    return '$date в $time';
  }

  @override
  String reactionUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count непрочитанных реакций',
      many: '$count непрочитанных реакций',
      few: '$count непрочитанные реакции',
      one: '$count непрочитанная реакция',
    );
    return '$_temp0';
  }

  @override
  String get reactionReadAll => 'Прочитать все реакции';

  @override
  String reactorMember(int id) {
    return 'Участник $id';
  }

  @override
  String reactorProfile(String name) {
    return 'Профиль: $name';
  }

  @override
  String get reactorOwnName => 'Я';

  @override
  String get reactorPeerName => 'Собеседник';

  @override
  String get semanticsPanelOpened => 'Панель открыта';

  @override
  String get semanticsPanelClosed => 'Панель закрыта';

  @override
  String semanticsPageSelected(String label) {
    return 'Выбрано: $label';
  }

  @override
  String get semanticsSearchFieldLabel => 'Поиск';

  @override
  String semanticsSearchResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count результатов',
      many: '$count результатов',
      few: '$count результата',
      one: '$count результат',
    );
    return '$_temp0';
  }

  @override
  String get semanticsBackspaceAction => 'Удалить';

  @override
  String get semanticsVariantsAction => 'Показать варианты';

  @override
  String get semanticsCategoryStripLabel => 'Категории';

  @override
  String get semanticsStickerPackStripLabel => 'Наборы стикеров';

  @override
  String semanticsReactionChip(String reaction, int count, String mine) {
    String _temp0 = intl.Intl.selectLogic(mine, {
      'true': 'реакция $reaction, $count, выбрана вами',
      'other': 'реакция $reaction, $count',
    });
    return '$_temp0';
  }

  @override
  String semanticsReactionChipCustom(int count, String mine) {
    String _temp0 = intl.Intl.selectLogic(mine, {
      'true': 'реакция своим эмодзи, $count, выбрана вами',
      'other': 'реакция своим эмодзи, $count',
    });
    return '$_temp0';
  }

  @override
  String get bulletinFavouriteAdded => 'Стикер добавлен в Избранное';

  @override
  String get bulletinFavouriteRemoved => 'Стикер удалён из Избранного';

  @override
  String get bulletinRecentRemoved => 'Стикер удалён из Недавних';

  @override
  String bulletinFavouritesLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count стикеров',
      many: '$count стикеров',
      few: '$count стикера',
      one: '$count стикер',
    );
    return 'Достигнут лимит в $_temp0';
  }

  @override
  String get bulletinFavouriteReplaced => 'Более старый стикер заменён этим.';

  @override
  String bulletinGifsLimit(int count) {
    return 'Достигнут лимит в $count GIF';
  }

  @override
  String get bulletinGifReplaced => 'Более старый GIF заменён этим.';

  @override
  String get bulletinGifSaved => 'GIF добавлен в сохранённые';

  @override
  String bulletinCopied(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'messages': 'Сообщение скопировано в буфер обмена.',
      'code': 'Код скопирован в буфер обмена',
      'link': 'Ссылка скопирована в буфер обмена',
      'other': 'Текст скопирован в буфер обмена',
    });
    return '$_temp0';
  }

  @override
  String get bulletinFormatOffer => 'Применить форматирование';

  @override
  String bulletinNotSent(String reason) {
    String _temp0 = intl.Intl.selectLogic(reason, {
      'empty': 'Не отправлено: нечего отправлять',
      'captionTooLong': 'Не отправлено: подпись слишком длинная',
      'timerWithSchedule':
          'Не отправлено: медиа с таймером нельзя запланировать',
      'scheduleNotAllowed':
          'Не отправлено: отложенная отправка здесь недоступна',
      'other': 'Не отправлено',
    });
    return '$_temp0';
  }

  @override
  String get bulletinEditFailed =>
      'К сожалению, это сообщение нельзя изменить.';

  @override
  String denialSubject(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'sendText': 'отправку сообщений',
      'sendPhoto': 'отправку фото',
      'sendVideo': 'отправку видео',
      'sendAnimation': 'отправку GIF',
      'sendFile': 'отправку файлов',
      'sendAudio': 'отправку музыки',
      'sendVoice': 'отправку голосовых сообщений',
      'sendRoundVideo': 'отправку видеосообщений',
      'sendSticker': 'отправку стикеров',
      'sendLinkPreview': 'отправку превью ссылок',
      'sendPoll': 'отправку опросов',
      'sendInline': 'отправку инлайн-результатов',
      'sendNow': 'отправку сейчас',
      'copy': 'копирование',
      'forward': 'пересылку',
      'save': 'сохранение',
      'editText': 'изменение сообщений',
      'editMedia': 'замену медиа в сообщениях',
      'react': 'реакции',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String denialEveryone(String subject) {
    return 'Администраторы запретили $subject в этом чате.';
  }

  @override
  String denialRestricted(String subject) {
    return 'Администраторы ограничили вам $subject.';
  }

  @override
  String denialRestrictedUntil(String subject, String until) {
    return 'Администраторы ограничили вам $subject до $until.';
  }

  @override
  String denialUnlockable(String kind, String subject) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'boost': 'Бустните чат, чтобы снять запрет на $subject.',
      'other': 'Снимите ограничение на $subject.',
    });
    return '$_temp0';
  }

  @override
  String denialUnavailable(String subject) {
    return 'В этом чате не разрешили $subject.';
  }

  @override
  String denialReaction(String denial) {
    String _temp0 = intl.Intl.selectLogic(denial, {
      'off': 'Реакции в этом чате отключены.',
      'notInChatList': 'В этом чате нельзя поставить эту реакцию.',
      'customUnavailable': 'Реакции из наборов эмодзи вам недоступны.',
      'distinctLimit': 'На сообщении уже максимум разных реакций.',
      'other': 'Вы не можете ставить реакции в этом чате.',
    });
    return '$_temp0';
  }

  @override
  String get denialReadOnly =>
      'Писать в этом канале могут только администраторы.';

  @override
  String get denialJoin => 'Вступите в чат, чтобы писать.';

  @override
  String get denialRequestToJoin =>
      'Подайте заявку на вступление, чтобы писать.';

  @override
  String get denialRemoved => 'Вы больше не состоите в этом чате.';

  @override
  String denialSlowModeWait(String countdown) {
    return 'Включён медленный режим. Отправить снова можно через $countdown.';
  }

  @override
  String get denialSlowModePending =>
      'Медленный режим: дождитесь отправки предыдущего сообщения.';

  @override
  String denialUnlockAction(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'boost': 'Бустнуть, чтобы снять',
      'other': 'Снять ограничение',
    });
    return '$_temp0';
  }

  @override
  String saveLabel(String label) {
    String _temp0 = intl.Intl.selectLogic(label, {
      'saveToGallery': 'Сохранить в галерею',
      'saveToDownloads': 'Сохранить в загрузки',
      'saveImage': 'Сохранить изображение',
      'saveVideo': 'Сохранить видео',
      'saveGif': 'Сохранить GIF',
      'saveToFiles': 'Сохранить в Файлы',
      'saveImageAs': 'Сохранить изображение как…',
      'saveAs': 'Сохранить как…',
      'other': 'Сохранить',
    });
    return '$_temp0';
  }

  @override
  String get saveProgress => 'Загрузка…';

  @override
  String get saveCancel => 'Отмена';

  @override
  String get saveDownloadsLink => 'Загрузки';

  @override
  String saveOneToGallery(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Фото сохранено в галерею',
      'video': 'Видео сохранено в галерею',
      'animation': 'GIF сохранён в галерею',
      'other': 'Сохранено в галерею: 1 объект',
    });
    return '$_temp0';
  }

  @override
  String saveManyToGallery(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count объектов',
      many: '$count объектов',
      few: '$count объекта',
      one: '$count объект',
    );
    String _temp1 = intl.Intl.selectLogic(kind, {
      'photo': 'Сохранено в галерею: $count фото',
      'video': 'Сохранено в галерею: $count видео',
      'animation': 'Сохранено в галерею: $count GIF',
      'other': 'Сохранено в галерею: $_temp0',
    });
    return '$_temp1';
  }

  @override
  String saveOneToDownloads(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Фото сохранено в Загрузки.',
      'video': 'Видео сохранено в Загрузки.',
      'animation': 'GIF сохранён в Загрузки.',
      'other': 'Файл сохранён в Загрузки.',
    });
    return '$_temp0';
  }

  @override
  String saveManyToDownloads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count файлов',
      many: '$count файлов',
      few: '$count файла',
      one: '$count файл',
    );
    return 'Сохранено в Загрузки: $_temp0.';
  }

  @override
  String saveFailed(String failure) {
    String _temp0 = intl.Intl.selectLogic(failure, {
      'accessDenied':
          'Приложению нужен доступ к хранилищу, чтобы сохранять фото, видео и файлы. Разрешите его в настройках.',
      'noSpace': 'Недостаточно места для сохранения.',
      'unsupportedFormat': 'Этот файл нельзя сохранить сюда.',
      'notDownloaded':
          'Не удалось загрузить файл. Проверьте подключение и попробуйте снова.',
      'notFound': 'Файла больше нет на этом устройстве.',
      'other': 'Не удалось сохранить. Попробуйте позже.',
    });
    return '$_temp0';
  }

  @override
  String fileNoHandler(String mimeType) {
    return 'На устройстве нет приложения для файлов типа «$mimeType». Установите его, чтобы открыть файл.';
  }

  @override
  String get fileMissing => 'Файла больше нет на этом устройстве.';

  @override
  String get fileOpenFailed => 'Не удалось открыть файл.';

  @override
  String get fileShareFailed => 'Не удалось поделиться файлом.';

  @override
  String packRemoveQuestion(String title) {
    return 'Удалить «$title»?';
  }

  @override
  String get packRemoveAction => 'Удалить';

  @override
  String get packRemoveCancel => 'Отмена';

  @override
  String get transferTitle => 'Отправка медиа';

  @override
  String get transferText => 'Отправка продолжится в фоне.';

  @override
  String get transferCancelAll => 'Отменить все';

  @override
  String transferUploadsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count отправок',
      many: '$count отправок',
      few: '$count отправки',
      one: '$count отправка',
    );
    return 'Осталось $_temp0';
  }

  @override
  String get sourceLostTitle => 'Файл недоступен';

  @override
  String get sourceLostMessage =>
      'Страница перезагрузилась, и файл больше недоступен. Выберите его снова, чтобы отправить сообщение.';

  @override
  String get sourceLostPickFile => 'Выбрать файл';

  @override
  String get sourceLostCancel => 'Отмена';

  @override
  String get notificationPromptTitle => 'Включите уведомления';

  @override
  String get notificationPromptMessage =>
      'Разрешите уведомления, чтобы видеть, как идёт отправка фото и видео, когда приложение свёрнуто.';

  @override
  String get notificationPromptProceed => 'Продолжить';

  @override
  String get notificationPromptSettings => 'Настройки';

  @override
  String get notificationPromptLater => 'Позже';

  @override
  String deliveryStatus(String glyph) {
    String _temp0 = intl.Intl.selectLogic(glyph, {
      'sending': 'Отправляется',
      'notSent': 'Не отправлено',
      'other': 'Отправлено',
    });
    return '$_temp0';
  }

  @override
  String get deliveryRetry => 'Повторить';

  @override
  String get deliveryRetryHint =>
      'Сообщение не отправлено. Повторите отправку или удалите его.';

  @override
  String attachCaptionOver(int count) {
    return 'Подпись длиннее на $count';
  }

  @override
  String attachTooMany(int limit) {
    return 'Можно выбрать не больше $limit';
  }

  @override
  String get attachKindNotAllowed => 'Такие файлы здесь отправлять нельзя';

  @override
  String attachFileOverLimit(int megabytes) {
    return 'Файл больше $megabytes МБ';
  }

  @override
  String get attachFileTooLarge => 'Файл слишком большой';

  @override
  String get attachEmptyFile => 'Пустой файл';

  @override
  String get attachSlowModeAlbum =>
      'В медленном режиме можно отправить один альбом';

  @override
  String get dayToday => 'Сегодня';

  @override
  String get dayYesterday => 'Вчера';

  @override
  String monthOfDay(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      'january': 'января',
      'february': 'февраля',
      'march': 'марта',
      'april': 'апреля',
      'may': 'мая',
      'june': 'июня',
      'july': 'июля',
      'august': 'августа',
      'september': 'сентября',
      'october': 'октября',
      'november': 'ноября',
      'december': 'декабря',
      'other': '$month',
    });
    return '$_temp0';
  }

  @override
  String dayOfYear(int day, String month) {
    return '$day $month';
  }

  @override
  String dayOfOtherYear(int day, String month, String year) {
    return '$day $month $year';
  }

  @override
  String get unreadMessages => 'Непрочитанные сообщения';

  @override
  String messageMenuLabel(String label) {
    String _temp0 = intl.Intl.selectLogic(label, {
      'retry': 'Повторить',
      'reply': 'Ответить',
      'copy': 'Копировать',
      'copySelectedMessages': 'Копировать выбранное как текст',
      'copySelectedText': 'Копировать выделенный текст',
      'copyLink': 'Копировать ссылку',
      'copyCode': 'Копировать код',
      'addFavourite': 'Добавить в Избранное',
      'deleteFavourite': 'Удалить из Избранного',
      'removeFavourite': 'Убрать из Избранного',
      'addToStickers': 'Добавить в стикеры',
      'addStickers': 'Добавить стикеры',
      'viewStickerSet': 'Посмотреть набор стикеров',
      'viewPack': 'Посмотреть набор',
      'saveToGifs': 'Сохранить в GIF',
      'saveGif': 'Сохранить GIF',
      'saveTone': 'Сохранить для уведомлений',
      'edit': 'Изменить',
      'pin': 'Закрепить',
      'forward': 'Переслать',
      'forwardSelected': 'Переслать выбранные',
      'cancelSending': 'Отменить отправку',
      'cancelSendingTitled': 'Отменить отправку',
      'cancelUpload': 'Отменить загрузку',
      'cancelEditing': 'Отменить изменение',
      'cancelEditingTitled': 'Отменить изменение',
      'delete': 'Удалить',
      'deleteSelected': 'Удалить выбранные',
      'selectMessage': 'Выбрать',
      'selectUpTo': 'Выбрать до этого сообщения',
      'clearSelection': 'Снять выделение',
      'messageLogs': 'Журнал этого сообщения',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String mediaActionLabel(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'saveToGallery': 'Сохранить в галерею',
      'saveToDownloads': 'Сохранить в загрузки',
      'saveAs': 'Сохранить как…',
      'showInFolder': 'Показать в папке',
      'copyImage': 'Копировать изображение',
      'copyFileName': 'Копировать имя файла',
      'share': 'Поделиться',
      'cancelDownload': 'Отменить загрузку',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String emojiFromPack(String pack) {
    return 'В сообщении эмодзи из набора $pack.';
  }

  @override
  String emojiFromPacks(String packs) {
    return 'В сообщении эмодзи из $packs.';
  }

  @override
  String emojiPacksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count набора',
      many: '$count наборов',
      few: '$count наборов',
      one: '$count набора',
    );
    return '$_temp0';
  }

  @override
  String notBuilt(String feature) {
    String _temp0 = intl.Intl.selectLogic(feature, {
      'forward': 'пересылка',
      'reply': 'ответ',
      'pin': 'закрепление',
      'delete': 'удаление отсюда',
      'share': 'отправка в другое приложение',
      'copyImage': 'копирование изображения',
      'voice': 'голосовые сообщения',
      'downloads': 'открытие Загрузок',
      'pageInPlace': 'открытие страницы на месте',
      'pastedMedia': 'отправка вставленных медиа',
      'emojiEffect': 'отправка эффекта эмодзи собеседнику',
      'other': 'это',
    });
    return 'Пока не сделано: $_temp0';
  }

  @override
  String get actionBack => 'Назад';

  @override
  String get actionSearch => 'Поиск';

  @override
  String get actionClear => 'Очистить';

  @override
  String get actionCancel => 'Отмена';

  @override
  String get actionSend => 'Отправить';

  @override
  String get actionRetry => 'Повторить';

  @override
  String get actionCopy => 'Копировать';

  @override
  String get actionDelete => 'Удалить';

  @override
  String get actionEdit => 'Изменить';

  @override
  String get actionSelectText => 'Выбрать текст';

  @override
  String get actionPaste => 'Вставить';

  @override
  String get actionMoreOptions => 'Ещё';

  @override
  String get actionCloseMenu => 'Закрыть меню';

  @override
  String get actionClearSelection => 'Снять выделение';

  @override
  String get actionCloseSearch => 'Закрыть поиск';

  @override
  String get actionSearchDown => 'Следующий результат';

  @override
  String get actionSearchUp => 'Предыдущий результат';

  @override
  String get pageSettings => 'Настройки';

  @override
  String get pageDebugTools => 'Инструменты отладки';

  @override
  String linkOpen(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'mention': 'Открыть профиль',
      'username': 'Открыть профиль',
      'hashtag': 'Искать хештег',
      'web': 'Открыть ссылку',
      'other': 'Открыть',
    });
    return '$_temp0';
  }

  @override
  String linkCopy(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'mention': 'Копировать упоминание',
      'username': 'Копировать упоминание',
      'hashtag': 'Копировать хештег',
      'other': 'Копировать ссылку',
    });
    return '$_temp0';
  }

  @override
  String linkNotice(String kind, String target) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'web': 'Открываем: $target',
      'mention': 'Упоминание: $target',
      'username': 'Имя пользователя: $target',
      'hashtag': 'Хештег: $target',
      'other': 'Ссылка: $target',
    });
    return '$_temp0';
  }

  @override
  String noticeUserProfile(String name) {
    return 'Профиль: $name';
  }

  @override
  String noticeUserProfileOf(String name, String id) {
    return 'Профиль: $name (id $id)';
  }

  @override
  String noticeResolvingUsername(String name) {
    return 'Ищем пользователя: $name';
  }

  @override
  String noticeSearchHashtag(String tag) {
    return 'Поиск: #$tag';
  }

  @override
  String get noticeFileNameCopied => 'Имя файла скопировано';

  @override
  String pastedMediaTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Отправить $count объектов',
      few: 'Отправить $count объекта',
      one: 'Отправить $count объект',
    );
    return '$_temp0';
  }

  @override
  String get pastedMediaImage => 'изображение';

  @override
  String get chatFallbackTitle => 'Чат';

  @override
  String chatMessagesSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сообщений',
      few: '$count сообщения',
      one: '$count сообщение',
    );
    return '$_temp0';
  }

  @override
  String chatSubscribers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count подписчиков',
      few: '$count подписчика',
      one: '$count подписчик',
    );
    return '$_temp0';
  }

  @override
  String chatSearchPlace(int place, int count) {
    return '$place из $count';
  }

  @override
  String get chatSearchEmpty => 'Ничего не найдено';

  @override
  String get messageEdited => 'изменено';

  @override
  String messageEditedAt(String time) {
    return 'изменено $time';
  }

  @override
  String get messageForwardedFrom => 'Переслано от';

  @override
  String messageNumber(int id) {
    return 'Сообщение №$id';
  }

  @override
  String get messagesEmptyTitle => 'Сообщений пока нет';

  @override
  String get messagesEmptyHint => 'Начните разговор ниже.';

  @override
  String messagesFailed(int first, int last) {
    return 'Не удалось загрузить сообщения $first–$last';
  }

  @override
  String messagesFailedAgain(int first, int last, int attempt) {
    return 'Не удалось загрузить сообщения $first–$last (попытка $attempt)';
  }

  @override
  String get backendUnavailable => 'Сервер недоступен';

  @override
  String get chatOpening => 'Сообщения загружаются';

  @override
  String get chatOpenFailed => 'Не удалось открыть чат';

  @override
  String get chatOpenFailedHint =>
      'Проверьте подключение и попробуйте ещё раз.';

  @override
  String get appStartFailed => 'Не удалось запустить приложение';

  @override
  String get actionSave => 'Сохранить';

  @override
  String get actionClose => 'Закрыть';

  @override
  String get actionRename => 'Переименовать';

  @override
  String get actionRemove => 'Удалить';

  @override
  String get actionReset => 'Сбросить';

  @override
  String get pageFolders => 'Папки';

  @override
  String get pageFolderName => 'Название папки';

  @override
  String get pageContacts => 'Контакты';

  @override
  String get pageLogs => 'Журнал';

  @override
  String get pageNotes => 'Заметки';

  @override
  String folderPreset(String preset) {
    String _temp0 = intl.Intl.selectLogic(preset, {
      'personal': 'Личные',
      'groups': 'Группы',
      'channels': 'Каналы',
      'unread': 'Непрочитанные',
      'other': '$preset',
    });
    return '$_temp0';
  }

  @override
  String folderKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'contacts': 'контакты',
      'nonContacts': 'не контакты',
      'groups': 'группы',
      'channels': 'каналы',
      'bots': 'боты',
      'other': '$kind',
    });
    return '$_temp0';
  }

  @override
  String get folderAllChats => 'Все чаты';

  @override
  String get folderUnreadOnly => 'только непрочитанные';

  @override
  String folderChatsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'добавлено: $count',
    );
    return '$_temp0';
  }

  @override
  String get foldersSection => 'Мои папки';

  @override
  String get foldersHint =>
      'Чтобы переместить папку, удерживайте её за ручку. В том же порядке идут вкладки над списком чатов.';

  @override
  String get foldersNotChanged =>
      'Не удалось изменить папки. Попробуйте ещё раз.';

  @override
  String get folderCreate => 'Создать папку';

  @override
  String get folderFromPreset => 'Из шаблона';

  @override
  String get foldersPeopleSection => 'Люди';

  @override
  String get foldersPeopleHint =>
      'От того, кто в контактах, зависит, какие личные чаты показывают папки контактов и не контактов.';

  @override
  String get folderNameSection => 'Название';

  @override
  String folderNameLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'До $count символов.',
      one: 'До $count символа.',
    );
    return '$_temp0';
  }

  @override
  String get contactsUnreachable =>
      'Не удалось связаться с сервером. Попробуйте ещё раз.';

  @override
  String contactsAdded(String name) {
    return '$name: добавлено в контакты';
  }

  @override
  String contactsRemoved(String name) {
    return '$name: удалено из контактов';
  }

  @override
  String get contactsRemoveTitle => 'Удалить контакт';

  @override
  String contactsRemoveQuestion(String name) {
    return 'Удалить $name из контактов?';
  }

  @override
  String contactsRemoveLabel(String name) {
    return 'Удалить: $name';
  }

  @override
  String get contactsSection => 'Мои контакты';

  @override
  String get contactsEmpty =>
      'Контактов пока нет: добавьте собеседника из личного чата.';

  @override
  String get contactsBot => 'бот';

  @override
  String get contactsAdd => 'Добавить контакт';

  @override
  String get contactsAllAdded => 'Все ваши собеседники уже в контактах';

  @override
  String get logsResume => 'Продолжить';

  @override
  String get logsPause => 'Пауза';

  @override
  String get logsExport => 'Экспорт';

  @override
  String logsShowing(int visible, int total) {
    return 'Показано $visible из $total';
  }

  @override
  String get logsEmpty =>
      'Событий пока нет. Здесь появится то, о чём сообщает чат.';

  @override
  String get logsNoMatches =>
      'Ничего не найдено. Включите больше уровней или категорий либо очистите id.';

  @override
  String get logsFilterHint => 'Фильтр по id';

  @override
  String logsNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых',
      one: '$count новое',
    );
    return '$_temp0';
  }

  @override
  String logField(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'level': 'Уровень',
      'moment': 'Время',
      'source': 'Источник',
      'ids': 'Идентификаторы',
      'fields': 'Поля',
      'error': 'Ошибка',
      'stackTrace': 'Стек вызовов',
      'other': '$field',
    });
    return '$_temp0';
  }

  @override
  String get logCopied => 'Скопировано';

  @override
  String notifyKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'direct': 'Личные чаты',
      'group': 'Группы',
      'channel': 'Каналы',
      'other': '$kind',
    });
    return '$_temp0';
  }

  @override
  String get notifyResetTitle => 'Сбросить уведомления';

  @override
  String get notifyResetQuestion =>
      'Все настройки уведомлений вернутся к исходным: на этом устройстве и для вашего аккаунта.';

  @override
  String get notifyChatsSection => 'Уведомления из чатов';

  @override
  String get notifyChatsHint =>
      'Хранятся в вашем аккаунте: их соблюдает каждое устройство, на котором вы вошли.';

  @override
  String get notifyAllow => 'Разрешить уведомления';

  @override
  String get notifyNotAllowedYet => 'Уведомления ещё не разрешены';

  @override
  String get notifyTurnedOff => 'Выключены в настройках системы';

  @override
  String get notifyInAppSection => 'Уведомления в приложении';

  @override
  String get notifyInAppSounds => 'Звуки в приложении';

  @override
  String get notifyInAppVibrate => 'Вибрация в приложении';

  @override
  String get notifyInAppPreview => 'Текст в приложении';

  @override
  String get notifyInChatSounds => 'Звуки в чате';

  @override
  String get notifyInChatSoundsDetail => 'Сообщение в чате, который вы читаете';

  @override
  String get notifyBadgeSection => 'Счётчик на значке';

  @override
  String get notifyBadgeMuted => 'Учитывать чаты без звука';

  @override
  String get notifyBadgeMessages => 'Считать непрочитанные сообщения';

  @override
  String get notifyBadgeMessagesDetail =>
      'Если выключено, считаются чаты с непрочитанными';

  @override
  String get notifyOtherSection => 'Другое';

  @override
  String get cuesSection => 'Звуки и вибрация';

  @override
  String get cuesSounds => 'Короткие звуки';

  @override
  String get cuesSoundsDetail =>
      'Отправка и приём сообщений, уведомления в приложении';

  @override
  String get cuesHaptics => 'Виброотклик';

  @override
  String get viewOnceSection => 'Одноразовые сообщения';

  @override
  String get viewOnceOwnCounts => 'Учитывать мой просмотр';

  @override
  String get viewOnceOwnCountsDetail =>
      'Для проверки: моё одноразовое сообщение исчезает и после моего просмотра';

  @override
  String get cuesHapticsDetail => 'Долгие нажатия, свайпы, запись';

  @override
  String get raiseToListen => 'Слушать у уха';

  @override
  String get raiseToListenDetail =>
      'Поднесите телефон к уху, и голосовое сообщение зазвучит в разговорном динамике';

  @override
  String get raiseToListenBothDetail =>
      'У уха голосовые сообщения звучат в разговорном динамике, а если слушать нечего, начинается запись';

  @override
  String get raiseToSpeak => 'Говорить у уха';

  @override
  String get raiseToSpeakDetail =>
      'В чате телефон у уха включает первое непрослушанное голосовое сообщение или начинает запись';

  @override
  String get cuesNoticeVibration => 'Вибрация уведомлений в приложении';

  @override
  String cuesNoticeVibrationOf(String choice) {
    String _temp0 = intl.Intl.selectLogic(choice, {
      'standard': 'По умолчанию',
      'short': 'Короткая',
      'long': 'Длинная',
      'whenRingerSilent': 'Только без звука',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get notifySystemSettings => 'Настройки системы';

  @override
  String get notifySystemSettingsDetail => 'Уведомления приложения в системе';

  @override
  String get notifyResetAll => 'Сбросить все уведомления';

  @override
  String notifyState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'off': 'Выключены',
      'withPreview': 'Включены, с текстом',
      'other': 'Включены, без текста',
    });
    return '$_temp0';
  }

  @override
  String get notifyShow => 'Показывать уведомления';

  @override
  String get notifyPreview => 'Текст сообщения';

  @override
  String get notifyPreviewDetail => 'Сообщение в уведомлении';

  @override
  String get notifySuggestionTitle => 'Включите уведомления';

  @override
  String get notifySuggestionDetail =>
      'Узнавайте о новых сообщениях, пока эта вкладка в фоне';

  @override
  String get notesHint => 'Списки включены: начните строку с «- » или «1. ».';

  @override
  String get settingsMessagesSection => 'Сообщения';

  @override
  String get settingsMessagesHint =>
      'Когда крупные эмодзи включены, сообщение из одних эмодзи показывается крупно и без пузыря.';

  @override
  String get settingsCorners => 'Углы сообщений';

  @override
  String get settingsCornersQuestion => 'Насколько скруглить пузыри?';

  @override
  String get settingsCornersAnswer => 'Подвигайте ползунок и посмотрите.';

  @override
  String get settingsLargeEmoji => 'Крупные эмодзи';

  @override
  String get settingsEnlargeUpTo => 'Увеличивать до';

  @override
  String get settingsEnlargeUpToDetail =>
      'Сколько обычных эмодзи в сообщении ещё показываются крупно';

  @override
  String get settingsDoublePressSection => 'Двойное нажатие на сообщение';

  @override
  String get settingsDoublePressHint =>
      'Одиночное нажатие ждёт мгновение, не будет ли второго, и только потом открывает меню.';

  @override
  String settingsDoublePress(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'react': 'Реакция',
      'reply': 'Ответ',
      'nothing': 'Ничего',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String get settingsQuickReaction => 'Быстрая реакция';

  @override
  String get settingsReactionButton => 'Кнопка реакции на сообщениях';

  @override
  String get settingsChatListSection => 'Список чатов';

  @override
  String get settingsQuickActionHint =>
      'Смахните чат в сторону пальцем или двумя пальцами на трекпаде, чтобы выполнить быстрое действие.';

  @override
  String get settingsQuickAction => 'Быстрое действие';

  @override
  String get settingsQuickActionOnSwipe => 'Быстрое действие при смахивании';

  @override
  String get settingsSwipeLeft => 'Смахивание влево в списке чатов';

  @override
  String get settingsSwipeChangeFolder => 'Сменить папку';

  @override
  String get settingsSwipeOff => 'Выключено';

  @override
  String get settingsFoldersHint =>
      'Папки показываются вкладками над списком чатов. От того, кто в контактах, зависит, какие личные чаты показывает папка контактов.';

  @override
  String get settingsChatFolders => 'Папки с чатами';

  @override
  String get settingsPrivacySection => 'Конфиденциальность';

  @override
  String get settingsPrivacyHint =>
      'Если скрыть, другие увидят примерное время (недавно, на этой неделе, в этом месяце) вместо точного и статуса «в сети».';

  @override
  String get settingsLastSeenDetail => 'Кто видит, когда вы были в сети';

  @override
  String get settingsDemosSection => 'Примеры';

  @override
  String get settingsNotesDetail =>
      'Поле с маркированными и нумерованными списками';

  @override
  String get settingsDataSection => 'Данные и диагностика';

  @override
  String get settingsLogsDetail => 'Журнал диагностики приложения';

  @override
  String get settingsClearCache => 'Очистить кэш сообщений';

  @override
  String settingsCacheState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'clearing': 'Очищаем…',
      'cleared': 'Очищено',
      'failed': 'Не удалось очистить. Попробуйте ещё раз.',
      'other': 'Все чаты снова прочитаются с сервера',
    });
    return '$_temp0';
  }

  @override
  String get editorDone => 'Готово';

  @override
  String get editorCancel => 'Отмена';

  @override
  String get editorReset => 'Сбросить';

  @override
  String get editorAuto => 'Авто';

  @override
  String get editorUndo => 'Отменить';

  @override
  String get editorRedo => 'Повторить';

  @override
  String get editorDiscardTitle => 'Отменить изменения';

  @override
  String get editorDiscardText => 'Вы точно хотите отменить все изменения?';

  @override
  String get editorDiscard => 'Не сохранять';

  @override
  String get editorNotOpened => 'Не удалось открыть';

  @override
  String get editorNotEncodable =>
      'На этом устройстве это видео нельзя изменить';

  @override
  String get editorNotRestored => 'Не удалось открыть прошлые изменения';

  @override
  String get editorNotFinished => 'Изменения не сохранены';

  @override
  String get editorVideoTooLarge => 'Видео слишком большое для отправки';

  @override
  String get editorPaintFull => 'Больше рисовать нельзя: нет места';

  @override
  String get editorPhotoQuality => 'Высокое качество';

  @override
  String get editorPhotoHd => 'HD';

  @override
  String get editorPhotoSd => 'SD';

  @override
  String get editorFrame => 'Обрезка';

  @override
  String get editorWheel => 'Выравнивание';

  @override
  String get editorTurn => 'Повернуть';

  @override
  String get editorMirror => 'Отразить';

  @override
  String get editorRatios => 'Соотношение сторон';

  @override
  String get editorRatioFree => 'Свободно';

  @override
  String get editorRatioOriginal => 'Оригинал';

  @override
  String get editorRatioSquare => 'Квадрат';

  @override
  String get editorCorners => 'Углы';

  @override
  String get editorCornersHint => 'Выберите, насколько скруглить углы.';

  @override
  String get editorCornersLarge => 'Большие';

  @override
  String get editorCornersMedium => 'Средние';

  @override
  String get editorCornersSmall => 'Маленькие';

  @override
  String get editorCornersNone => 'Без скругления';

  @override
  String get editorAdjust => 'Коррекция';

  @override
  String get editorTints => 'Оттенки';

  @override
  String get editorBlur => 'Размытие';

  @override
  String get editorCurves => 'Кривые';

  @override
  String get editorSkin => 'Сглаживание кожи';

  @override
  String get editorEnhance => 'Улучшение';

  @override
  String get editorExposure => 'Экспозиция';

  @override
  String get editorContrast => 'Контраст';

  @override
  String get editorSaturation => 'Насыщенность';

  @override
  String get editorWarmth => 'Теплота';

  @override
  String get editorFade => 'Выцветание';

  @override
  String get editorHighlights => 'Света';

  @override
  String get editorShadows => 'Тени';

  @override
  String get editorVignette => 'Виньетка';

  @override
  String get editorGrain => 'Зерно';

  @override
  String get editorSharpen => 'Резкость';

  @override
  String get editorBrightness => 'Яркость';

  @override
  String get editorTintShadows => 'Тени';

  @override
  String get editorTintHighlights => 'Света';

  @override
  String get editorIntensity => 'Интенсивность';

  @override
  String get editorNone => 'Нет';

  @override
  String get editorBlurOff => 'Выкл.';

  @override
  String get editorBlurRadial => 'Круговое';

  @override
  String get editorBlurLinear => 'Линейное';

  @override
  String get editorCurveAll => 'Все';

  @override
  String get editorCurveRed => 'Красный';

  @override
  String get editorCurveGreen => 'Зелёный';

  @override
  String get editorCurveBlue => 'Синий';

  @override
  String get editorBrush => 'Рисунок';

  @override
  String get editorShapes => 'Фигуры';

  @override
  String get editorText => 'Текст';

  @override
  String get editorStickers => 'Стикеры';

  @override
  String get editorAllColours => 'Все цвета';

  @override
  String get editorTrim => 'Обрезка по времени';

  @override
  String get editorMute => 'Без звука';

  @override
  String get editorQuality => 'Качество';

  @override
  String get editorCover => 'Обложка';

  @override
  String get editorMuted => 'Видео отправится без звука';

  @override
  String get editorUnmuted => 'Видео отправится со звуком';

  @override
  String get editorQualityFixed =>
      'Видео слишком маленькое для выбора качества';

  @override
  String get editorQualityLow => 'Низкое';

  @override
  String get editorQualityHigh => 'Высокое';

  @override
  String get editorPlay => 'Воспроизвести';

  @override
  String get editorPause => 'Пауза';

  @override
  String get editorQualityWhole => 'Оригинал';

  @override
  String get editorSetCover => 'Выбрать обложку';

  @override
  String get editorCoverFromPhotos => 'Из галереи';

  @override
  String get editorTrimStart => 'Начало';

  @override
  String get editorTrimEnd => 'Конец';

  @override
  String get editorPosition => 'Позиция';

  @override
  String get editorCutout => 'Вырезать';

  @override
  String get editorCutoutHint => 'Нажмите на объект, чтобы вырезать его';

  @override
  String get editorUndoCut => 'Вернуть фон';

  @override
  String get editorErase => 'Стереть';

  @override
  String get editorRestore => 'Восстановить';

  @override
  String get editorOutline => 'Контур';

  @override
  String get editorBrushSize => 'Размер';

  @override
  String get editorNotCutOut => 'Не удалось вырезать объект';

  @override
  String get editorMotionStill => 'Анимация здесь не проигрывается';

  @override
  String get editorMotionReordered => 'Порядок некоторых элементов изменился';

  @override
  String get editorColourGrid => 'Сетка';

  @override
  String get editorColourSpectrum => 'Спектр';

  @override
  String get editorColourSliders => 'Ползунки';

  @override
  String get editorColourRed => 'Красный';

  @override
  String get editorColourGreen => 'Зелёный';

  @override
  String get editorColourBlue => 'Синий';

  @override
  String get editorColourOpacity => 'Непрозрачность';

  @override
  String get editorColourHex => 'Цвет в HEX #';

  @override
  String get editorColourEyedropper => 'Взять цвет с изображения';

  @override
  String get editorColourDone => 'Готово';

  @override
  String get editorColourCancel => 'Отмена';

  @override
  String get editorColourClose => 'Закрыть';

  @override
  String get editorColourColor => 'Цвет';

  @override
  String get editorDrawPen => 'Ручка';

  @override
  String get editorDrawMarker => 'Маркер';

  @override
  String get editorDrawNeon => 'Неон';

  @override
  String get editorDrawArrowBrush => 'Кисть-стрелка';

  @override
  String get editorDrawEraser => 'Ластик';

  @override
  String get editorDrawBlur => 'Размытие';

  @override
  String get editorDrawSize => 'Размер';

  @override
  String get editorDrawColour => 'Цвет';

  @override
  String get editorDrawClear => 'Очистить рисунок';

  @override
  String get editorDrawClearText => 'Очистить';

  @override
  String get editorDrawAddShape => 'Добавить фигуру';

  @override
  String get editorDrawRectangle => 'Прямоугольник';

  @override
  String get editorDrawEllipse => 'Круг';

  @override
  String get editorDrawStar => 'Звезда';

  @override
  String get editorDrawBubble => 'Облачко';

  @override
  String get editorDrawArrow => 'Стрелка';

  @override
  String get editorDrawFilled => 'С заливкой';

  @override
  String get editorDrawAddText => 'Добавить текст';

  @override
  String get editorDrawTextHint => 'Ваш текст';

  @override
  String get editorDrawEmoji => 'Эмодзи';

  @override
  String get editorDrawKeyboard => 'Клавиатура';

  @override
  String get editorDrawStyle => 'Стиль';

  @override
  String get editorDrawStyleFilled => 'С заливкой';

  @override
  String get editorDrawStyleSemi => 'Полупрозрачный';

  @override
  String get editorDrawStyleFramed => 'С обводкой';

  @override
  String get editorDrawStylePlain => 'Обычный';

  @override
  String get editorDrawTypeface => 'Шрифт';

  @override
  String get editorDrawAlign => 'Выравнивание';

  @override
  String get editorDrawAlignStart => 'По началу';

  @override
  String get editorDrawAlignCenter => 'По центру';

  @override
  String get editorDrawAlignEnd => 'По концу';

  @override
  String get editorDrawSticker => 'Стикер';

  @override
  String get editorDrawPhoto => 'Фото';

  @override
  String get editorDrawMenu => 'Действия';

  @override
  String get editorDrawBack => 'Назад';

  @override
  String get editorDrawDelete => 'Удалить';

  @override
  String get editorDrawEdit => 'Изменить';

  @override
  String get editorDrawFlip => 'Отразить';

  @override
  String get editorDrawBringForward => 'На передний план';

  @override
  String get editorDrawDuplicate => 'Дублировать';

  @override
  String editorTypeface(String typeface) {
    String _temp0 = intl.Intl.selectLogic(typeface, {
      'regular': 'Обычный',
      'italic': 'Курсив',
      'serif': 'С засечками',
      'condensed': 'Узкий',
      'mono': 'Моноширинный',
      'hand': 'Рукописный',
      'other': '$typeface',
    });
    return '$_temp0';
  }

  @override
  String get editorOpenFailedPhoto => 'Не удалось открыть фото';

  @override
  String get editorPickAnother => 'Выбрать другое';

  @override
  String get editorUnavailableTitle => 'Редактор недоступен';

  @override
  String get editorUnavailableMessage =>
      'Здесь приложению негде хранить изменённые фото.';

  @override
  String get editorNotKept => 'Не удалось сохранить изменения';

  @override
  String get editorCreateSticker => 'Создать стикер';

  @override
  String get attachLibraryEdited => 'изменено';

  @override
  String get attachReplacePhoto => 'Заменить на фото';

  @override
  String get attachReplaceVideo => 'Заменить на видео';

  @override
  String get attachReplaceFile => 'Заменить на файл';

  @override
  String get attachReplaceGif => 'Заменить на GIF';

  @override
  String get attachBoxSendAsDocument => 'Отправить как документ';

  @override
  String get attachBoxRenameFile => 'Переименовать';

  @override
  String get attachBoxRenameTitle => 'Переименовать файл';

  @override
  String get attachBoxEditCaption => 'Изменить подпись';

  @override
  String get attachBoxSave => 'Сохранить';

  @override
  String get attachBoxEditHint => 'Нажмите на фото, чтобы изменить его.';

  @override
  String get attachBoxOneFile => 'В сообщение можно вставить только один файл.';

  @override
  String get attachDropImagesHere => 'Перетащите сюда изображения';

  @override
  String get attachDropPhotosHere => 'Перетащите сюда фото';

  @override
  String get attachDropMediaHere => 'Перетащите сюда фото и видео';

  @override
  String get attachDropFilesHere => 'Перетащите сюда файлы';

  @override
  String get attachDropFolderHere => 'Перетащите сюда папку';

  @override
  String get attachDropToSendUncompressed => 'чтобы отправить их без сжатия';

  @override
  String get attachDropToSendQuick => 'для быстрой отправки';

  @override
  String get attachDropToSendAsMedia => 'чтобы отправить их как медиа';

  @override
  String get attachDropToSendAsFiles => 'чтобы отправить их как документы';

  @override
  String get attachDropToSendFolderFiles => 'чтобы отправить все её файлы';

  @override
  String get attachDropFilesHereToSend => 'Перетащите файлы сюда для отправки';

  @override
  String get attachDropQuickly => 'быстрым способом';

  @override
  String get attachDropUncompressed => 'без сжатия';

  @override
  String attachDropAddItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Добавить файлы',
      one: 'Добавить файл',
    );
    return '$_temp0';
  }

  @override
  String get attachEditNotOpened => 'Не удалось открыть файл';

  @override
  String get attachEditNotFinished => 'Изменения не сохранены';

  @override
  String attachEditsLost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Правки некоторых фото не сохранились',
      one: 'Правки фото не сохранились',
    );
    return '$_temp0';
  }

  @override
  String get dropRefusedNotAFile => 'Это нельзя отправить файлами';

  @override
  String get dropRefusedTooLarge => 'Файл слишком большой для отправки';

  @override
  String get dropRefusedUnreadable => 'Не удалось прочитать файл';

  @override
  String get dropRefusedEmptyFolder => 'В папке нет файлов';

  @override
  String get dropRefusedNotHere => 'В этот чат нельзя отправлять файлы';

  @override
  String get dropRefusedNotIntoMessage => 'Это нельзя вставить в сообщение';

  @override
  String get dropRefusedIsSending => 'Сообщение уже отправляется';

  @override
  String get messageEditAddMedia => 'Добавить медиа';

  @override
  String get messageEditAddMediaHint => 'Нажмите, чтобы добавить медиа';

  @override
  String messageEditMedia(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Изменить фото',
      'video': 'Изменить видео',
      'animation': 'Изменить GIF',
      'audio': 'Изменить аудио',
      'other': 'Изменить файл',
    });
    return '$_temp0';
  }

  @override
  String messageEditMediaHint(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Нажмите, чтобы изменить фото',
      'video': 'Нажмите, чтобы изменить видео',
      'animation': 'Нажмите, чтобы изменить GIF',
      'audio': 'Нажмите, чтобы изменить аудио',
      'other': 'Нажмите, чтобы изменить файл',
    });
    return '$_temp0';
  }

  @override
  String messageEditReplace(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Заменить фото',
      'video': 'Заменить видео',
      'animation': 'Заменить GIF',
      'audio': 'Заменить аудио',
      'other': 'Заменить файл',
    });
    return '$_temp0';
  }

  @override
  String get messageEditSendAsNew => 'Отправить как новое';

  @override
  String get messageEditGone => 'Сообщение удалено';

  @override
  String get messageEditNotReplaced => 'Не удалось изменить сообщение';

  @override
  String get messageEditOnlyOneFile =>
      'В сообщение можно вставить только один файл';

  @override
  String get messageEditNotSent => 'Не удалось отправить сообщение';

  @override
  String get editLostTitle => 'Правки потеряны';

  @override
  String get editLostMessage =>
      'Отредактированного фото больше нет, и восстановить правки не удалось. Можно выбрать фото снова, но оно отправится без правок.';

  @override
  String get notAPhotoTitle => 'Это не фото';

  @override
  String get notAPhotoMessage =>
      'Правки потеряны, а выбранный файл не открылся как фото. Выберите другое, оно отправится без правок.';

  @override
  String get sourceLostPickPhoto => 'Выбрать фото';

  @override
  String get bulletinEditLost =>
      'Не отправлено: исходного видео или правок больше нет. Без правок оно не отправляется.';

  @override
  String denialNotEditable(String obstacle) {
    String _temp0 = intl.Intl.selectLogic(obstacle, {
      'notSent': 'Сообщение ещё не отправлено.',
      'forwarded': 'Пересланное сообщение нельзя изменить.',
      'notOwn': 'Изменять можно только свои сообщения.',
      'windowPassed': 'Время на изменение сообщения истекло.',
      'albumKind': 'Этот файл нельзя добавить в альбом.',
      'protectedContent': 'Содержимое этого чата защищено от копирования.',
      'notDownloaded': 'Сначала скачайте файл.',
      'other': 'Это нельзя изменить.',
    });
    return '$_temp0';
  }

  @override
  String get settingsProfileSection => 'Профиль';

  @override
  String get settingsAvatar => 'Фото профиля';

  @override
  String get settingsPickPhoto => 'Выбрать фото';

  @override
  String get settingsCropOnly => 'Только обрезать';

  @override
  String get settingsRemovePhoto => 'Удалить фото';

  @override
  String get settingsAppearanceSection => 'Оформление';

  @override
  String get settingsWallpaper => 'Фон чатов';

  @override
  String get settingsWallpaperDefault => 'Стандартный';

  @override
  String get settingsWallpaperOwn => 'Своё фото';

  @override
  String get settingsWallpaperReset => 'Вернуть стандартный';

  @override
  String get attachShowPreview => 'Показать предпросмотр';

  @override
  String get attachLibraryFailed => 'Не удалось загрузить фото и видео';

  @override
  String get attachLibraryRetry => 'Повторить';

  @override
  String get attachFileUnreadable => 'Не удалось открыть файл';

  @override
  String get attachFilesUnavailable => 'Не удалось открыть файлы';

  @override
  String get attachFilesTitle => 'Выберите файл';

  @override
  String get attachFilesBack => 'Назад';

  @override
  String get attachFilesSearch => 'Поиск';

  @override
  String get attachFilesClearSearch => 'Очистить';

  @override
  String get attachFilesCloseSearch => 'Закрыть поиск';

  @override
  String get attachFilesSortByDate => 'Сортировать по дате';

  @override
  String get attachFilesSortByName => 'Сортировать по имени';

  @override
  String get attachFilesStorageTitle => 'Внутренняя память';

  @override
  String get attachFilesStorageText => 'Обзор файловой системы';

  @override
  String get attachFilesRemovableTitle => 'Карта памяти';

  @override
  String get attachFilesRemovableText => 'Обзор внешнего накопителя';

  @override
  String get attachFilesAppFolderTitle => 'Папка приложения';

  @override
  String get attachFilesAppFolderText => 'Обзор файлов приложения';

  @override
  String get attachFilesGalleryTitle => 'Галерея';

  @override
  String get attachFilesGalleryText => 'Отправка изображений без сжатия';

  @override
  String get attachFilesFolder => 'Папка';

  @override
  String get attachFilesPickedElsewhere => 'Выбранные файлы';

  @override
  String get attachFilesSent => 'Недавно отправленные файлы';

  @override
  String get attachFilesByName => 'Файлы А–Я';

  @override
  String get attachFilesLoading => 'Загрузка файлов';

  @override
  String get attachFilesNoneTitle => 'Нет недавних файлов';

  @override
  String get attachFilesNoneText => 'Здесь появятся отправленные файлы.';

  @override
  String get attachFilesEmptyFolderTitle => 'Пустая папка';

  @override
  String get attachFilesEmptyFolderText => 'Здесь нет файлов.';

  @override
  String get attachFilesNoResultsTitle => 'Ничего не найдено';

  @override
  String attachFilesNoResultsText(String query) {
    return 'По запросу «$query» ничего не найдено.';
  }

  @override
  String get attachFilesSearchFailedTitle => 'Поиск не удался';

  @override
  String get attachFilesSearchFailedText => 'Попробуйте ещё раз позже.';

  @override
  String get attachFilesNoAccessTitle => 'Нет доступа';

  @override
  String get attachFilesAccessNeeded =>
      'Разрешите доступ, чтобы видеть эти файлы.';

  @override
  String get attachFilesAccessDenied =>
      'Доступ запрещён. Разрешите его в настройках системы.';

  @override
  String get attachFilesAccessGone => 'Это хранилище больше недоступно.';

  @override
  String attachFilesDate(String day, String month, String year) {
    return '$day.$month.$year';
  }

  @override
  String get mediaVoiceKind => 'Голосовое сообщение';

  @override
  String mediaSpeedAction(String speed) {
    return 'Скорость воспроизведения: $speed';
  }

  @override
  String get mediaUnlistened => 'Не прослушано';

  @override
  String get mediaTranscribeAction => 'Показать расшифровку';

  @override
  String get mediaCloseTranscriptAction => 'Скрыть расшифровку';

  @override
  String get mediaTranscriptEmpty => 'Слова не распознаны.';

  @override
  String get mediaTranscriptFailed => 'Не удалось расшифровать.';

  @override
  String get mediaTranscriptTooLong =>
      'Запись слишком длинная для расшифровки.';

  @override
  String mediaTranscriptModelMissing(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'none': 'Для расшифровки скачайте язык.',
      'other': 'Для расшифровки скачайте язык: $language.',
    });
    return '$_temp0';
  }

  @override
  String get mediaTranscriptDownloadFailed => 'Не удалось скачать модель речи.';

  @override
  String get mediaTranscriptLanguageUnknown => 'Не удалось определить язык.';

  @override
  String mediaTranscriptLanguageNotSupported(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'none': 'Этот язык пока не расшифровывается.',
      'other': 'Этот язык пока не расшифровывается: $language.',
    });
    return '$_temp0';
  }

  @override
  String mediaTranscriptDownloading(
    String language,
    String received,
    String total,
  ) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'none': 'Загрузка модели речи: $received / $total',
      'other': 'Загрузка языка ($language): $received / $total',
    });
    return '$_temp0';
  }

  @override
  String speechLanguageName(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'af': 'африкаанс',
      'am': 'амхарский',
      'ar': 'арабский',
      'as': 'ассамский',
      'az': 'азербайджанский',
      'ba': 'башкирский',
      'be': 'белорусский',
      'bg': 'болгарский',
      'bn': 'бенгальский',
      'bs': 'боснийский',
      'ca': 'каталанский',
      'cs': 'чешский',
      'da': 'датский',
      'de': 'немецкий',
      'el': 'греческий',
      'en': 'английский',
      'es': 'испанский',
      'et': 'эстонский',
      'fa': 'персидский',
      'fi': 'финский',
      'fr': 'французский',
      'gu': 'гуджарати',
      'he': 'иврит',
      'hi': 'хинди',
      'hr': 'хорватский',
      'hu': 'венгерский',
      'hy': 'армянский',
      'id': 'индонезийский',
      'is': 'исландский',
      'it': 'итальянский',
      'ja': 'японский',
      'ka': 'грузинский',
      'kk': 'казахский',
      'km': 'кхмерский',
      'kn': 'каннада',
      'ko': 'корейский',
      'ku': 'курдский',
      'ky': 'киргизский',
      'lo': 'лаосский',
      'lt': 'литовский',
      'lv': 'латышский',
      'mk': 'македонский',
      'ml': 'малаялам',
      'mn': 'монгольский',
      'mr': 'маратхи',
      'ms': 'малайский',
      'my': 'бирманский',
      'ne': 'непальский',
      'nl': 'нидерландский',
      'no': 'норвежский',
      'or': 'ория',
      'pa': 'панджаби',
      'pl': 'польский',
      'pt': 'португальский',
      'ro': 'румынский',
      'ru': 'русский',
      'si': 'сингальский',
      'sk': 'словацкий',
      'sl': 'словенский',
      'sq': 'албанский',
      'sr': 'сербский',
      'sv': 'шведский',
      'sw': 'суахили',
      'ta': 'тамильский',
      'te': 'телугу',
      'tg': 'таджикский',
      'th': 'тайский',
      'tk': 'туркменский',
      'tl': 'тагальский',
      'tr': 'турецкий',
      'tt': 'татарский',
      'uk': 'украинский',
      'ur': 'урду',
      'uz': 'узбекский',
      'vi': 'вьетнамский',
      'yue': 'кантонский',
      'zh': 'китайский',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get mediaRoundKind => 'Видеосообщение';

  @override
  String mediaScanSeconds(int seconds) {
    return '$seconds сек.';
  }

  @override
  String get recordSlideToCancel => 'Влево — отмена';

  @override
  String get recordReleaseToSend => 'Для отмены отпустите курсор вне поля';

  @override
  String get recordCancel => 'Отмена';

  @override
  String get recordPause => 'Пауза';

  @override
  String get recordResume => 'Продолжить';

  @override
  String recordRecording(String time) {
    return 'Идёт запись, $time';
  }

  @override
  String get recordVoiceKind => 'Голосовое сообщение';

  @override
  String get recordRoundKind => 'Видеосообщение';

  @override
  String get recordHoldForVoice =>
      'Удерживайте для записи звука. Нажмите для переключения в режим видео.';

  @override
  String get recordHoldForRound =>
      'Удерживайте для записи видео. Нажмите для переключения в голосовой режим.';

  @override
  String get recordHoldForVoiceOnly => 'Удерживайте для записи звука.';

  @override
  String get recordHoldForRoundOnly => 'Удерживайте для записи видео.';

  @override
  String get recordSwitchCamera => 'Сменить камеру';

  @override
  String get recordFlashOn => 'Включить вспышку';

  @override
  String get recordFlashOff => 'Выключить вспышку';

  @override
  String get recordDelete => 'Удалить';

  @override
  String get recordTrimStart => 'Начало записи';

  @override
  String get recordTrimEnd => 'Конец записи';

  @override
  String get recordPlay => 'Прослушать запись';

  @override
  String get recordSlideToLock => 'Проведите вверх, чтобы зафиксировать запись';

  @override
  String get recordPauseHint =>
      'Нажмите на паузу, чтобы обрезать или прослушать';

  @override
  String get recordViewOnce => 'Одноразовое';

  @override
  String get recordViewOnceHint =>
      'Нажмите, чтобы сделать сообщение одноразовым.';

  @override
  String get recordViewOnceVoiceOn =>
      'Получатель сможет прослушать его только один раз.';

  @override
  String get recordViewOnceRoundOn =>
      'Получатель сможет воспроизвести его только один раз.';

  @override
  String get recordDiscardVoiceTitle => 'Удалить голосовое сообщение';

  @override
  String get recordDiscardVoiceText =>
      'Остановить запись и удалить голосовое сообщение?';

  @override
  String get recordDiscardVoiceTakeText =>
      'Удалить записанное голосовое сообщение?';

  @override
  String get recordDiscardRoundTitle => 'Удалить видеосообщение';

  @override
  String get recordDiscardRoundText =>
      'Остановить запись и удалить видеосообщение?';

  @override
  String get recordDiscardRoundTakeText => 'Удалить записанное видеосообщение?';

  @override
  String get recordDiscard => 'Удалить';

  @override
  String get recordGoOn => 'Продолжить';

  @override
  String get recordStopTitle => 'Остановить запись';

  @override
  String get recordStopText =>
      'Запись останется в этом чате до вашего возвращения.';

  @override
  String get recordStop => 'Остановить';

  @override
  String get recordTrimTitle => 'Обрезать до выбранного фрагмента?';

  @override
  String get recordTrimText =>
      'Звук за пределами фрагмента будет удалён, и запись сразу продолжится.';

  @override
  String get recordTrimConfirm => 'ОК';

  @override
  String get recordListening => 'Слушаю…';

  @override
  String get recordNoWords => 'Текст не распознан';

  @override
  String get recordSendAsText => 'Отправить текстом';

  @override
  String recordSpeechDownloading(int received, int total) {
    return 'Загрузка модели речи… $received / $total МБ';
  }

  @override
  String recordSpeechDownloadingShare(int percent) {
    return 'Загрузка модели речи… $percent%';
  }

  @override
  String recordSpeechModelMissing(String language) {
    return 'Этого языка ещё нет на устройстве: $language';
  }

  @override
  String get recordSpeechModelMissingUnnamed =>
      'Этого языка ещё нет на устройстве';

  @override
  String recordSpeechDownload(String language) {
    return 'Скачать: $language';
  }

  @override
  String get recordSpeechDownloadUnnamed => 'Скачать';

  @override
  String get recordSpeechLastWords => 'Дописываем последние слова…';

  @override
  String get recordSpeechSkip => 'Пропустить';

  @override
  String recordSpeechLanguage(String language) {
    return 'Язык: $language';
  }

  @override
  String get recordSpeechLanguageUnnamed => 'Язык определяется';

  @override
  String get recordSpeechDetecting => 'Определение…';

  @override
  String get recordSpeechDetectLanguage => 'Определять автоматически';

  @override
  String get recordSpeechSettings => 'Настройки речи';

  @override
  String get recordSpeechSend => 'Отправить';

  @override
  String get recordSpeechFailed => 'Не удалось записать слова';

  @override
  String get recordSpeechDownloadFailed => 'Не удалось скачать модель речи';

  @override
  String recordSpeechNoModel(String language) {
    return 'Чтобы видеть слова, скачайте язык: $language';
  }

  @override
  String get recordSpeechNoModelUnnamed => 'Чтобы видеть слова, скачайте язык';

  @override
  String get recordSpeechLanguageUnknown => 'Не удалось определить язык';

  @override
  String recordSpeechNotSupported(String language) {
    return 'Этот язык пока не записывается: $language';
  }

  @override
  String get recordSpeechNotSupportedUnnamed =>
      'Этот язык пока не записывается';

  @override
  String get recordSpeechTooLong =>
      'Запись слишком длинная, чтобы записать слова';

  @override
  String get recordSpeechTextTooLong => 'Текст не помещается в одно сообщение.';

  @override
  String get playerYou => 'Вы';

  @override
  String get playerVoiceKind => 'Голосовое сообщение';

  @override
  String get playerRoundKind => 'Видеосообщение';

  @override
  String get playerUnknownTitle => 'Неизвестный трек';

  @override
  String get playerUnknownPerformer => 'Неизвестный исполнитель';

  @override
  String get playerNormalSpeed =>
      'Звук будет проигрываться с обычной скоростью.';

  @override
  String get playerDoubleSpeed =>
      'Звук будет проигрываться в два раза быстрее.';

  @override
  String playerSpeed(String speed) {
    return 'Звук будет проигрываться со скоростью ${speed}x.';
  }

  @override
  String get playerHoldForSpeeds =>
      'Удерживайте для более точного выбора скорости.';

  @override
  String get playerControlPlay => 'Воспроизвести';

  @override
  String get playerControlPause => 'Пауза';

  @override
  String get playerControlRetry => 'Повторить попытку';

  @override
  String get playerControlClose => 'Закрыть плеер';

  @override
  String get playerControlPrevious => 'Предыдущий';

  @override
  String get playerControlNext => 'Следующий';

  @override
  String get playerControlOpen => 'Открыть то, что играет';

  @override
  String get playerControlPosition => 'Позиция';

  @override
  String get playerControlVolume => 'Громкость';

  @override
  String get playerControlMute => 'Выключить звук';

  @override
  String get playerControlUnmute => 'Включить звук';

  @override
  String get playerControlRepeatOff => 'Повтор: выключен';

  @override
  String get playerControlRepeatAll => 'Повтор: все';

  @override
  String get playerControlRepeatOne => 'Повтор: один';

  @override
  String get playerControlOrder => 'Порядок';

  @override
  String get playerControlReversed => 'Обратный порядок';

  @override
  String get playerControlShuffled => 'Случайный порядок';

  @override
  String get playerControlSpeedSlider => 'Скорость';

  @override
  String playerControlSpeedButton(String speed) {
    return 'Скорость: ${speed}x';
  }

  @override
  String get playerControlSpeedSlow => 'Медленно';

  @override
  String get playerControlSpeedNormal => 'Обычная';

  @override
  String get playerControlSpeedMedium => 'Средняя';

  @override
  String get playerControlSpeedFast => 'Быстро';

  @override
  String get playerControlSpeedVeryFast => 'Очень быстро';

  @override
  String get playerControlSpeedSuperFast => 'Сверхбыстро';

  @override
  String playerSentToday(String time) {
    return 'в $time';
  }

  @override
  String playerSentYesterday(String time) {
    return 'вчера в $time';
  }

  @override
  String playerSentOnDay(String day, String month, String time) {
    return '$day $month в $time';
  }

  @override
  String playerSentOnDate(String day, String month, String year, String time) {
    return '$day $month $year в $time';
  }

  @override
  String get fullPlayerTitle => 'Музыка';

  @override
  String get fullPlayerBack => 'Назад';

  @override
  String get fullPlayerSearch => 'Поиск';

  @override
  String get fullPlayerSearchHint => 'Поиск';

  @override
  String get fullPlayerClearSearch => 'Очистить';

  @override
  String get fullPlayerNothingFound => 'Музыка не найдена';

  @override
  String get fullPlayerListFailed => 'Не удалось загрузить ещё';

  @override
  String get fullPlayerRetryList => 'Повторить';

  @override
  String get fullPlayerMore => 'Ещё';

  @override
  String get fullPlayerForward => 'Переслать';

  @override
  String get fullPlayerShare => 'Поделиться';

  @override
  String get fullPlayerSave => 'Сохранить в музыку';

  @override
  String get fullPlayerShowInChat => 'Показать в чате';

  @override
  String get fullPlayerCast => 'Воспроизвести на другом устройстве';

  @override
  String get fullPlayerShowCover => 'Показать обложку';

  @override
  String get fullPlayerCloseCover => 'Закрыть обложку';

  @override
  String fullPlayerNothingFoundFor(String query) {
    return 'Нет музыки по запросу «$query».';
  }

  @override
  String fullPlayerCastingTo(String device) {
    return 'Играет на $device';
  }

  @override
  String get viewOnceVoiceHint =>
      'Это голосовое сообщение можно прослушать только один раз.';

  @override
  String get viewOnceRoundHint =>
      'Это видеосообщение можно посмотреть только один раз.';

  @override
  String viewOnceSentVoiceHint(String name) {
    return 'Сообщение исчезнет, как только $name его прослушает.';
  }

  @override
  String viewOnceSentRoundHint(String name) {
    return 'Видеосообщение исчезнет, как только $name его посмотрит.';
  }

  @override
  String get viewOnceClose => 'Закрыть';

  @override
  String get viewOnceCloseAndDelete => 'Удалить и закрыть';

  @override
  String get viewOnceCloseVoiceTitle => 'Закрыть голосовое сообщение';

  @override
  String get viewOnceCloseVoiceText =>
      'Прекратить прослушивание и удалить сообщение?';

  @override
  String get viewOnceCloseRoundTitle => 'Закрыть видеосообщение';

  @override
  String get viewOnceCloseRoundText =>
      'Прекратить просмотр и удалить видеосообщение?';

  @override
  String get viewOnceGoOn => 'Продолжить';

  @override
  String get viewOnceDelete => 'Удалить';

  @override
  String get viewOnceSoundOff => 'Сначала включите звук.';

  @override
  String get viewOnceScreenRecorded =>
      'Это сообщение нельзя воспроизвести во время записи экрана.';

  @override
  String viewOnceVoiceElsewhere(String name) {
    return 'Одноразовое голосовое сообщение. Отправитель: $name. Откройте его на телефоне.';
  }

  @override
  String viewOnceRoundElsewhere(String name) {
    return 'Одноразовое видеосообщение. Отправитель: $name. Откройте его на телефоне.';
  }

  @override
  String get spentPhoto => 'Истёкшая фотография';

  @override
  String get spentVideo => 'Истёкшее видео';

  @override
  String get spentVoice => 'Истёкшее голосовое сообщение';

  @override
  String get spentRound => 'Истёкшее видеосообщение';

  @override
  String get soundRefusedCall => 'Во время звонка воспроизведение недоступно.';

  @override
  String get soundRefusedMicrophone =>
      'Во время записи воспроизведение недоступно.';

  @override
  String get soundRefusedFailed =>
      'Не удалось начать воспроизведение. Попробуйте ещё раз.';

  @override
  String get soundRefusedUnplayable => 'Этот файл нельзя воспроизвести.';

  @override
  String get soundRefusedMissing => 'Эта запись больше недоступна.';

  @override
  String get soundRefusedElsewhere =>
      'Откройте это сообщение на телефоне, чтобы воспроизвести его.';

  @override
  String get recordRefusedMicrophone =>
      'Нет доступа к микрофону. Разрешите его в настройках.';

  @override
  String get recordRefusedCamera =>
      'Нет доступа к камере и микрофону. Разрешите его в настройках.';

  @override
  String get recordRefusedCall => 'Во время звонка запись недоступна.';

  @override
  String get recordRefusedTaken => 'Микрофон уже занят другой записью.';

  @override
  String get recordRefusedFailed =>
      'Не удалось начать запись. Попробуйте ещё раз.';

  @override
  String get soundPickerTitle => 'Звук уведомлений';

  @override
  String get soundPickerBack => 'Назад';

  @override
  String get soundPickerClose => 'Закрыть';

  @override
  String get soundPickerSave => 'Сохранить';

  @override
  String get soundPickerCancel => 'Отмена';

  @override
  String get soundPickerChoose => 'Выберите звук';

  @override
  String get soundPickerOwnTones => 'Ваши звуки';

  @override
  String get soundPickerAppTones => 'Звуки приложения';

  @override
  String get soundPickerSystemTones => 'Системные звуки';

  @override
  String get soundPickerNone => 'Без звука';

  @override
  String get soundPickerStandard => 'По умолчанию';

  @override
  String get soundPickerUpload => 'Загрузить звук';

  @override
  String get soundPickerUploadHint =>
      'Удерживайте короткое голосовое сообщение или файл MP3 в чате и выберите «Сохранить для уведомлений». Звук появится здесь.';

  @override
  String get soundPickerSaveHint =>
      'Нажмите правой кнопкой на короткое голосовое сообщение или файл MP3 в чате и выберите «Сохранить для уведомлений». Звук появится здесь.';

  @override
  String get soundPickerVolume => 'Громкость';

  @override
  String get soundPickerListFailed => 'Не удалось загрузить ваши звуки';

  @override
  String get soundPickerRetryList => 'Повторить';

  @override
  String get soundPickerDelete => 'Удалить';

  @override
  String get soundPickerShare => 'Поделиться';

  @override
  String get soundPickerWrongType =>
      'Этот файл не подходит. Выберите файл MP3.';

  @override
  String get soundPickerAddFailed =>
      'Не удалось добавить звук. Попробуйте ещё раз.';

  @override
  String get soundPickerRemoveFailed =>
      'Не удалось удалить звук. Попробуйте ещё раз.';

  @override
  String get soundPickerSaved => 'Звук добавлен';

  @override
  String get soundPickerSavedHint =>
      'Его можно выбрать в настройках уведомлений.';

  @override
  String soundPickerSelected(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get soundPickerDeleteOneTitle => 'Удалить звук';

  @override
  String soundPickerDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Удалить $count звука',
      many: 'Удалить $count звуков',
      few: 'Удалить $count звука',
      one: 'Удалить $count звук',
    );
    return '$_temp0';
  }

  @override
  String soundPickerDeleteText(String name) {
    return 'Удалить звук «$name»?';
  }

  @override
  String get soundPickerDeleteTexts => 'Удалить эти звуки уведомлений?';

  @override
  String soundPickerTooLarge(int kilobytes) {
    return 'Файл слишком большой. Он должен быть меньше $kilobytes КБ.';
  }

  @override
  String soundPickerTooLong(int seconds) {
    return 'Звук слишком длинный. Он должен быть короче $seconds секунд.';
  }

  @override
  String soundPickerTooMany(int count) {
    return 'У вас уже $count звуков. Сначала удалите один.';
  }

  @override
  String get labServerPushes => 'Сервер меняет этот чат';

  @override
  String labServerRights(String rights) {
    String _temp0 = intl.Intl.selectLogic(rights, {
      'member': 'Разрешить мне здесь всё',
      'readOnly': 'Оставить мне только чтение',
      'banned': 'Запретить мне медиа и стикеры',
      'slowMode': 'Включить медленный режим',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get labServerRemove => 'Исключить меня из этого чата';

  @override
  String get nowPlayingChannel => 'Воспроизведение';

  @override
  String get nowPlayingStop => 'Остановить';

  @override
  String get nowPlayingBack => 'Назад';

  @override
  String get nowPlayingForward => 'Вперёд';

  @override
  String get nowPlayingRepeat => 'Повтор';

  @override
  String get veiledPhoto => 'Исчезающая фотография';

  @override
  String get veiledVideo => 'Исчезающее видео';

  @override
  String get veiledVoice => 'Одноразовое голосовое сообщение';

  @override
  String get veiledRound => 'Одноразовое видеосообщение';

  @override
  String veiledSeconds(int seconds) {
    return '$seconds с';
  }

  @override
  String get viewOncePhotoHint =>
      'Эту фотографию можно посмотреть только один раз.';

  @override
  String get viewOnceVideoHint => 'Это видео можно посмотреть только один раз.';

  @override
  String viewOnceSentPhotoHint(String name) {
    return 'Фотография исчезнет, как только $name её посмотрит.';
  }

  @override
  String viewOnceSentVideoHint(String name) {
    return 'Видео исчезнет, как только $name его посмотрит.';
  }

  @override
  String viewOncePhotoElsewhere(String name) {
    return 'Исчезающая фотография. Отправитель: $name. Откройте её на телефоне.';
  }

  @override
  String viewOnceVideoElsewhere(String name) {
    return 'Исчезающее видео. Отправитель: $name. Откройте его на телефоне.';
  }

  @override
  String get attachTimerAbout =>
      'Выберите, через какое время после открытия медиафайл исчезнет.';

  @override
  String get attachTimerOnce => 'Один просмотр';

  @override
  String attachTimerSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds секунды',
      many: '$seconds секунд',
      few: '$seconds секунды',
      one: '$seconds секунда',
    );
    return '$_temp0';
  }

  @override
  String get attachTimerNever => 'Не удалять';

  @override
  String get attachTimerCustom => 'Своё время…';

  @override
  String attachTimerCustomSeconds(int seconds) {
    return 'Своё время ($seconds с)';
  }

  @override
  String get attachTimerPhotoOnce => 'Фотография исчезнет после просмотра.';

  @override
  String get attachTimerVideoOnce => 'Видео исчезнет после просмотра.';

  @override
  String attachTimerPhotoSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Фотография исчезнет через $seconds секунды после открытия.',
      many: 'Фотография исчезнет через $seconds секунд после открытия.',
      few: 'Фотография исчезнет через $seconds секунды после открытия.',
      one: 'Фотография исчезнет через $seconds секунду после открытия.',
    );
    return '$_temp0';
  }

  @override
  String attachTimerVideoSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Видео исчезнет через $seconds секунды после открытия.',
      many: 'Видео исчезнет через $seconds секунд после открытия.',
      few: 'Видео исчезнет через $seconds секунды после открытия.',
      one: 'Видео исчезнет через $seconds секунду после открытия.',
    );
    return '$_temp0';
  }

  @override
  String get attachTimerPhotoKept => 'Фотография не будет удалена.';

  @override
  String get attachTimerVideoKept => 'Видео не будет удалено.';

  @override
  String get settingsSpeechSection => 'Речь';

  @override
  String get settingsSpeechDetail => 'Языки, загрузки и конфиденциальность';

  @override
  String get speechTitle => 'Речь в текст';

  @override
  String get speechLearnMore => 'Подробнее';

  @override
  String get speechPrivateTitle => 'Речь остаётся на этом устройстве';

  @override
  String get speechPrivateText =>
      'Слова записываются здесь и никуда не отправляются.';

  @override
  String get speechServerTitle => 'Записи может слушать сервер';

  @override
  String get speechServerText => 'Это зависит от выбора ниже.';

  @override
  String get speechLiveText => 'Текст во время записи';

  @override
  String get speechLiveTextHint =>
      'Слова появляются, пока вы говорите. Их можно отправить вместо записи.';

  @override
  String get speechLanguagesTitle => 'Языки';

  @override
  String get speechLanguagesHint =>
      'У некоторых языков общий файл: они загружаются и удаляются вместе.';

  @override
  String get speechDetectLanguage => 'Определять автоматически';

  @override
  String get speechDetectLanguageHint =>
      'Коснитесь языка, чтобы использовать только выбранные.';

  @override
  String get speechWaiting => 'Ожидание…';

  @override
  String get speechUnpacking => 'Подготовка…';

  @override
  String get speechReady => 'На устройстве';

  @override
  String get speechDownload => 'Загрузить';

  @override
  String get speechPause => 'Приостановить';

  @override
  String get speechResume => 'Продолжить';

  @override
  String get speechUpdate => 'Обновить';

  @override
  String get speechRetry => 'Повторить';

  @override
  String get speechMore => 'Ещё';

  @override
  String get speechVariants => 'Как записывать';

  @override
  String get speechLooking => 'Поиск языков…';

  @override
  String get speechListFailed => 'Не удалось загрузить список языков';

  @override
  String get speechUnavailable =>
      'Это устройство не умеет переводить речь в текст.';

  @override
  String get speechDelete => 'Удалить';

  @override
  String get speechDeleteAll => 'Удалить все языки';

  @override
  String get speechDeleteAllTitle => 'Удалить все языки?';

  @override
  String get speechCancel => 'Отмена';

  @override
  String get speechPlaceTitle => 'Текст голосовых сообщений';

  @override
  String get speechOnDevice => 'На этом устройстве';

  @override
  String get speechOnServer => 'На сервере';

  @override
  String get speechPlaceHint =>
      'Записи из секретных чатов для этого на сервер не отправляются.';

  @override
  String get speechPrivacyTitle => 'Ваш голос остаётся у вас';

  @override
  String get speechPrivacyServerTitle => 'Куда попадает ваш голос';

  @override
  String get speechPrivacyDone => 'Понятно';

  @override
  String get speechPointDeviceTitle => 'Распознаётся на устройстве';

  @override
  String get speechPointDeviceText =>
      'Устройство само слушает и записывает слова. Ни звук, ни текст для этого никуда не отправляются.';

  @override
  String get speechPointServerTitle => 'Записи может слушать сервер';

  @override
  String get speechPointServerText =>
      'Если выбран сервер или устройство не справляется, голосовое сообщение отправляется на сервер, чтобы получить текст. Секретных чатов это не касается.';

  @override
  String get speechPointPublicModelsTitle => 'Языки загружаются с Hugging Face';

  @override
  String get speechPointPublicModelsText =>
      'Язык — это файл из открытой библиотеки этого сайта. Сайт видит ваш сетевой адрес и то, какой файл вы загружаете, но не то, что вы говорите.';

  @override
  String get speechPointHostModelsTitle => 'Языки загружаются с нашего сервера';

  @override
  String get speechPointHostModelsText =>
      'Сервер видит ваш сетевой адрес и то, какой язык вы загружаете, но не то, что вы говорите.';

  @override
  String get speechPointChoiceTitle => 'Только нужное';

  @override
  String get speechPointChoiceText =>
      'Языки хранятся, пока вы их не удалите, и любой можно загрузить снова.';

  @override
  String speechDownloading(String received, String total) {
    return '$received из $total';
  }

  @override
  String speechPaused(String received, String total) {
    return 'Пауза, $received из $total';
  }

  @override
  String speechOutdated(String size) {
    return 'Есть обновление, $size';
  }

  @override
  String speechFailed(String size) {
    return 'Не загрузилось, $size';
  }

  @override
  String speechLanguageReady(String language) {
    return 'Язык готов: $language';
  }

  @override
  String speechDeleteTitle(String language) {
    return 'Удалить $language?';
  }

  @override
  String get speechDeleteText => 'Его можно загрузить снова в любое время.';

  @override
  String speechDeleteTextOthers(String others) {
    return 'У нескольких языков один файл. Вместе с этим будут удалены: $others.';
  }

  @override
  String speechDeleteAllText(String languages) {
    return 'Будут удалены: $languages.';
  }

  @override
  String speechNamesMore(String names, int more) {
    return '$names и ещё $more';
  }

  @override
  String speechVariantName(String tag) {
    String _temp0 = intl.Intl.selectLogic(tag, {
      'no_Bokmal': 'букмол',
      'no_Nynorsk': 'нюнорск',
      'sr': 'кириллица',
      'sr_Latn': 'латиница',
      'hi_Deva': 'деванагари',
      'mr_Deva': 'деванагари',
      'zh_Hans': 'упрощённое письмо',
      'zh_Hant': 'традиционное письмо',
      'ja_Hira': 'хирагана',
      'ja_Kana': 'катакана',
      'ar': 'литературный',
      'ar_EG': 'египетский',
      'ar_Levantine': 'левантийский',
      'ar_Gulf': 'диалект Залива',
      'ar_IQ': 'иракский',
      'ar_MA': 'марокканский',
      'ar_DZ': 'алжирский',
      'ar_TN': 'тунисский',
      'ar_LY': 'ливийский',
      'ar_SD': 'суданский',
      'ar_YE': 'йеменский',
      'ar_MR': 'мавританский',
      'ku_Kurmanji': 'курманджи',
      'ku_Sorani': 'сорани',
      'uz_Latn': 'латиница',
      'uz_Latin_Russian': 'латиница, русские слова кириллицей',
      'uz_Cyrl': 'кириллица',
      'other': '',
    });
    return '$_temp0';
  }
}
