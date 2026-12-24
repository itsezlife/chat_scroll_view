import 'package:chat_scroll_view_example/src/common/utils/russian_plural.dart';
import 'package:chrome_foundation/chrome_foundation.dart';

/// The demo's language for every string the chrome packages draw: Russian.
///
/// The packages ship no translation, so the host supplies the whole set. A
/// real app fills this from its localisation; the demo keeps one literal.
final ChromeStrings demoChromeStrings = ChromeStrings(
  panel: PanelStrings(
    tabLabel: (id) => switch (id) {
      'emoji' => 'Эмодзи',
      'stickers' => 'Стикеры',
      'gif' => 'GIF',
      _ => id,
    },
    categoryTitle: (id) => switch (id) {
      'people' => 'Смайлики и люди',
      'nature' => 'Животные и природа',
      'food' => 'Еда и напитки',
      'travel' => 'Путешествия и места',
      'activity' => 'Активности',
      'objects' => 'Предметы',
      'symbols' => 'Символы',
      _ => id,
    },
    recentlyUsedTitle: 'Недавние',
    favouriteStickersTitle: 'Избранные',
    searchResultsTitle: 'Результат поиска',
    searchHint: 'Поиск',
    searchEmpty: 'Эмодзи не найдены',
    clearRecentsTitle: 'Очистить недавние эмодзи',
    clearRecentsMessage: 'Вы хотите очистить все недавние эмодзи?',
    clearAction: 'Очистить',
    cancelAction: 'Отмена',
    copyAction: 'Копировать',
    removeRecentAction: 'Удалить из недавних',
    clearRecentAction: 'Очистить недавние',
    colorAllTitle: 'Выберите тон кожи по умолчанию',
    gifsEmpty: 'GIF не найдены',
    stickersEmpty: 'Стикеров пока нет',
    gifsFailed: 'Не удалось загрузить GIF',
    retryAction: 'Повторить',
    clearRecentStickersTitle: 'Очистить недавние стикеры',
    clearRecentStickersMessage: 'Вы хотите очистить все недавние стикеры?',
    sendStickerAction: 'Отправить стикер',
    sendEmojiAction: 'Отправить эмодзи',
    sendGifAction: 'Отправить GIF',
    sendWithoutSoundAction: 'Отправить без звука',
    addToFavouritesAction: 'Добавить в избранное',
    removeFromFavouritesAction: 'Удалить из избранного',
    viewPackAction: 'Показать набор',
    deleteFromRecentAction: 'Удалить из недавних',
    copyEmojiAction: 'Копировать эмодзи',
    saveGifAction: 'Сохранить в GIF',
    deleteGifAction: 'Удалить',
    removePackAction: 'Удалить набор',
    unavailableTab: (label) => '$label, недоступно',
  ),
  composer: ComposerStrings(
    messageHint: 'Сообщение',
    sendAction: 'Отправить',
    confirmEditAction: 'Сохранить изменения',
    recordVoiceAction: 'Записать голосовое сообщение',
    attachAction: 'Прикрепить',
    showPanelAction: 'Показать панель эмодзи',
    showKeyboardAction: 'Показать клавиатуру',
    dismissHeaderAction: 'Отмена',
    pastePlainAction: 'Вставить без форматирования',
    replyTo: (name) => 'Ответ для $name',
    editingMessage: 'Редактирование сообщения',
    unavailableAction: (label) => '$label, недоступно',
    slowModeStarted: (countdown) =>
        'Медленный режим: отправить снова можно через $countdown',
    slowModeEnded: 'Можно отправить сообщение',
    draftOptions: const DraftOptionsStrings(
      linkTitle: 'Предпросмотр ссылки',
      linkSubtitle: 'Вы можете настроить ссылку',
      moveUp: 'Переместить вверх',
      moveDown: 'Переместить вниз',
      enlargePhoto: 'Увеличить фото',
      shrinkPhoto: 'Уменьшить фото',
      enlargeVideo: 'Увеличить видео',
      shrinkVideo: 'Уменьшить видео',
      applyChanges: 'Применить изменения',
      doNotPreview: 'Не показывать превью',
      removePreview: 'Убрать превью',
      chooseLinkHint: 'Нажмите на ссылку, чтобы выбрать',
      save: 'Сохранить',
      cancel: 'Отмена',
      dismiss: 'Закрыть',
      loadingPreview: 'Загрузка превью',
      previewLoaded: 'Превью загружено',
    ),
  ),
  formatting: FormattingStrings(
    quoteAction: 'Цитата',
    spoilerAction: 'Спойлер',
    boldAction: 'Жирный',
    italicAction: 'Курсив',
    monoAction: 'Моноширинный',
    strikethroughAction: 'Зачёркнутый',
    underlineAction: 'Подчёркнутый',
    createLinkAction: 'Создать ссылку',
    editLinkAction: 'Изменить ссылку',
    removeLinkAction: 'Удалить ссылку',
    codeBlockAction: 'Блок кода',
    headingAction: (level) => 'Заголовок $level',
    horizontalRuleAction: 'Разделитель',
    bulletListAction: 'Маркированный список',
    numberedListAction: 'Нумерованный список',
    clearFormattingAction: 'Очистить форматирование',
    moreAction: 'Ещё',
    backAction: 'Назад',
    bulletListItem: 'Пункт маркированного списка',
    numberedListItem: (number) => 'Пункт нумерованного списка $number',
  ),
  editMenu: const EditMenuStrings(
    undoAction: 'Отменить',
    redoAction: 'Повторить',
    cutAction: 'Вырезать',
    copyAction: 'Копировать',
    pasteAction: 'Вставить',
    deleteAction: 'Удалить',
    selectAllAction: 'Выделить всё',
    formattingMenu: 'Форматирование',
    boldAction: 'Жирный',
    italicAction: 'Курсив',
    underlineAction: 'Подчёркнутый',
    strikethroughAction: 'Зачёркнутый',
    quoteAction: 'Цитата',
    monospaceAction: 'Моноширинный',
    spoilerAction: 'Спойлер',
    createLinkAction: 'Создать ссылку',
    editLinkAction: 'Изменить ссылку',
    clearFormattingAction: 'Очистить форматирование',
    pastePlainAction: 'Вставить без форматирования',
    codeBlockAction: 'Блок кода',
    removeLinkAction: 'Удалить ссылку',
    bulletListAction: 'Маркированный список',
    numberedListAction: 'Нумерованный список',
    spellingMenu: 'Проверка орфографии',
    addToDictionaryAction: 'Добавить в словарь',
    ignoreWordAction: 'Пропустить слово',
    removeFromDictionaryAction: 'Удалить из словаря',
  ),
  packSheet: PackSheetStrings(
    addStickers: (n) =>
        'Добавить $n ${RussianPlural.wordOf(n, 'стикер', 'стикера', 'стикеров')}',
    removeStickers: (n) =>
        'Удалить $n ${RussianPlural.wordOf(n, 'стикер', 'стикера', 'стикеров')}',
    addMasks: (n) =>
        'Добавить $n ${RussianPlural.wordOf(n, 'маску', 'маски', 'масок')}',
    removeMasks: (n) =>
        'Удалить $n ${RussianPlural.wordOf(n, 'маску', 'маски', 'масок')}',
    addEmoji: (n) => 'Добавить $n эмодзи',
    removeEmoji: (n) => 'Удалить $n эмодзи',
    addEmojiPacks: (n) =>
        'Добавить $n ${RussianPlural.wordOf(n, 'набор', 'набора', 'наборов')} эмодзи',
    removeEmojiPacks: (n) =>
        'Удалить $n ${RussianPlural.wordOf(n, 'набор', 'набора', 'наборов')} эмодзи',
    emojiCount: (n) => '$n эмодзи',
    addPackAction: 'Добавить',
    removePackAction: 'Удалить',
    addStickersLabel: 'Добавить стикеры',
    addEmojiLabel: 'Добавить эмодзи',
    removeStickersLabel: 'Удалить стикеры',
    removeEmojiLabel: 'Удалить эмодзи',
    closeAction: 'Закрыть',
    shareAction: 'Поделиться',
    copyLinkAction: 'Копировать ссылку',
    moreOptionsLabel: 'Другие действия',
    linkCopied: 'Ссылка скопирована в буфер обмена',
    stickersNotFound: 'Стикеры не найдены',
    emojiNotFound: 'Набор эмодзи не найден.',
    stickersAdded: 'Стикеры добавлены.',
    stickersAddedInfo: (title) => 'Набор «$title» добавлен в ваши стикеры.',
    masksAdded: 'Маски добавлены.',
    masksAddedInfo: (title) => 'Набор «$title» добавлен в ваши маски.',
    emojiAdded: 'Эмодзи добавлены.',
    emojiAddedInfo: (title) => 'Набор «$title» добавлен в ваши эмодзи.',
    emojiPacksAddedInfo: (n) => 'Добавлено наборов эмодзи: $n.',
    stickersRemoved: 'Стикеры удалены.',
    stickersRemovedInfo: (title) =>
        'Набора «$title» больше нет в ваших стикерах.',
    masksRemoved: 'Маски удалены.',
    masksRemovedInfo: (title) => 'Набора «$title» больше нет в ваших масках.',
    emojiRemoved: 'Эмодзи удалены.',
    emojiRemovedInfo: (title) => 'Набора «$title» больше нет в ваших эмодзи.',
    emojiPacksRemovedInfo: (n) => 'Удалено наборов эмодзи: $n.',
    stickersArchived: 'Стикеры в архиве.',
    stickersArchivedInfo: (title) => 'Набор «$title» перемещён в архив.',
    masksArchived: 'Маски в архиве.',
    masksArchivedInfo: (title) => 'Набор «$title» перемещён в архив.',
    emojiArchived: 'Эмодзи в архиве.',
    emojiArchivedInfo: (title) => 'Набор «$title» перемещён в архив.',
    undoAction: 'Отменить',
  ),
  bulletin: const BulletinStrings(
    undoAction: 'Отменить',
    dismissAction: 'Закрыть',
  ),
  attach: AttachStrings(
    discardSelectionTitle: 'Отменить выбор?',
    libraryHighQuality: 'HD',
    libraryEdited: 'изменено',
    discardSelectionMessage: 'Закрыть меню вложений?',
    discardSelectionConfirm: 'Отменить',
    discardSelectionKeep: 'Назад',
    cancelSelectionTitle: 'Отменить выбор?',
    cancelSelectionConfirm: 'Да',
    cancelSelectionKeep: 'Нет',
    galleryTab: 'Галерея',
    filesTab: 'Файл',
    permissionNeeded: 'Нужен доступ',
    captionPlaceholder: 'Добавить подпись…',
    sendAction: 'Отправить',
    moreOptions: 'Ещё',
    sendSilently: 'Отправить без звука',
    schedule: 'Отложить',
    sendWhenOnline: 'Отправить, когда будет в сети',
    captionAbove: 'Подпись сверху',
    captionBelow: 'Подпись снизу',
    openExternal: 'Открыть во внешнем приложении',
    sendAsFile: 'Отправить как файл',
    sendAsFiles: 'Отправить как файлы',
    sendWithoutGrouping: 'Отправить без группировки',
    enableSpoiler: 'Скрыть под спойлер',
    disableSpoiler: 'Убрать спойлер',
    highQuality: 'Отправить в высоком качестве',
    standardQuality: 'Отправить в стандартном качестве',
    sendInHd: 'Отправить в HD',
    libraryPhoto: 'Фото',
    libraryVideo: 'Видео',
    libraryOpen: 'Открыть',
    librarySelect: 'Выбрать',
    libraryGif: 'GIF',
    libraryNoAccess: 'Разрешите доступ к фото и видео',
    libraryAllowAccess: 'Разрешить',
    libraryEmpty: 'Нет фото и видео',
    chooseFromGallery: 'Выбрать из галереи',
    chooseFromFiles: 'Выбрать из файлов',
    recentFiles: 'Недавние файлы',
    sendPhoto: 'Отправить фото',
    sendVideo: 'Отправить видео',
    sendFile: 'Отправить файл',
    sendGif: 'Отправить GIF',
    replacePhoto: 'Заменить на фото',
    replaceVideo: 'Заменить на видео',
    replaceFile: 'Заменить на файл',
    replaceGif: 'Заменить на GIF',
    groupItems: 'Группировать',
    sendAsDocuments: 'Отправить как документы',
    remember: 'Запомнить',
    addItems: 'Добавить',
    cancelAction: 'Отмена',
    deleteItem: 'Удалить',
    replaceItem: 'Заменить',
    editItem: 'Изменить',
    setTimer: 'Таймер удаления',
    sendAsMedia: 'Отправить как медиа',
    groupAll: 'Группировать все',
    ungroupAll: 'Разгруппировать все',
    box: const AttachBoxStrings(
      sendAsDocument: 'Отправить как документ',
      renameFile: 'Переименовать',
      renameTitle: 'Переименовать файл',
      editCaption: 'Изменить подпись',
      save: 'Сохранить',
      editHint: 'Нажмите на фото, чтобы изменить его.',
      oneFile: 'В сообщение можно вставить только один файл.',
    ),
    drop: AttachDropStrings(
      imagesHere: 'Перетащите сюда изображения',
      photosHere: 'Перетащите сюда фото',
      mediaHere: 'Перетащите сюда фото и видео',
      filesHere: 'Перетащите сюда файлы',
      folderHere: 'Перетащите сюда папку',
      toSendUncompressed: 'чтобы отправить их без сжатия',
      toSendQuick: 'для быстрой отправки',
      toSendAsMedia: 'чтобы отправить их как медиа',
      toSendAsFiles: 'чтобы отправить их как документы',
      toSendFolderFiles: 'чтобы отправить все её файлы',
      filesHereToSend: 'Перетащите файлы сюда для отправки',
      quickly: 'быстрым способом',
      uncompressed: 'без сжатия',
      addItems: (n) => n == 1 ? 'Добавить файл' : 'Добавить файлы',
    ),
    photosSelected: (n) => 'Выбрано фото: $n',
    filesSelected: (n) => 'Выбрано файлов: $n',
    sendPhotos: (n) => 'Отправить $n фото',
    sendVideos: (n) => 'Отправить $n видео',
    sendFiles: (n) => 'Отправить $n файлов',
    albumAllMedia: 'Галерея',
    albumAllPhotos: 'Все фото',
    albumAllVideos: 'Все видео',
    albumCamera: 'Камера',
    albumFavourites: 'Избранное',
    libraryDeniedTitle: 'Доступ к медиа',
    libraryOpenSettings: 'Открыть настройки',
    libraryCamera: 'Камера',
    libraryRestricted: 'Доступ к медиатеке ограничен',
    libraryLimited: 'Вы открыли доступ только к части фото и видео',
    libraryManage: 'Управлять',
    librarySelectMore: 'Выбрать ещё фото',
    libraryChangeSettings: 'Изменить настройки',
    libraryPartial: 'Доступны только выбранные фото и видео',
    libraryCameraDenied: 'Разрешите доступ к камере',
    libraryMonth: (date) => '${_months[date.month - 1]} ${date.year}',
    mediaNotAllowed: 'Отправка медиа здесь запрещена',
    captureClose: 'Закрыть',
    captureShutter: 'Снять',
    captureSwitchCamera: 'Сменить камеру',
    captureFlash: 'Вспышка',
    captureVideoNotAllowed: 'Здесь нельзя отправлять видео',
    captureVideoMode: 'Видео',
    capturePhotoMode: 'Фото',
    captureMicrophoneDenied:
        'Чтобы снимать видео, разрешите доступ к микрофону в настройках',
    capturedPhotos: (n) =>
        '$n ${RussianPlural.wordOf(n, 'фотография', 'фотографии', 'фотографий')}',
    capturedVideos: (n) => '$n видео',
    capturedMedia: (n) => '$n медиа',
    captionAddPhoto: 'Добавить фото',
    selectedPhotos: (n) =>
        '${RussianPlural.wordOf(n, 'Выбрана', 'Выбрано', 'Выбрано')} $n '
        '${RussianPlural.wordOf(n, 'фотография', 'фотографии', 'фотографий')}',
    selectedVideos: (n) => 'Выбрано $n видео',
    selectedMedia: (n) => 'Выбрано $n медиа',
    selectionPreviewTitle: 'Предпросмотр сообщения',
    closeSheet: 'Закрыть',
  ),
  media: MediaStrings(
    photoKind: 'Фото',
    videoKind: 'Видео',
    animationKind: 'GIF',
    fileKind: 'Файл',
    duration: _clock,
    size: _byteSize,
    downloadProgress: (fraction) => switch (fraction) {
      final measured? => 'Загрузка, ${(measured * 100).round()}%',
      null => 'Загрузка',
    },
    downloadAction: 'Скачать',
    cancelDownloadAction: 'Отменить загрузку',
    optionsAction: 'Другие действия',
    pagePreview: 'Предпросмотр страницы',
    fileProgress: (received, total) => '$received / $total',
    fileInfo: (size, extension) => [?size, ?extension].join(' '),
    fileDownload: 'СКАЧАТЬ',
    fileOpenWith: 'ОТКРЫТЬ В',
    fileCancel: 'ОТМЕНА',
  ),
  connection: const ConnectionStrings(
    waitingForNetwork: 'Ожидание сети…',
    connecting: 'Соединение…',
    updating: 'Обновление…',
  ),
  chatList: ChatListStrings(
    draft: 'Черновик',
    you: 'Вы',
    archivedChats: 'Архив',
    loadMoreFailed: 'Не удалось загрузить чаты',
    retry: 'Повторить',
    time: (date, {required use24h}) => use24h
        ? '${_two(date.hour)}:${_two(date.minute)}'
        : '${date.hour % 12 == 0 ? 12 : date.hour % 12}:${_two(date.minute)} '
              '${date.hour < 12 ? 'AM' : 'PM'}',
    weekday: (date) =>
        const ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'][date.weekday - 1],
    dayMonth: (date) =>
        '${_two(date.day)} ${const ['янв.', 'февр.', 'мар.', 'апр.', 'мая', 'июн.', 'июл.', 'авг.', 'сент.', 'окт.', 'нояб.', 'дек.'][date.month - 1]}',
    fullDate: (date) =>
        '${_two(date.day)}.${_two(date.month)}.${_two(date.year % 100)}',
    unread: (n) =>
        '$n ${RussianPlural.wordOf(n, 'непрочитанное сообщение', 'непрочитанных сообщения', 'непрочитанных сообщений')}',
    mentioned: 'Упоминание',
    reacted: 'Непрочитанные реакции',
    markedUnread: 'Отмечен непрочитанным',
    pinned: 'Закреплён',
    muted: 'Без звука',
    sending: 'Отправляется',
    sent: 'Отправлено',
    read: 'Прочитано',
    failed: 'Не отправлено',
    photo: 'Фотография',
    video: 'Видео',
    gif: 'GIF',
    sticker: 'Стикер',
    file: 'Файл',
    voice: 'Голосовое сообщение',
    roundVideo: 'Видеосообщение',
    location: 'Геопозиция',
    contact: 'Контакт',
    album: 'Альбом',
    photos: (n) =>
        '$n ${RussianPlural.wordOf(n, 'фотография', 'фотографии', 'фотографий')}',
    media: (n) => '$n медиа',
    header: const ChatListHeaderStrings(
      title: 'Чаты',
      search: 'Поиск',
      moreOptions: 'Ещё',
      settings: 'Настройки',
    ),
    folders: ChatListFolderStrings(
      allChats: 'Все чаты',
      all: 'Все',
      reorder: 'Изменить порядок',
      editFolder: 'Изменить папку',
      editFolders: 'Настроить папки',
      muteAll: 'Выключить уведомления',
      unmuteAll: 'Включить уведомления',
      markAllAsRead: 'Прочитать все',
      delete: 'Удалить',
      deleteTitle: 'Удалить папку',
      deleteQuestion: 'Вы точно хотите удалить эту папку?',
      done: 'Готово',
      remove: 'Удалить папку',
      emptyTitle: 'Чатов не найдено',
      emptyMessage: 'В этой папке пока нет чатов.',
      addToFolder: 'Добавить в папку',
      addedTo: (count, folder) => count == 1
          ? 'Чат добавлен в «$folder»'
          : 'Чатов добавлено в «$folder»: $count',
      folderLimit: 'Достигнут лимит папок.',
      chatLimit: 'В эту папку нельзя добавить больше чатов.',
    ),
    swipe: const ChatListSwipeStrings(
      archive: 'В архив',
      unarchive: 'Из архива',
      pin: 'Закрепить',
      unpin: 'Открепить',
      read: 'Прочитано',
      unread: 'Не прочитано',
      mute: 'Без звука',
      unmute: 'Со звуком',
      delete: 'Удалить',
      hideArchive: 'Скрыть',
      pinArchive: 'Закрепить',
    ),
    actions: ChatListActionStrings(
      markAsRead: 'Пометить как прочитанное',
      markAsUnread: 'Пометить как непрочитанное',
      pin: 'Закрепить',
      unpin: 'Открепить',
      mute: 'Выключить уведомления',
      unmute: 'Включить уведомления',
      archive: 'Архивировать',
      unarchive: 'Вернуть из архива',
      delete: 'Удалить',
      cancel: 'Отмена',
      clearSelection: 'Снять выделение',
      deleteChatTitle: 'Удалить чат',
      deleteChatQuestion: (name) => 'Вы точно хотите удалить чат с **$name**?',
      deleteSavedQuestion: 'Вы точно хотите удалить **Избранное**?',
      alsoDeleteFor: (name) => 'Также удалить для $name',
      deleteChatButton: 'Удалить чат',
      leaveGroupTitle: 'Покинуть группу',
      deleteAndLeaveGroupQuestion: (title) =>
          'Вы точно хотите удалить группу **$title** и покинуть её?',
      leaveChannelTitle: 'Покинуть канал',
      leaveChannelQuestion: (title) => 'Вы точно хотите покинуть **$title**?',
      leaveChannelButton: 'Покинуть канал',
      deleteChatsTitle: (count) =>
          'Удалить $count ${RussianPlural.wordOf(count, 'чат', 'чата', 'чатов')}',
      deleteChatsQuestion: 'Вы точно хотите удалить выбранные чаты?',
      deleteForBothSides: 'Удалить у всех, где возможно',
      chatDeleted: 'Чат удалён',
      chatsDeleted: 'Чаты удалены.',
      leftGroup: 'Вы покинули группу.',
      leftChannel: 'Вы покинули канал.',
      undo: 'Отменить',
      notificationsMuted: 'Уведомления выключены',
      notificationsMutedFor: (duration) => 'Уведомления выключены на $duration',
      notificationsUnmuted: 'Уведомления включены',
      archived: (count) => count == 1
          ? 'Чат перенесён в архив.'
          : '$count ${RussianPlural.wordOf(count, 'чат', 'чата', 'чатов')} в архиве.',
      unarchived: (count) => count == 1
          ? 'Чат возвращён из архива.'
          : '$count ${RussianPlural.wordOf(count, 'чат', 'чата', 'чатов')} возвращено из архива.',
      pinLimitReached: 'Больше нельзя закрепить чаты наверху списка.',
      pinned: (count) => count == 1
          ? 'Чат закреплён'
          : '$count ${RussianPlural.wordOf(count, 'чат', 'чата', 'чатов')} закреплено',
      unpinned: (count) => count == 1
          ? 'Чат откреплён'
          : '$count ${RussianPlural.wordOf(count, 'чат', 'чата', 'чатов')} откреплено',
      notifications: 'Уведомления',
      muteForHours: (hours, {asDuration = false}) {
        final duration =
            '$hours ${RussianPlural.wordOf(hours, 'час', 'часа', 'часов')}';
        return asDuration ? duration : 'Выключить на $duration';
      },
      muteForDays: (days, {asDuration = false}) {
        final duration =
            '$days ${RussianPlural.wordOf(days, 'день', 'дня', 'дней')}';
        return asDuration ? duration : 'Выключить на $duration';
      },
      muteForever: 'Выключить',
    ),
    archive: const ChatListArchiveStrings(
      markAllAsRead: 'Прочитать все',
      hide: 'Скрыть над списком',
      pin: 'Закрепить в списке',
      hidden: 'Архив скрыт',
      hiddenHint: 'Потяните вниз, чтобы увидеть архив.',
      hiddenInMenu: 'Архив можно открыть из меню.',
      pinned: 'Архив закреплен',
      pullDown: 'Тяните для вывода архива',
      release: 'Отпустите для вывода архива',
      swipeToHide: 'Смахните архив влево, чтобы скрыть его.',
      help: ChatListArchiveHelpStrings(
        title: 'Это Ваш архив',
        subtitle:
            'Архивированные чаты остаются в архиве, когда приходят новые '
            'сообщения.',
        archivedTitle: 'Архив чатов',
        archivedText:
            'Чат можно перенести в архив и обратно, проведя по нему влево.',
        hidingTitle: 'Скрытие архива',
        hidingText:
            'Архив можно скрыть с главного экрана, проведя по нему влево.',
        done: 'Понятно',
      ),
    ),
  ),
  presence: PresenceStrings(
    typing: _acting('печатает'),
    recordingVoice: _acting('записывает голосовое сообщение'),
    recordingRound: _acting('записывает видеосообщение'),
    uploadingPhoto: _acting('отправляет фото'),
    uploadingVideo: _acting('отправляет видео'),
    uploadingFile: _acting('отправляет файл'),
    uploadingAudio: _acting('отправляет аудио'),
    uploadingRound: _acting('отправляет видеосообщение'),
    choosingSticker: _acting('выбирает стикер'),
    choosingLocation: _acting('выбирает место'),
    choosingContact: _acting('выбирает контакт'),
    twoTyping: (first, second) => '$first, $second печатают',
    manyTyping: (first, second, more) => '$first, $second и ещё $more печатают',
    online: 'в сети',
    lastSeenAt: (time) => 'был(а) в $time',
    lastSeenYesterdayAt: (time) => 'был(а) вчера в $time',
    lastSeenDateAt: (date, time) => 'был(а) $date в $time',
    lastSeenRecently: 'был(а) недавно',
    lastSeenWithinWeek: 'был(а) на этой неделе',
    lastSeenWithinMonth: 'был(а) в этом месяце',
    lastSeenLongAgo: 'был(а) давно',
    members: _members,
    membersOnline: (count, online) => '${_members(count)}, $online в сети',
    onlineLabel: 'В сети',
    lastSeenPrivacyTitle: 'Последняя активность',
    lastSeenPrivacyQuestion: 'Кто видит время моего последнего входа?',
    lastSeenEverybody: 'Все',
    lastSeenMyContacts: 'Мои контакты',
    lastSeenNobody: 'Никто',
    lastSeenPrivacyInfo:
        'Вы не будете видеть время последнего входа и статус «в сети» тех, '
        'с кем не делитесь своим. Вместо этого будет показано примерное '
        'время (недавно, на этой неделе, в этом месяце).',
  ),
  notification: NotificationStrings(
    newMessage: 'Новое сообщение',
    reply: 'Ответить',
    summary: (messages, chats) =>
        '$messages ${RussianPlural.wordOf(messages, 'новое сообщение', 'новых сообщения', 'новых сообщений')} '
        'из $chats ${RussianPlural.wordOf(chats, 'чата', 'чатов', 'чатов')}',
    senderInChat: (sender, chat) => '$sender @ $chat',
    senderLine: (sender, text) => '$sender: $text',
    privateChats: 'Личные чаты',
    groups: 'Группы',
    channels: 'Каналы',
    inApp: 'Уведомления в приложении',
    other: 'Другое',
    bannerHint: 'Открывает чат',
  ),
  semantics: SemanticsStrings(
    panelOpened: 'Панель открыта',
    panelClosed: 'Панель закрыта',
    pageSelected: (label) => 'Выбрано: $label',
    searchFieldLabel: 'Поиск',
    searchResultCount: (count) => switch (RussianPlural.of(count)) {
      RussianPlural.one => '$count результат',
      RussianPlural.few => '$count результата',
      RussianPlural.many => '$count результатов',
    },
    backspaceAction: 'Удалить',
    variantsAction: 'Показать варианты',
    categoryStripLabel: 'Категории',
    stickerPackStripLabel: 'Наборы стикеров',
  ),
);

