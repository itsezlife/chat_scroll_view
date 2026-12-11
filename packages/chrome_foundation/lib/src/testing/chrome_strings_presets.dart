import 'package:chrome_foundation/src/strings/attach_strings.dart';
import 'package:chrome_foundation/src/strings/bulletin_strings.dart';
import 'package:chrome_foundation/src/strings/chat_list_strings.dart';
import 'package:chrome_foundation/src/strings/chrome_strings.dart';
import 'package:chrome_foundation/src/strings/composer_strings.dart';
import 'package:chrome_foundation/src/strings/connection_strings.dart';
import 'package:chrome_foundation/src/strings/draft_options_strings.dart';
import 'package:chrome_foundation/src/strings/edit_menu_strings.dart';
import 'package:chrome_foundation/src/strings/formatting_strings.dart';
import 'package:chrome_foundation/src/strings/media_strings.dart';
import 'package:chrome_foundation/src/strings/notification_strings.dart';
import 'package:chrome_foundation/src/strings/pack_sheet_strings.dart';
import 'package:chrome_foundation/src/strings/panel_strings.dart';
import 'package:chrome_foundation/src/strings/presence_strings.dart';
import 'package:chrome_foundation/src/strings/semantics_strings.dart';

/// English and Russian [ChromeStrings] for tests and demos.
///
/// These are not production defaults: no chrome package imports them, and a
/// host supplies its own strings. The English menu labels of the touch
/// formatting page (Mono, Create Link, Regular, Code Block, Bulleted list) and
/// of the pointer menu (Monospace, Create link, Plain text, Paste as plain text)
/// are set here. A row in neither (Remove Link) keeps the touch style.
abstract final class ChromeStringsPresets {
  /// English copy.
  static final ChromeStrings english = ChromeStrings(
    panel: PanelStrings(
      tabLabel: (id) => switch (id) {
        'emoji' => 'Emoji',
        'stickers' => 'Stickers',
        'gif' => 'GIF',
        _ => id,
      },
      categoryTitle: (id) => switch (id) {
        'people' => 'Smileys & People',
        'nature' => 'Animals & Nature',
        'food' => 'Food & Drink',
        'travel' => 'Travel & Places',
        'activity' => 'Activity',
        'objects' => 'Objects',
        'symbols' => 'Symbols',
        _ => id,
      },
      recentlyUsedTitle: 'Recently used',
      favouriteStickersTitle: 'Favorites',
      searchResultsTitle: 'Search result',
      searchHint: 'Search',
      searchEmpty: 'No emoji found',
      clearRecentsTitle: 'Clear recent emoji',
      clearRecentsMessage: 'Do you want to clear all your recent emoji?',
      clearAction: 'Clear',
      cancelAction: 'Cancel',
      copyAction: 'Copy',
      removeRecentAction: 'Remove from recent',
      clearRecentAction: 'Clear recent',
      colorAllTitle: 'Choose default skin tone',
      gifsEmpty: 'No GIFs found',
      stickersEmpty: 'No stickers yet',
      gifsFailed: "Couldn't load GIFs",
      retryAction: 'Retry',
      clearRecentStickersTitle: 'Clear recent stickers',
      clearRecentStickersMessage:
          'Do you want to clear all your recent stickers?',
      sendStickerAction: 'Send Sticker',
      sendEmojiAction: 'Send Emoji',
      sendGifAction: 'Send GIF',
      sendWithoutSoundAction: 'Send without sound',
      addToFavouritesAction: 'Add to Favorites',
      removeFromFavouritesAction: 'Delete from Favorites',
      viewPackAction: 'View Pack',
      deleteFromRecentAction: 'Delete from Recent',
      copyEmojiAction: 'Copy Emoji',
      saveGifAction: 'Save to GIFs',
      deleteGifAction: 'Delete',
      removePackAction: 'Remove pack',
      unavailableTab: (label) => '$label, not available',
    ),
    composer: ComposerStrings(
      messageHint: 'Message',
      sendAction: 'Send',
      confirmEditAction: 'Save changes',
      recordVoiceAction: 'Record voice message',
      attachAction: 'Attach',
      showPanelAction: 'Show emoji panel',
      showKeyboardAction: 'Show keyboard',
      dismissHeaderAction: 'Cancel',
      pastePlainAction: 'Paste as plain text',
      replyTo: (name) => 'Reply to $name',
      editingMessage: 'Editing message',
      unavailableAction: (label) => '$label, not available',
      slowModeStarted: (countdown) =>
          'Slow mode: you can send again in $countdown',
      slowModeEnded: 'You can send a message now',
      draftOptions: const DraftOptionsStrings(
        linkTitle: 'Link Preview',
        linkSubtitle: 'You can customize your link',
        moveUp: 'Move up',
        moveDown: 'Move down',
        enlargePhoto: 'Enlarge photo',
        shrinkPhoto: 'Shrink photo',
        enlargeVideo: 'Enlarge video',
        shrinkVideo: 'Shrink video',
        applyChanges: 'Apply changes',
        doNotPreview: 'Do not preview',
        removePreview: 'Remove preview',
        chooseLinkHint: 'Click a link to choose',
        save: 'Save',
        cancel: 'Cancel',
        dismiss: 'Dismiss',
        loadingPreview: 'Loading preview',
        previewLoaded: 'Preview loaded',
      ),
    ),
    formatting: FormattingStrings(
      quoteAction: 'Quote',
      spoilerAction: 'Spoiler',
      boldAction: 'Bold',
      italicAction: 'Italic',
      monoAction: 'Mono',
      strikethroughAction: 'Strikethrough',
      underlineAction: 'Underline',
      createLinkAction: 'Create Link',
      editLinkAction: 'Edit Link',
      removeLinkAction: 'Remove Link',
      codeBlockAction: 'Code Block',
      bulletListAction: 'Bulleted list',
      numberedListAction: 'Numbered list',
      clearFormattingAction: 'Regular',
      moreAction: 'More',
      backAction: 'Back',
      bulletListItem: 'Bullet list item',
      numberedListItem: (number) => 'Numbered list item $number',
    ),
    editMenu: const EditMenuStrings(
      undoAction: '&Undo',
      redoAction: '&Redo',
      cutAction: 'Cu&t',
      copyAction: '&Copy',
      pasteAction: '&Paste',
      deleteAction: 'Delete',
      selectAllAction: 'Select All',
      formattingMenu: 'Formatting',
      boldAction: 'Bold',
      italicAction: 'Italic',
      underlineAction: 'Underline',
      strikethroughAction: 'Strikethrough',
      quoteAction: 'Quote',
      monospaceAction: 'Monospace',
      spoilerAction: 'Spoiler',
      createLinkAction: 'Create link',
      editLinkAction: 'Edit link',
      clearFormattingAction: 'Plain text',
      pastePlainAction: 'Paste as plain text',
      codeBlockAction: 'Code block',
      removeLinkAction: 'Remove link',
      bulletListAction: 'Bullet list',
      numberedListAction: 'Numbered list',
      spellingMenu: 'Spelling',
      addToDictionaryAction: 'Add to Dictionary',
      ignoreWordAction: 'Ignore word',
      removeFromDictionaryAction: 'Remove from Dictionary',
    ),
    packSheet: PackSheetStrings(
      addStickers: (n) => n == 1 ? 'Add sticker' : 'Add $n stickers',
      removeStickers: (n) => n == 1 ? 'Remove sticker' : 'Remove $n stickers',
      addMasks: (n) => n == 1 ? 'Add mask' : 'Add $n masks',
      removeMasks: (n) => n == 1 ? 'Remove mask' : 'Remove $n masks',
      addEmoji: (n) => n == 1 ? 'Add emoji' : 'Add $n emoji',
      removeEmoji: (n) => n == 1 ? 'Remove emoji' : 'Remove $n emoji',
      addEmojiPacks: (n) => n == 1 ? 'Add emoji pack' : 'Add $n emoji packs',
      removeEmojiPacks: (n) =>
          n == 1 ? 'Remove emoji pack' : 'Remove $n emoji packs',
      emojiCount: (n) => '$n emoji',
      addPackAction: 'Add',
      removePackAction: 'Remove',
      addStickersLabel: 'Add Stickers',
      addEmojiLabel: 'Add Emoji',
      removeStickersLabel: 'Remove Stickers',
      removeEmojiLabel: 'Remove Emoji',
      closeAction: 'Close',
      shareAction: 'Share',
      copyLinkAction: 'Copy Link',
      moreOptionsLabel: 'More options',
      linkCopied: 'Link copied to clipboard',
      stickersNotFound: 'Stickers not found',
      emojiNotFound: 'Emoji pack not found.',
      stickersAdded: 'Stickers added.',
      stickersAddedInfo: (title) => '$title has been added to your stickers.',
      masksAdded: 'Masks added.',
      masksAddedInfo: (title) => '$title has been added to your masks.',
      emojiAdded: 'Emoji added.',
      emojiAddedInfo: (title) => '$title has been added to your emoji packs.',
      emojiPacksAddedInfo: (n) => n == 1
          ? '1 emoji pack has been added to your emoji.'
          : '$n emoji packs have been added to your emoji.',
      stickersRemoved: 'Stickers removed.',
      stickersRemovedInfo: (title) => '$title is no longer in your stickers.',
      masksRemoved: 'Masks removed.',
      masksRemovedInfo: (title) => '$title is no longer in your masks.',
      emojiRemoved: 'Emoji removed.',
      emojiRemovedInfo: (title) => '$title is no longer in your emoji packs.',
      emojiPacksRemovedInfo: (n) => n == 1
          ? '1 emoji pack is no longer in your emoji.'
          : '$n emoji packs are no longer in your emoji.',
      stickersArchived: 'Stickers archived.',
      stickersArchivedInfo: (title) => '$title has been moved to your archive.',
      masksArchived: 'Masks archived.',
      masksArchivedInfo: (title) => '$title has been moved to your archive.',
      emojiArchived: 'Emoji archived.',
      emojiArchivedInfo: (title) => '$title has been moved to your archive.',
      undoAction: 'Undo',
    ),
    bulletin: const BulletinStrings(
      undoAction: 'Undo',
      dismissAction: 'Dismiss',
    ),
    attach: AttachStrings(
      discardSelectionTitle: 'Discard selection?',
      libraryHighQuality: 'HD',
      discardSelectionMessage: 'Do you want to close the attach menu?',
      discardSelectionConfirm: 'Discard',
      discardSelectionKeep: 'Cancel',
      cancelSelectionTitle: 'Cancel selection?',
      cancelSelectionConfirm: 'Yes',
      cancelSelectionKeep: 'No',
      galleryTab: 'Gallery',
      filesTab: 'File',
      permissionNeeded: 'Access needed',
      captionPlaceholder: 'Add a caption…',
      sendAction: 'Send',
      moreOptions: 'More',
      sendSilently: 'Send without sound',
      schedule: 'Schedule message',
      sendWhenOnline: 'Send when online',
      captionAbove: 'Move caption up',
      captionBelow: 'Move caption down',
      openExternal: 'Open in external app',
      sendAsFile: 'Send as file',
      sendAsFiles: 'Send as files',
      sendWithoutGrouping: 'Send without grouping',
      enableSpoiler: 'Hide with spoiler',
      disableSpoiler: 'Remove spoiler',
      highQuality: 'Send in high quality',
      standardQuality: 'Send in standard quality',
      sendInHd: 'Send in HD',
      libraryPhoto: 'Photo',
      libraryVideo: 'Video',
      libraryOpen: 'Open',
      librarySelect: 'Select',
      libraryGif: 'GIF',
      libraryNoAccess: 'Allow access to your photos and videos',
      libraryAllowAccess: 'Allow access',
      libraryEmpty: 'No photos or videos',
      chooseFromGallery: 'Choose from Gallery',
      chooseFromFiles: 'Choose from Files',
      recentFiles: 'Recent files',
      sendPhoto: 'Send photo',
      sendVideo: 'Send video',
      sendFile: 'Send file',
      sendGif: 'Send GIF',
      groupItems: 'Group items',
      sendAsDocuments: 'Send as documents',
      remember: 'Remember',
      addItems: 'Add',
      cancelAction: 'Cancel',
      deleteItem: 'Delete',
      replaceItem: 'Replace',
      editItem: 'Edit',
      setTimer: 'Self-destruct timer',
      sendAsMedia: 'Send as media',
      groupAll: 'Group all media',
      ungroupAll: 'Ungroup all media',
      dropAsFiles: 'Drop files here to send them without compression',
      dropAsMedia: 'Drop files here to send them in a quick way',
      dropAdd: 'Add items',
      photosSelected: (n) => '$n photos selected',
      filesSelected: (n) => '$n files selected',
      sendPhotos: (n) => 'Send $n Photos',
      sendVideos: (n) => 'Send $n Videos',
      sendFiles: (n) => 'Send $n Files',
      albumAllMedia: 'Gallery',
      albumAllPhotos: 'All photos',
      albumAllVideos: 'All videos',
      albumCamera: 'Camera',
      albumFavourites: 'Favorites',
      libraryDeniedTitle: 'Access to media',
      libraryOpenSettings: 'Open Settings',
      libraryCamera: 'Camera',
      libraryRestricted: 'Access to your library is restricted',
      libraryLimited: 'You have shared only some photos and videos',
      libraryManage: 'Manage',
      librarySelectMore: 'Select more photos',
      libraryChangeSettings: 'Change settings',
      libraryPartial: 'Only selected photos and videos are shared',
      libraryCameraDenied: 'Allow access to the camera to take photos',
      libraryMonth: (date) => '${_englishMonths[date.month - 1]} ${date.year}',
      mediaNotAllowed: 'Sending media is not allowed here',
      captureClose: 'Close',
      captureShutter: 'Take photo',
      captureSwitchCamera: 'Switch camera',
      captureFlash: 'Flash',
      captureVideoNotAllowed: "Videos can't be sent here",
      captureVideoMode: 'Video',
      capturePhotoMode: 'Photo',
      captureMicrophoneDenied:
          'Allow the microphone in Settings to record video',
      capturedPhotos: (n) => n == 1 ? '$n photo' : '$n photos',
      capturedVideos: (n) => n == 1 ? '$n video' : '$n videos',
      capturedMedia: (n) => '$n media',
      captionAddPhoto: 'Add photo',
      selectedPhotos: (n) =>
          n == 1 ? '$n photo selected' : '$n photos selected',
      selectedVideos: (n) =>
          n == 1 ? '$n video selected' : '$n videos selected',
      selectedMedia: (n) => '$n media selected',
      selectionPreviewTitle: 'Message preview',
      closeSheet: 'Close',
    ),
    media: MediaStrings(
      photoKind: 'Photo',
      videoKind: 'Video',
      animationKind: 'GIF',
      fileKind: 'File',
      duration: _clockDuration,
      size: (bytes) => _byteSize(bytes, const ['B', 'KB', 'MB', 'GB']),
      downloadProgress: (fraction) => switch (fraction) {
        final measured? => 'Downloading, ${(measured * 100).round()}%',
        null => 'Downloading',
      },
      downloadAction: 'Download',
      cancelDownloadAction: 'Cancel download',
      optionsAction: 'More options',
      pagePreview: 'Page preview',
      fileProgress: (received, total) => '$received / $total',
      fileInfo: (size, extension) => [?size, ?extension].join(' '),
      fileDownload: 'DOWNLOAD',
      fileOpenWith: 'OPEN WITH',
      fileCancel: 'CANCEL',
    ),
    connection: const ConnectionStrings(
      waitingForNetwork: 'Waiting for network…',
      connecting: 'Connecting…',
      updating: 'Updating…',
    ),
    chatList: ChatListStrings(
      draft: 'Draft',
      you: 'You',
      archivedChats: 'Archived Chats',
      loadMoreFailed: "Couldn't load chats",
      retry: 'Retry',
      time: _clockTime,
      weekday: (date) => const [
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun',
      ][date.weekday - 1],
      dayMonth: (date) =>
          '${_englishShortMonths[date.month - 1]} ${_twoDigits(date.day)}',
      fullDate: _numericDate,
      unread: (count) =>
          count == 1 ? '1 unread message' : '$count unread messages',
      mentioned: 'Mentioned',
      markedUnread: 'Marked as unread',
      pinned: 'Pinned',
      muted: 'Muted',
      sending: 'Sending',
      sent: 'Sent',
      read: 'Read',
      failed: 'Not sent',
      photo: 'Photo',
      video: 'Video',
      gif: 'GIF',
      sticker: 'Sticker',
      file: 'File',
      voice: 'Voice message',
      roundVideo: 'Video message',
      location: 'Location',
      contact: 'Contact',
      album: 'Album',
      photos: (count) => count == 1 ? '1 photo' : '$count photos',
      media: (count) => '$count media',
      actions: ChatListActionStrings(
        markAsRead: 'Mark as read',
        markAsUnread: 'Mark as unread',
        pin: 'Pin',
        unpin: 'Unpin',
        mute: 'Mute',
        unmute: 'Unmute',
        archive: 'Archive',
        unarchive: 'Unarchive',
        delete: 'Delete',
        cancel: 'Cancel',
        clearSelection: 'Clear selection',
        deleteChatTitle: 'Delete Chat',
        deleteChatQuestion: (name) =>
            'Are you sure you want to delete the chat with **$name**?',
        deleteSavedQuestion:
            'Are you sure you want to delete **Saved Messages**?',
        alsoDeleteFor: (name) => 'Also delete for $name',
        deleteChatButton: 'Delete Chat',
        leaveGroupTitle: 'Leave Group',
        deleteAndLeaveGroupQuestion: (title) =>
            'Are you sure you want to delete and leave the group **$title**?',
        leaveChannelTitle: 'Leave Channel',
        leaveChannelQuestion: (title) =>
            'Are you sure you want to leave **$title**?',
        leaveChannelButton: 'Leave channel',
        deleteChatsTitle: (count) =>
            'Delete ${count == 1 ? '1 chat' : '$count chats'}',
        deleteChatsQuestion: 'Are you sure you want to delete selected chats?',
        deleteForBothSides: 'Delete for both sides where possible',
        chatDeleted: 'Chat deleted',
        chatsDeleted: 'Chats deleted.',
        leftGroup: 'You left the group.',
        leftChannel: 'You left the channel.',
        undo: 'Undo',
        notificationsMuted: 'Notifications muted',
        notificationsMutedFor: (duration) =>
            'Notifications muted for $duration',
        notificationsUnmuted: 'Notifications unmuted',
        archived: (count) =>
            count == 1 ? 'Chat archived.' : '$count chats archived.',
        unarchived: (count) =>
            count == 1 ? 'Chat unarchived.' : '$count chats unarchived.',
        pinLimitReached: "Sorry, you can't pin any more chats to the top.",
        pinned: (count) => count == 1 ? 'Chat pinned' : '$count chats pinned',
        unpinned: (count) =>
            count == 1 ? 'Chat unpinned' : '$count chats unpinned',
        notifications: 'Notifications',
        muteForHours: (hours, {asDuration = false}) {
          final duration = hours == 1 ? '1 hour' : '$hours hours';
          return asDuration ? duration : 'Mute for $duration';
        },
        muteForDays: (days, {asDuration = false}) {
          final duration = days == 1 ? '1 day' : '$days days';
          return asDuration ? duration : 'Mute for $duration';
        },
        muteForever: 'Disable',
      ),
    ),
    presence: PresenceStrings(
      typing: _isActing('typing'),
      recordingVoice: _isActing('recording a voice message'),
      recordingRound: _isActing('recording a video message'),
      uploadingPhoto: _isActing('sending a photo', group: 'sending photo'),
      uploadingVideo: _isActing('sending a video', group: 'sending video'),
      uploadingFile: _isActing('sending a file', group: 'sending file'),
      uploadingAudio: _isActing('sending audio'),
      uploadingRound: _isActing('sending a video', group: 'sending video'),
      choosingSticker: _isActing('choosing a sticker'),
      choosingLocation: _isActing(
        'selecting a location to share',
        group: 'selecting location to share',
      ),
      choosingContact: _isActing(
        'selecting a contact to share',
        group: 'selecting contact to share',
      ),
      twoTyping: (first, second) => '$first, $second are typing',
      manyTyping: (first, second, more) =>
          '$first, $second and $more more are typing',
      online: 'online',
      lastSeenAt: (time) => 'last seen at $time',
      lastSeenYesterdayAt: (time) => 'last seen yesterday at $time',
      lastSeenDateAt: (date, time) => 'last seen $date at $time',
      lastSeenRecently: 'last seen recently',
      lastSeenWithinWeek: 'last seen within a week',
      lastSeenWithinMonth: 'last seen within a month',
      lastSeenLongAgo: 'last seen a long time ago',
      members: _englishMembers,
      membersOnline: (count, online) =>
          '${_englishMembers(count)}, $online online',
      onlineLabel: 'Online',
      lastSeenPrivacyTitle: 'Last Seen & Online',
      lastSeenPrivacyQuestion: 'Who can see your Last Seen time?',
      lastSeenEverybody: 'Everybody',
      lastSeenMyContacts: 'My Contacts',
      lastSeenNobody: 'Nobody',
      lastSeenPrivacyInfo:
          "You won't see Last Seen and Online statuses for people with whom "
          "you don't share yours. Approximate last seen will be shown "
          'instead (recently, within a week, within a month).',
    ),
    notification: NotificationStrings(
      newMessage: 'New message',
      reply: 'Reply',
      summary: (messages, chats) =>
          '$messages new ${messages == 1 ? 'message' : 'messages'} from '
          '$chats ${chats == 1 ? 'chat' : 'chats'}',
      senderInChat: (sender, chat) => '$sender @ $chat',
      senderLine: (sender, text) => '$sender: $text',
      privateChats: 'Private chats',
      groups: 'Groups',
      channels: 'Channels',
      inApp: 'In-app notifications',
      other: 'Other',
      bannerHint: 'Opens the chat',
    ),
    semantics: SemanticsStrings(
      panelOpened: 'Panel opened',
      panelClosed: 'Panel closed',
      pageSelected: (label) => '$label selected',
      searchFieldLabel: 'Search',
      searchResultCount: (count) => switch (count) {
        0 => 'No results',
        1 => '1 result',
        _ => '$count results',
      },
      backspaceAction: 'Delete',
      variantsAction: 'Show variants',
      categoryStripLabel: 'Categories',
      stickerPackStripLabel: 'Sticker packs',
    ),
  );