// A playback length as a clock: `1:05`, `1:02:05`.
String _clock(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  if (minutes < 60) return '$minutes:$rest';
  final hours = minutes ~/ 60;
  return '$hours:${(minutes % 60).toString().padLeft(2, '0')}:$rest';
}

// A byte count: `512 Б`, `1,2 КБ`, `3,4 МБ`, `1,25 ГБ`.
String _byteSize(int bytes) {
  String fixed(double value, int digits) =>
      value.toStringAsFixed(digits).replaceAll('.', ',');
  return switch (bytes) {
    < 1024 => '$bytes Б',
    < 1024 * 1024 => '${fixed(bytes / 1024, 1)} КБ',
    < 1024 * 1024 * 1024 => '${fixed(bytes / (1024 * 1024), 1)} МБ',
    _ => '${fixed(bytes / (1024 * 1024 * 1024), 2)} ГБ',
  };
}

const _months = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];

/// The demo's strings for its outgoing messages' transfers: the system
/// envelope's notification (`TransferEnvelopeConfig`) and the prompt that
/// asks for a file whose upload source was lost.
abstract final class DemoTransferStrings {
  /// The envelope notification's title; it also names its channel.
  static const String envelopeTitle = 'Отправка медиа';

  /// The envelope notification's text.
  static const String envelopeText = 'Отправка продолжится в фоне.';

  /// The envelope's "cancel all" action.
  static const String cancelAll = 'Отменить все';

  /// The envelope's progress line: how many uploads are left.
  static String uploadsLeft(int count) =>
      'Осталось $count '
      '${RussianPlural.wordOf(count, 'отправка', 'отправки', 'отправок')}';

  /// The prompt's title when an upload's file is gone.
  static const String sourceLostTitle = 'Файл недоступен';

  /// The prompt's text.
  static const String sourceLostMessage =
      'Страница перезагрузилась, и файл больше недоступен. Выберите его '
      'снова, чтобы отправить сообщение.';

  /// The prompt's title when the edit of a photo is gone.
  static const String editLostTitle = 'Правки потеряны';

  /// The prompt's text then: what is picked goes without them.
  static const String editLostMessage =
      'Отредактированного фото больше нет, и восстановить правки не удалось. '
      'Можно выбрать фото снова, но оно отправится без правок.';

  /// The prompt's title when what was picked in its place is no photo.
  static const String notAPhotoTitle = 'Это не фото';

  /// The prompt's text then.
  static const String notAPhotoMessage =
      'Правки потеряны, а выбранный файл не открылся как фото. Выберите '
      'другое, оно отправится без правок.';

  /// The prompt's action that opens the file dialog for a photo.
  static const String pickPhoto = 'Выбрать фото';