  /// Russian copy.
  static final ChromeStrings russian = ChromeStrings(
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
      bulletListAction: 'Маркированный список',
      numberedListAction: 'Нумерованный список',
      clearFormattingAction: 'Обычный',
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
          'Добавить $n ${_ru(n, 'стикер', 'стикера', 'стикеров')}',
      removeStickers: (n) =>
          'Удалить $n ${_ru(n, 'стикер', 'стикера', 'стикеров')}',
      addMasks: (n) => 'Добавить $n ${_ru(n, 'маску', 'маски', 'масок')}',
      removeMasks: (n) => 'Удалить $n ${_ru(n, 'маску', 'маски', 'масок')}',
      addEmoji: (n) => 'Добавить $n эмодзи',
      removeEmoji: (n) => 'Удалить $n эмодзи',
      addEmojiPacks: (n) =>
          'Добавить $n ${_ru(n, 'набор', 'набора', 'наборов')} эмодзи',
      removeEmojiPacks: (n) =>
          'Удалить $n ${_ru(n, 'набор', 'набора', 'наборов')} эмодзи',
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
      dropAsFiles: 'Перетащите сюда, чтобы отправить без сжатия',
      dropAsMedia: 'Перетащите сюда для быстрой отправки',
      dropAdd: 'Добавить файлы',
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
      libraryMonth: (date) => '${_russianMonths[date.month - 1]} ${date.year}',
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
          '$n ${_ru(n, 'фотография', 'фотографии', 'фотографий')}',
      capturedVideos: (n) => '$n видео',
      capturedMedia: (n) => '$n медиа',
      captionAddPhoto: 'Добавить фото',
      selectedPhotos: (n) =>
          '${_ru(n, 'Выбрана', 'Выбрано', 'Выбрано')} $n '
          '${_ru(n, 'фотография', 'фотографии', 'фотографий')}',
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
      duration: _clockDuration,
      size: (bytes) => _byteSize(bytes, const ['Б', 'КБ', 'МБ', 'ГБ']),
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
      time: _clockTime,
      weekday: (date) =>
          const ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'][date.weekday - 1],
      dayMonth: (date) =>
          '${_twoDigits(date.day)} ${_russianShortMonths[date.month - 1]}',
      fullDate: _numericDate,
      unread: (count) => _ru(
        count,
        '$count непрочитанное сообщение',
        '$count непрочитанных сообщения',
        '$count непрочитанных сообщений',
      ),
      mentioned: 'Упоминание',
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
      photos: (count) =>
          '$count ${_ru(count, 'фотография', 'фотографии', 'фотографий')}',
      media: (count) => '$count медиа',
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
        deleteChatQuestion: (name) =>
            'Вы точно хотите удалить чат с **$name**?',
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
            'Удалить $count ${_ru(count, 'чат', 'чата', 'чатов')}',
        deleteChatsQuestion: 'Вы точно хотите удалить выбранные чаты?',
        deleteForBothSides: 'Удалить у всех, где возможно',
        chatDeleted: 'Чат удалён',
        chatsDeleted: 'Чаты удалены.',
        leftGroup: 'Вы покинули группу.',
        leftChannel: 'Вы покинули канал.',
        undo: 'Отменить',
        notificationsMuted: 'Уведомления выключены',
        notificationsMutedFor: (duration) =>
            'Уведомления выключены на $duration',
        notificationsUnmuted: 'Уведомления включены',
        archived: (count) => count == 1
            ? 'Чат перенесён в архив.'
            : '$count ${_ru(count, 'чат', 'чата', 'чатов')} в архиве.',
        unarchived: (count) => count == 1
            ? 'Чат возвращён из архива.'
            : '$count ${_ru(count, 'чат', 'чата', 'чатов')} возвращено из архива.',
        pinLimitReached: 'Больше нельзя закрепить чаты наверху списка.',
        pinned: (count) => count == 1
            ? 'Чат закреплён'
            : '$count ${_ru(count, 'чат', 'чата', 'чатов')} закреплено',
        unpinned: (count) => count == 1
            ? 'Чат откреплён'
            : '$count ${_ru(count, 'чат', 'чата', 'чатов')} откреплено',
        notifications: 'Уведомления',
        muteForHours: (hours, {asDuration = false}) {
          final duration = '$hours ${_ru(hours, 'час', 'часа', 'часов')}';
          return asDuration ? duration : 'Выключить на $duration';
        },
        muteForDays: (days, {asDuration = false}) {
          final duration = '$days ${_ru(days, 'день', 'дня', 'дней')}';
          return asDuration ? duration : 'Выключить на $duration';
        },
        muteForever: 'Выключить',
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
      manyTyping: (first, second, more) =>
          '$first, $second и ещё $more печатают',
      online: 'в сети',
      lastSeenAt: (time) => 'был(а) в $time',
      lastSeenYesterdayAt: (time) => 'был(а) вчера в $time',
      lastSeenDateAt: (date, time) => 'был(а) $date в $time',
      lastSeenRecently: 'был(а) недавно',
      lastSeenWithinWeek: 'был(а) на этой неделе',
      lastSeenWithinMonth: 'был(а) в этом месяце',
      lastSeenLongAgo: 'был(а) давно',
      members: _russianMembers,
      membersOnline: (count, online) =>
          '${_russianMembers(count)}, $online в сети',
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
          '${_ruCount(messages, 'новое сообщение', 'новых сообщения', 'новых сообщений')} '
          'из ${_ruCount(chats, 'чата', 'чатов', 'чатов')}',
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
      searchResultCount: (count) => switch (_russianPlural(count)) {
        _RussianPlural.one => '$count результат',
        _RussianPlural.few => '$count результата',
        _RussianPlural.many => '$count результатов',
      },
      backspaceAction: 'Удалить',
      variantsAction: 'Показать варианты',
      categoryStripLabel: 'Категории',
      stickerPackStripLabel: 'Наборы стикеров',
    ),
  );
}

enum _RussianPlural { one, few, many }

// CLDR cardinal rules for integers: one for 1, 21, 31 (not 11); few for
// 2-4, 22-24 (not 12-14); many otherwise, zero included.
_RussianPlural _russianPlural(int n) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return _RussianPlural.one;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return _RussianPlural.few;
  }
  return _RussianPlural.many;
}

// The word of [n] in its one / few / many form.
String _ru(int n, String one, String few, String many) =>
    switch (_russianPlural(n)) {
      _RussianPlural.one => one,
      _RussianPlural.few => few,
      _RussianPlural.many => many,
    };

// A playback length as a clock: `1:05`, `1:02:05`.
String _clockDuration(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  if (minutes < 60) return '$minutes:$rest';
  final hours = minutes ~/ 60;
  return '$hours:${(minutes % 60).toString().padLeft(2, '0')}:$rest';
}

// A byte count in [units] (bytes, then kilo, mega and giga): `512 B`,
// `1.2 KB`, `3.4 MB`, `1.25 GB`.
String _byteSize(int bytes, List<String> units) => switch (bytes) {
  < 1024 => '$bytes ${units[0]}',
  < 1024 * 1024 => '${(bytes / 1024).toStringAsFixed(1)} ${units[1]}',
  < 1024 * 1024 * 1024 =>
    '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ${units[2]}',
  _ => '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} ${units[3]}',
};