  /// The prompt's action that opens the file dialog.
  static const String pickFile = 'Выбрать файл';

  /// The prompt's cancel.
  static const String cancel = 'Отмена';
}

/// The demo's strings for the explanation that follows a refused
/// notification permission (`NotificationPrompt`).
abstract final class DemoNotificationStrings {
  /// The explanation's title.
  static const String title = 'Включите уведомления';

  /// What the notification is for.
  static const String message =
      'Разрешите уведомления, чтобы видеть, как идёт отправка фото и видео, '
      'когда приложение свёрнуто.';

  /// The action that asks the system again.
  static const String proceed = 'Продолжить';

  /// The action that opens the settings, once the system no longer asks.
  static const String settings = 'Настройки';

  /// The dismissing action.
  static const String later = 'Позже';
}

/// The demo's strings for the status of the user's own messages: what the
/// time pill and the error badge say to assistive technology, and the
/// announcements of a send's start and end.
abstract final class DemoOutgoingStrings {
  /// A message on its way: preparing, uploading or publishing.
  static const String sending = 'Отправляется';

  /// A message the server has.
  static const String sent = 'Отправлено';

  /// A message that failed.
  static const String notSent = 'Не отправлено';

  /// The failed message's action that sends it again.
  static const String retry = 'Повторить';

  /// The failed message's hint.
  static const String retryHint =
      'Сообщение не отправлено. Повторите отправку или удалите его.';
}

String _two(int n) => n.toString().padLeft(2, '0');

// A send action's words: alone in a direct chat, after the actor's name in a
// group («Анна печатает»).
SendActionWords _acting(String words) =>
    (name) => switch (name) {
      final name? => '$name $words',
      null => words,
    };

String _members(int n) =>
    '$n ${RussianPlural.wordOf(n, 'участник', 'участника', 'участников')}';