const _englishMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _russianMonths = [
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

const List<String> _englishShortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _russianShortMonths = [
  'янв.',
  'февр.',
  'мар.',
  'апр.',
  'мая',
  'июн.',
  'июл.',
  'авг.',
  'сент.',
  'окт.',
  'нояб.',
  'дек.',
];

// A send action's words: alone in a direct chat, after the actor's name in a
// group ("Anna is typing"), there in [group]'s wording when it differs
// ("sending a photo", "Anna is sending photo").
SendActionWords _isActing(String words, {String? group}) =>
    (name) => switch (name) {
      final name? => '$name is ${group ?? words}',
      null => words,
    };

// The same, the name right before the words ("Анна печатает").
SendActionWords _acting(String words) =>
    (name) => switch (name) {
      final name? => '$name $words',
      null => words,
    };

String _englishMembers(int count) => count == 1 ? '1 member' : '$count members';

String _russianMembers(int count) =>
    _ru(count, '$count участник', '$count участника', '$count участников');

String _twoDigits(int n) => n.toString().padLeft(2, '0');

// 24-hour "HH:mm", or 12-hour "h:mm AM": the clock words stay English in
// both presets.
String _clockTime(DateTime date, {required bool use24h}) {
  final minutes = _twoDigits(date.minute);
  if (use24h) return '${_twoDigits(date.hour)}:$minutes';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:$minutes ${date.hour < 12 ? 'AM' : 'PM'}';
}

String _numericDate(DateTime date) =>
    '${_twoDigits(date.day)}.${_twoDigits(date.month)}.'
    '${_twoDigits(date.year % 100)}';

/// [count] with the Russian form of its noun: [one] (1, 21), [few] (2–4,
/// 22–24), [many] (the rest, 11–14 among them).
String _ruCount(int count, String one, String few, String many) {
  final tens = count % 100;
  final units = count % 10;
  final word = switch ((tens, units)) {
    (>= 11 && <= 14, _) => many,
    (_, 1) => one,
    (_, >= 2 && <= 4) => few,
    _ => many,
  };
  return '$count $word';
}
