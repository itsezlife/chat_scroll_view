// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Chat Scroll View';

  @override
  String get settingsLanguageSection => 'Language';

  @override
  String settingsLanguage(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'system': 'System',
      'russian': 'Русский',
      'english': 'English',
      'other': '$language',
    });
    return '$_temp0';
  }

  @override
  String panelTabLabel(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'emoji': 'Emoji',
      'stickers': 'Stickers',
      'gif': 'GIF',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String panelCategoryTitle(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'people': 'Smileys & People',
      'nature': 'Animals & Nature',
      'food': 'Food & Drink',
      'travel': 'Travel & Places',
      'activity': 'Activity',
      'objects': 'Objects',
      'symbols': 'Symbols',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get panelRecentlyUsedTitle => 'Recently used';

  @override
  String get panelFavouriteStickersTitle => 'Favorites';

  @override
  String get panelSearchResultsTitle => 'Search results';

  @override
  String get panelSearchHint => 'Search';

  @override
  String get panelSearchEmpty => 'No emoji found';

  @override
  String get panelClearRecentsTitle => 'Clear recent emoji';

  @override
  String get panelClearRecentsMessage =>
      'Do you want to clear all your recent emoji?';

  @override
  String get panelClearAction => 'Clear';

  @override
  String get panelCancelAction => 'Cancel';

  @override
  String get panelCopyAction => 'Copy';

  @override
  String get panelRemoveRecentAction => 'Remove from Recent';

  @override
  String get panelClearRecentAction => 'Clear recent';

  @override
  String get panelColorAllTitle => 'Choose default skin tone';

  @override
  String get panelGifsEmpty => 'No GIFs found';

  @override
  String get panelStickersEmpty => 'No stickers yet';

  @override
  String get panelGifsFailed => 'Couldn\'t load GIFs';

  @override
  String get panelRetryAction => 'Retry';

  @override
  String get panelClearRecentStickersTitle => 'Clear recent stickers';

  @override
  String get panelClearRecentStickersMessage =>
      'Do you want to clear all your recent stickers?';

  @override
  String get panelSendStickerAction => 'Send sticker';

  @override
  String get panelSendEmojiAction => 'Send emoji';

  @override
  String get panelSendGifAction => 'Send GIF';

  @override
  String get panelSendWithoutSoundAction => 'Send without sound';

  @override
  String get panelAddToFavouritesAction => 'Add to Favorites';

  @override
  String get panelRemoveFromFavouritesAction => 'Remove from Favorites';

  @override
  String get panelViewPackAction => 'View pack';

  @override
  String get panelDeleteFromRecentAction => 'Remove from Recent';

  @override
  String get panelCopyEmojiAction => 'Copy emoji';

  @override
  String get panelSaveGifAction => 'Save to GIFs';

  @override
  String get panelDeleteGifAction => 'Delete';

  @override
  String get panelRemovePackAction => 'Remove pack';

  @override
  String panelUnavailableTab(String label) {
    return '$label, not available';
  }

  @override
  String get composerMessageHint => 'Message';

  @override
  String get composerSendAction => 'Send';

  @override
  String get composerConfirmEditAction => 'Save changes';

  @override
  String get composerRecordVoiceAction => 'Record voice message';

  @override
  String get composerAttachAction => 'Attach';

  @override
  String get composerShowPanelAction => 'Show emoji panel';

  @override
  String get composerShowKeyboardAction => 'Show keyboard';

  @override
  String get composerDismissHeaderAction => 'Cancel';

  @override
  String get composerPastePlainAction => 'Paste as plain text';

  @override
  String composerReplyTo(String name) {
    return 'Reply to $name';
  }

  @override
  String get composerEditingMessage => 'Editing message';

  @override
  String composerUnavailableAction(String label) {
    return '$label, not available';
  }

  @override
  String composerSlowModeStarted(String countdown) {
    return 'Slow mode: you can send again in $countdown';
  }

  @override
  String get composerSlowModeEnded => 'You can send a message now';

  @override
  String get draftOptionsLinkTitle => 'Link preview';

  @override
  String get draftOptionsLinkSubtitle => 'You can customize the link';

  @override
  String get draftOptionsMoveUp => 'Move up';

  @override
  String get draftOptionsMoveDown => 'Move down';

  @override
  String get draftOptionsEnlargePhoto => 'Enlarge photo';

  @override
  String get draftOptionsShrinkPhoto => 'Shrink photo';

  @override
  String get draftOptionsEnlargeVideo => 'Enlarge video';

  @override
  String get draftOptionsShrinkVideo => 'Shrink video';

  @override
  String get draftOptionsApplyChanges => 'Apply changes';

  @override
  String get draftOptionsDoNotPreview => 'Do not preview';

  @override
  String get draftOptionsRemovePreview => 'Remove preview';

  @override
  String get draftOptionsChooseLinkHint => 'Click a link to choose';

  @override
  String get draftOptionsSave => 'Save';

  @override
  String get draftOptionsCancel => 'Cancel';

  @override
  String get draftOptionsDismiss => 'Dismiss';

  @override
  String get draftOptionsLoadingPreview => 'Loading preview';

  @override
  String get draftOptionsPreviewLoaded => 'Preview loaded';

  @override
  String get formattingQuoteAction => 'Quote';

  @override
  String get formattingSpoilerAction => 'Spoiler';

  @override
  String get formattingBoldAction => 'Bold';

  @override
  String get formattingItalicAction => 'Italic';

  @override
  String get formattingMonoAction => 'Monospace';

  @override
  String get formattingStrikethroughAction => 'Strikethrough';

  @override
  String get formattingUnderlineAction => 'Underline';

  @override
  String get formattingCreateLinkAction => 'Create link';

  @override
  String get formattingEditLinkAction => 'Edit link';

  @override
  String get formattingRemoveLinkAction => 'Remove link';

  @override
  String get formattingCodeBlockAction => 'Code block';

  @override
  String formattingHeadingAction(int level) {
    return 'Heading $level';
  }

  @override
  String get formattingHorizontalRuleAction => 'Horizontal rule';

  @override
  String get formattingBulletListAction => 'Bulleted list';

  @override
  String get formattingNumberedListAction => 'Numbered list';

  @override
  String get formattingClearFormattingAction => 'Clear formatting';

  @override
  String get formattingMoreAction => 'More';

  @override
  String get formattingBackAction => 'Back';

  @override
  String get formattingBulletListItem => 'Bulleted list item';

  @override
  String formattingNumberedListItem(int number) {
    return 'Numbered list item $number';
  }

  @override
  String get editMenuUndoAction => '&Undo';

  @override
  String get editMenuRedoAction => '&Redo';

  @override
  String get editMenuCutAction => 'Cu&t';

  @override
  String get editMenuCopyAction => '&Copy';

  @override
  String get editMenuPasteAction => '&Paste';

  @override
  String get editMenuDeleteAction => 'Delete';

  @override
  String get editMenuSelectAllAction => 'Select all';

  @override
  String get editMenuFormattingMenu => 'Formatting';

  @override
  String get editMenuBoldAction => 'Bold';

  @override
  String get editMenuItalicAction => 'Italic';

  @override
  String get editMenuUnderlineAction => 'Underline';

  @override
  String get editMenuStrikethroughAction => 'Strikethrough';

  @override
  String get editMenuQuoteAction => 'Quote';

  @override
  String get editMenuMonospaceAction => 'Monospace';

  @override
  String get editMenuSpoilerAction => 'Spoiler';

  @override
  String get editMenuCreateLinkAction => 'Create link';

  @override
  String get editMenuEditLinkAction => 'Edit link';

  @override
  String get editMenuClearFormattingAction => 'Clear formatting';

  @override
  String get editMenuPastePlainAction => 'Paste as plain text';

  @override
  String get editMenuCodeBlockAction => 'Code block';

  @override
  String get editMenuRemoveLinkAction => 'Remove link';

  @override
  String get editMenuBulletListAction => 'Bulleted list';

  @override
  String get editMenuNumberedListAction => 'Numbered list';

  @override
  String get editMenuSpellingMenu => 'Spelling';

  @override
  String get editMenuAddToDictionaryAction => 'Add to dictionary';

  @override
  String get editMenuIgnoreWordAction => 'Ignore word';

  @override
  String get editMenuRemoveFromDictionaryAction => 'Remove from dictionary';

  @override
  String packSheetAddStickers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count stickers',
      one: 'Add sticker',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveStickers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $count stickers',
      one: 'Remove sticker',
    );
    return '$_temp0';
  }

  @override
  String packSheetAddMasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count masks',
      one: 'Add mask',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveMasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $count masks',
      one: 'Remove mask',
    );
    return '$_temp0';
  }

  @override
  String packSheetAddEmoji(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count emoji',
      one: 'Add emoji',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveEmoji(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $count emoji',
      one: 'Remove emoji',
    );
    return '$_temp0';
  }

  @override
  String packSheetAddEmojiPacks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count emoji packs',
      one: 'Add emoji pack',
    );
    return '$_temp0';
  }

  @override
  String packSheetRemoveEmojiPacks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $count emoji packs',
      one: 'Remove emoji pack',
    );
    return '$_temp0';
  }

  @override
  String packSheetEmojiCount(int count) {
    return '$count emoji';
  }

  @override
  String get packSheetAddPackAction => 'Add';

  @override
  String get packSheetRemovePackAction => 'Remove';

  @override
  String get packSheetAddStickersLabel => 'Add stickers';

  @override
  String get packSheetAddEmojiLabel => 'Add emoji';

  @override
  String get packSheetRemoveStickersLabel => 'Remove stickers';

  @override
  String get packSheetRemoveEmojiLabel => 'Remove emoji';

  @override
  String get packSheetCloseAction => 'Close';

  @override
  String get packSheetShareAction => 'Share';

  @override
  String get packSheetCopyLinkAction => 'Copy link';

  @override
  String get packSheetMoreOptionsLabel => 'More options';

  @override
  String get packSheetLinkCopied => 'Link copied to clipboard';

  @override
  String get packSheetStickersNotFound => 'Stickers not found';

  @override
  String get packSheetEmojiNotFound => 'Emoji pack not found.';

  @override
  String get packSheetStickersAdded => 'Stickers added.';

  @override
  String packSheetStickersAddedInfo(String title) {
    return '$title has been added to your stickers.';
  }

  @override
  String get packSheetMasksAdded => 'Masks added.';

  @override
  String packSheetMasksAddedInfo(String title) {
    return '$title has been added to your masks.';
  }

  @override
  String get packSheetEmojiAdded => 'Emoji added.';

  @override
  String packSheetEmojiAddedInfo(String title) {
    return '$title has been added to your emoji packs.';
  }

  @override
  String packSheetEmojiPacksAddedInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count emoji packs have been added to your emoji.',
      one: '1 emoji pack has been added to your emoji.',
    );
    return '$_temp0';
  }

  @override
  String get packSheetStickersRemoved => 'Stickers removed.';

  @override
  String packSheetStickersRemovedInfo(String title) {
    return '$title is no longer in your stickers.';
  }

  @override
  String get packSheetMasksRemoved => 'Masks removed.';

  @override
  String packSheetMasksRemovedInfo(String title) {
    return '$title is no longer in your masks.';
  }

  @override
  String get packSheetEmojiRemoved => 'Emoji removed.';

  @override
  String packSheetEmojiRemovedInfo(String title) {
    return '$title is no longer in your emoji packs.';
  }

  @override
  String packSheetEmojiPacksRemovedInfo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count emoji packs are no longer in your emoji.',
      one: '1 emoji pack is no longer in your emoji.',
    );
    return '$_temp0';
  }

  @override
  String get packSheetStickersArchived => 'Stickers archived.';

  @override
  String packSheetStickersArchivedInfo(String title) {
    return '$title has been moved to your archive.';
  }

  @override
  String get packSheetMasksArchived => 'Masks archived.';

  @override
  String packSheetMasksArchivedInfo(String title) {
    return '$title has been moved to your archive.';
  }

  @override
  String get packSheetEmojiArchived => 'Emoji archived.';

  @override
  String packSheetEmojiArchivedInfo(String title) {
    return '$title has been moved to your archive.';
  }

  @override
  String get packSheetUndoAction => 'Undo';

  @override
  String get bulletinUndoAction => 'Undo';

  @override
  String get bulletinDismissAction => 'Dismiss';

  @override
  String get attachDiscardSelectionTitle => 'Discard selection?';

  @override
  String get attachLibraryHighQuality => 'HD';

  @override
  String get attachDiscardSelectionMessage =>
      'Do you want to close the attach menu?';

  @override
  String get attachDiscardSelectionConfirm => 'Discard';

  @override
  String get attachDiscardSelectionKeep => 'Cancel';

  @override
  String get attachCancelSelectionTitle => 'Cancel selection?';

  @override
  String get attachCancelSelectionConfirm => 'Yes';

  @override
  String get attachCancelSelectionKeep => 'No';

  @override
  String get attachGalleryTab => 'Gallery';

  @override
  String get attachFilesTab => 'File';

  @override
  String get attachPermissionNeeded => 'Access needed';

  @override
  String get attachCaptionPlaceholder => 'Add a caption…';

  @override
  String get attachSendAction => 'Send';

  @override
  String get attachMoreOptions => 'More';

  @override
  String get attachSendSilently => 'Send without sound';

  @override
  String get attachSchedule => 'Schedule message';

  @override
  String get attachSendWhenOnline => 'Send when online';

  @override
  String get attachCaptionAbove => 'Caption above';

  @override
  String get attachCaptionBelow => 'Caption below';

  @override
  String get attachOpenExternal => 'Open in external app';

  @override
  String get attachSendAsFile => 'Send as file';

  @override
  String get attachSendAsFiles => 'Send as files';

  @override
  String get attachSendWithoutGrouping => 'Send without grouping';

  @override
  String get attachEnableSpoiler => 'Hide with spoiler';

  @override
  String get attachDisableSpoiler => 'Remove spoiler';

  @override
  String get attachHighQuality => 'Send in high quality';

  @override
  String get attachStandardQuality => 'Send in standard quality';

  @override
  String get attachSendInHd => 'Send in HD';

  @override
  String get attachLibraryPhoto => 'Photo';

  @override
  String get attachLibraryVideo => 'Video';

  @override
  String get attachLibraryOpen => 'Open';

  @override
  String get attachLibrarySelect => 'Select';

  @override
  String get attachLibraryGif => 'GIF';

  @override
  String get attachLibraryNoAccess => 'Allow access to your photos and videos';

  @override
  String get attachLibraryAllowAccess => 'Allow access';

  @override
  String get attachLibraryEmpty => 'No photos or videos';

  @override
  String get attachChooseFromGallery => 'Choose from gallery';

  @override
  String get attachChooseFromFiles => 'Choose from files';

  @override
  String get attachRecentFiles => 'Recent files';

  @override
  String get attachSendPhoto => 'Send photo';

  @override
  String get attachSendVideo => 'Send video';

  @override
  String get attachSendFile => 'Send file';

  @override
  String get attachSendGif => 'Send GIF';

  @override
  String get attachGroupItems => 'Group items';

  @override
  String get attachSendAsDocuments => 'Send as documents';

  @override
  String get attachRemember => 'Remember';

  @override
  String get attachAddItems => 'Add';

  @override
  String get attachCancelAction => 'Cancel';

  @override
  String get attachDeleteItem => 'Delete';

  @override
  String get attachReplaceItem => 'Replace';

  @override
  String get attachEditItem => 'Edit';

  @override
  String get attachSetTimer => 'Self-destruct timer';

  @override
  String get attachSendAsMedia => 'Send as media';

  @override
  String get attachGroupAll => 'Group all media';

  @override
  String get attachUngroupAll => 'Ungroup all media';

  @override
  String attachPhotosSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos selected',
      one: '1 photo selected',
    );
    return '$_temp0';
  }

  @override
  String attachFilesSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files selected',
      one: '1 file selected',
    );
    return '$_temp0';
  }

  @override
  String attachSendPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Send $count photos',
      one: 'Send 1 photo',
    );
    return '$_temp0';
  }

  @override
  String attachSendVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Send $count videos',
      one: 'Send 1 video',
    );
    return '$_temp0';
  }

  @override
  String attachSendFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Send $count files',
      one: 'Send 1 file',
    );
    return '$_temp0';
  }

  @override
  String get attachAlbumAllMedia => 'Gallery';

  @override
  String get attachAlbumAllPhotos => 'All photos';

  @override
  String get attachAlbumAllVideos => 'All videos';

  @override
  String get attachAlbumCamera => 'Camera';

  @override
  String get attachAlbumFavourites => 'Favorites';

  @override
  String get attachLibraryDeniedTitle => 'Access to media';

  @override
  String get attachLibraryOpenSettings => 'Open settings';

  @override
  String get attachLibraryCamera => 'Camera';

  @override
  String get attachLibraryRestricted => 'Access to your library is restricted';

  @override
  String get attachLibraryLimited =>
      'You have shared only some photos and videos';

  @override
  String get attachLibraryManage => 'Manage';

  @override
  String get attachLibrarySelectMore => 'Select more photos';

  @override
  String get attachLibraryChangeSettings => 'Change settings';

  @override
  String get attachLibraryPartial =>
      'Only selected photos and videos are shared';

  @override
  String get attachLibraryCameraDenied =>
      'Allow access to the camera to take photos';

  @override
  String monthName(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      'january': 'January',
      'february': 'February',
      'march': 'March',
      'april': 'April',
      'may': 'May',
      'june': 'June',
      'july': 'July',
      'august': 'August',
      'september': 'September',
      'october': 'October',
      'november': 'November',
      'december': 'December',
      'other': '$month',
    });
    return '$_temp0';
  }

  @override
  String attachLibraryMonth(String month, String year) {
    return '$month $year';
  }

  @override
  String get attachMediaNotAllowed => 'Sending media is not allowed here';

  @override
  String get attachCaptureClose => 'Close';

  @override
  String get attachCaptureShutter => 'Take photo';

  @override
  String get attachCaptureSwitchCamera => 'Switch camera';

  @override
  String get attachCaptureFlash => 'Flash';

  @override
  String get attachCaptureVideoNotAllowed => 'Videos can\'t be sent here';

  @override
  String get attachCaptureVideoMode => 'Video';

  @override
  String get attachCapturePhotoMode => 'Photo';

  @override
  String get attachCaptureMicrophoneDenied =>
      'Allow the microphone in Settings to record video';

  @override
  String attachCapturedPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String attachCapturedVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
    );
    return '$_temp0';
  }

  @override
  String attachCapturedMedia(int count) {
    return '$count media';
  }

  @override
  String get attachCaptionAddPhoto => 'Add photo';

  @override
  String attachSelectedPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos selected',
      one: '1 photo selected',
    );
    return '$_temp0';
  }

  @override
  String attachSelectedVideos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos selected',
      one: '1 video selected',
    );
    return '$_temp0';
  }

  @override
  String attachSelectedMedia(int count) {
    return '$count media selected';
  }

  @override
  String get attachSelectionPreviewTitle => 'Message preview';

  @override
  String get attachCloseSheet => 'Close';

  @override
  String get mediaPhotoKind => 'Photo';

  @override
  String get mediaVideoKind => 'Video';

  @override
  String get mediaAnimationKind => 'GIF';

  @override
  String get mediaFileKind => 'File';

  @override
  String byteSize(String unit, String value) {
    String _temp0 = intl.Intl.selectLogic(unit, {
      'b': '$value B',
      'kb': '$value KB',
      'mb': '$value MB',
      'gb': '$value GB',
      'other': '$value',
    });
    return '$_temp0';
  }

  @override
  String get mediaDownloading => 'Downloading';

  @override
  String mediaDownloadingPercent(int percent) {
    return 'Downloading, $percent%';
  }

  @override
  String get mediaDownloadAction => 'Download';

  @override
  String get mediaCancelDownloadAction => 'Cancel download';

  @override
  String get mediaOptionsAction => 'More options';

  @override
  String get mediaPagePreview => 'Page preview';

  @override
  String get mediaFileDownload => 'DOWNLOAD';

  @override
  String get mediaFileOpenWith => 'OPEN WITH';

  @override
  String get mediaFileCancel => 'CANCEL';

  @override
  String get connectionWaitingForNetwork => 'Waiting for network…';

  @override
  String get connectionConnecting => 'Connecting…';

  @override
  String get connectionUpdating => 'Updating…';

  @override
  String get chatListDraft => 'Draft';

  @override
  String get chatListYou => 'You';

  @override
  String get chatListArchivedChats => 'Archived chats';

  @override
  String get chatListLoadMoreFailed => 'Couldn\'t load chats';

  @override
  String get chatListRetry => 'Retry';

  @override
  String weekdayShort(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      'monday': 'Mon',
      'tuesday': 'Tue',
      'wednesday': 'Wed',
      'thursday': 'Thu',
      'friday': 'Fri',
      'saturday': 'Sat',
      'sunday': 'Sun',
      'other': '$weekday',
    });
    return '$_temp0';
  }

  @override
  String monthShort(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      'january': 'Jan',
      'february': 'Feb',
      'march': 'Mar',
      'april': 'Apr',
      'may': 'May',
      'june': 'Jun',
      'july': 'Jul',
      'august': 'Aug',
      'september': 'Sep',
      'october': 'Oct',
      'november': 'Nov',
      'december': 'Dec',
      'other': '$month',
    });
    return '$_temp0';
  }

  @override
  String chatListDayMonth(String day, String month) {
    return '$month $day';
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
      other: '$count unread messages',
      one: '1 unread message',
    );
    return '$_temp0';
  }

  @override
  String get chatListMentioned => 'Mentioned';

  @override
  String get chatListReacted => 'Unread reactions';

  @override
  String get chatListMarkedUnread => 'Marked as unread';

  @override
  String get chatListPinned => 'Pinned';

  @override
  String get chatListMuted => 'Muted';

  @override
  String get chatListSending => 'Sending';

  @override
  String get chatListSent => 'Sent';

  @override
  String get chatListRead => 'Read';

  @override
  String get chatListFailed => 'Not sent';

  @override
  String get chatListPhoto => 'Photo';

  @override
  String get chatListVideo => 'Video';

  @override
  String get chatListGif => 'GIF';

  @override
  String get chatListSticker => 'Sticker';

  @override
  String get chatListFile => 'File';

  @override
  String get chatListVoice => 'Voice message';

  @override
  String get chatListRoundVideo => 'Video message';

  @override
  String get chatListLocation => 'Location';

  @override
  String get chatListContact => 'Contact';

  @override
  String get chatListAlbum => 'Album';

  @override
  String chatListPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String chatListMedia(int count) {
    return '$count media';
  }

  @override
  String get chatListHeaderTitle => 'Chats';

  @override
  String get chatListHeaderSearch => 'Search';

  @override
  String get chatListHeaderMoreOptions => 'More options';

  @override
  String get chatListHeaderSettings => 'Settings';

  @override
  String get chatListFolderAllChats => 'All chats';

  @override
  String get chatListFolderAll => 'All';

  @override
  String get chatListFolderReorder => 'Reorder';

  @override
  String get chatListFolderEditFolder => 'Edit folder';

  @override
  String get chatListFolderEditFolders => 'Edit folders';

  @override
  String get chatListFolderMuteAll => 'Mute all';

  @override
  String get chatListFolderUnmuteAll => 'Unmute all';

  @override
  String get chatListFolderMarkAllAsRead => 'Mark all as read';

  @override
  String get chatListFolderDelete => 'Delete';

  @override
  String get chatListFolderDeleteTitle => 'Delete folder';

  @override
  String get chatListFolderDeleteQuestion =>
      'Are you sure you want to delete this folder?';

  @override
  String get chatListFolderDone => 'Done';

  @override
  String get chatListFolderRemove => 'Remove folder';

  @override
  String get chatListFolderEmptyTitle => 'No chats found';

  @override
  String get chatListFolderEmptyMessage =>
      'No chats currently belong to this folder.';

  @override
  String get chatListFolderAddToFolder => 'Add to folder';

  @override
  String chatListFolderAddedChat(String folder) {
    return 'Chat added to $folder';
  }

  @override
  String chatListFolderAddedChats(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats added to $folder',
      one: '1 chat added to $folder',
    );
    return '$_temp0';
  }

  @override
  String get chatListFolderFolderLimit =>
      'You have reached the limit of folders.';

  @override
  String get chatListFolderChatLimit => 'This folder can\'t have more chats.';

  @override
  String get chatListSwipeArchive => 'Archive';

  @override
  String get chatListSwipeUnarchive => 'Unarchive';

  @override
  String get chatListSwipePin => 'Pin';

  @override
  String get chatListSwipeUnpin => 'Unpin';

  @override
  String get chatListSwipeRead => 'Read';

  @override
  String get chatListSwipeUnread => 'Unread';

  @override
  String get chatListSwipeMute => 'Mute';

  @override
  String get chatListSwipeUnmute => 'Unmute';

  @override
  String get chatListSwipeDelete => 'Delete';

  @override
  String get chatListSwipeHideArchive => 'Hide';

  @override
  String get chatListSwipePinArchive => 'Pin';

  @override
  String get chatListActionMarkAsRead => 'Mark as read';

  @override
  String get chatListActionMarkAsUnread => 'Mark as unread';

  @override
  String get chatListActionPin => 'Pin';

  @override
  String get chatListActionUnpin => 'Unpin';

  @override
  String get chatListActionMute => 'Mute';

  @override
  String get chatListActionUnmute => 'Unmute';

  @override
  String get chatListActionArchive => 'Archive';

  @override
  String get chatListActionUnarchive => 'Unarchive';

  @override
  String get chatListActionDelete => 'Delete';

  @override
  String get chatListActionCancel => 'Cancel';

  @override
  String get chatListActionClearSelection => 'Clear selection';

  @override
  String get chatListActionDeleteChatTitle => 'Delete chat';

  @override
  String chatListActionDeleteChatQuestion(String name) {
    return 'Are you sure you want to delete the chat with **$name**?';
  }

  @override
  String get chatListActionDeleteSavedQuestion =>
      'Are you sure you want to delete **Saved Messages**?';

  @override
  String chatListActionAlsoDeleteFor(String name) {
    return 'Also delete for $name';
  }

  @override
  String get chatListActionDeleteChatButton => 'Delete chat';

  @override
  String get chatListActionLeaveGroupTitle => 'Leave group';

  @override
  String chatListActionDeleteAndLeaveGroupQuestion(String title) {
    return 'Are you sure you want to delete and leave the group **$title**?';
  }

  @override
  String get chatListActionLeaveChannelTitle => 'Leave channel';

  @override
  String chatListActionLeaveChannelQuestion(String title) {
    return 'Are you sure you want to leave **$title**?';
  }

  @override
  String get chatListActionLeaveChannelButton => 'Leave channel';

  @override
  String chatListActionDeleteChatsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count chats',
      one: 'Delete 1 chat',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionDeleteChatsQuestion =>
      'Are you sure you want to delete the selected chats?';

  @override
  String get chatListActionDeleteForBothSides =>
      'Delete for everyone where possible';

  @override
  String get chatListActionChatDeleted => 'Chat deleted';

  @override
  String get chatListActionChatsDeleted => 'Chats deleted.';

  @override
  String get chatListActionLeftGroup => 'You left the group.';

  @override
  String get chatListActionLeftChannel => 'You left the channel.';

  @override
  String get chatListActionUndo => 'Undo';

  @override
  String get chatListActionNotificationsMuted => 'Notifications muted';

  @override
  String chatListActionNotificationsMutedFor(String duration) {
    return 'Notifications muted for $duration';
  }

  @override
  String get chatListActionNotificationsUnmuted => 'Notifications unmuted';

  @override
  String get chatListActionChatArchived => 'Chat archived.';

  @override
  String chatListActionChatsArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats archived.',
      one: '1 chat archived.',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionChatUnarchived => 'Chat unarchived.';

  @override
  String chatListActionChatsUnarchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats unarchived.',
      one: '1 chat unarchived.',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionPinLimitReached =>
      'You can\'t pin any more chats to the top.';

  @override
  String get chatListActionChatPinned => 'Chat pinned';

  @override
  String chatListActionChatsPinned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats pinned',
      one: '1 chat pinned',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionChatUnpinned => 'Chat unpinned';

  @override
  String chatListActionChatsUnpinned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats unpinned',
      one: '1 chat unpinned',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionNotifications => 'Notifications';

  @override
  String durationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String chatListActionMuteFor(String duration) {
    return 'Mute for $duration';
  }

  @override
  String durationDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get chatListActionMuteForever => 'Mute forever';

  @override
  String get chatListArchiveMarkAllAsRead => 'Mark all as read';

  @override
  String get chatListArchiveHide => 'Hide above the list';

  @override
  String get chatListArchivePin => 'Pin in the list';

  @override
  String get chatListArchiveHidden => 'Archive hidden';

  @override
  String get chatListArchiveHiddenHint => 'Swipe down to see the archive.';

  @override
  String get chatListArchiveHiddenInMenu =>
      'You can open the archive from the menu.';

  @override
  String get chatListArchivePinned => 'Archive pinned';

  @override
  String get chatListArchivePullDown => 'Swipe down for archive';

  @override
  String get chatListArchiveRelease => 'Release for archive';

  @override
  String get chatListArchiveSwipeToHide =>
      'Hide the archive by swiping left on it.';

  @override
  String get chatListArchiveHelpTitle => 'This is your archive';

  @override
  String get chatListArchiveHelpSubtitle =>
      'Archived chats stay in the archive when new messages arrive.';

  @override
  String get chatListArchiveHelpArchivedTitle => 'Archived chats';

  @override
  String get chatListArchiveHelpArchivedText =>
      'Swipe left on a chat to move it into the archive or back.';

  @override
  String get chatListArchiveHelpHidingTitle => 'Hiding the archive';

  @override
  String get chatListArchiveHelpHidingText =>
      'Swipe left on the archive to hide it from the main screen.';

  @override
  String get chatListArchiveHelpDone => 'Got it';

  @override
  String presenceAction(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'typing': 'typing',
      'recordingVoice': 'recording a voice message',
      'recordingRound': 'recording a video message',
      'uploadingPhoto': 'sending a photo',
      'uploadingVideo': 'sending a video',
      'uploadingFile': 'sending a file',
      'uploadingAudio': 'sending audio',
      'uploadingRound': 'sending a video',
      'choosingSticker': 'choosing a sticker',
      'choosingLocation': 'selecting a location to share',
      'choosingContact': 'selecting a contact to share',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String presenceActionOf(String action, String name) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'typing': '$name is typing',
      'recordingVoice': '$name is recording a voice message',
      'recordingRound': '$name is recording a video message',
      'uploadingPhoto': '$name is sending photo',
      'uploadingVideo': '$name is sending video',
      'uploadingFile': '$name is sending file',
      'uploadingAudio': '$name is sending audio',
      'uploadingRound': '$name is sending video',
      'choosingSticker': '$name is choosing a sticker',
      'choosingLocation': '$name is selecting location to share',
      'choosingContact': '$name is selecting contact to share',
      'other': '$name',
    });
    return '$_temp0';
  }

  @override
  String presenceTwoTyping(String first, String second) {
    return '$first, $second are typing';
  }

  @override
  String presenceManyTyping(String first, String second, int more) {
    return '$first, $second and $more more are typing';
  }

  @override
  String get presenceOnline => 'online';

  @override
  String presenceLastSeenAt(String time) {
    return 'last seen at $time';
  }

  @override
  String presenceLastSeenYesterdayAt(String time) {
    return 'last seen yesterday at $time';
  }

  @override
  String presenceLastSeenDateAt(String date, String time) {
    return 'last seen $date at $time';
  }

  @override
  String get presenceLastSeenRecently => 'last seen recently';

  @override
  String get presenceLastSeenWithinWeek => 'last seen within a week';

  @override
  String get presenceLastSeenWithinMonth => 'last seen within a month';

  @override
  String get presenceLastSeenLongAgo => 'last seen a long time ago';

  @override
  String presenceMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String presenceMembersOnline(String members, int online) {
    return '$members, $online online';
  }

  @override
  String get presenceOnlineLabel => 'Online';

  @override
  String get presenceLastSeenPrivacyTitle => 'Last seen & online';

  @override
  String get presenceLastSeenPrivacyQuestion =>
      'Who can see your last seen time?';

  @override
  String presenceLastSeenAudience(String who) {
    String _temp0 = intl.Intl.selectLogic(who, {
      'nobody': 'Nobody',
      'other': 'Everybody',
    });
    return '$_temp0';
  }

  @override
  String get presenceLastSeenMyContacts => 'My contacts';

  @override
  String get presenceLastSeenPrivacyInfo =>
      'You won\'t see the last seen time and online status of people you don\'t share yours with. An approximate time will be shown instead (recently, within a week, within a month).';

  @override
  String get notificationNewMessage => 'New message';

  @override
  String get notificationReply => 'Reply';

  @override
  String notificationSummary(String messages, String chats) {
    return '$messages from $chats';
  }

  @override
  String notificationNewMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new messages',
      one: '1 new message',
    );
    return '$_temp0';
  }

  @override
  String notificationFromChats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats',
      one: '1 chat',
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
  String get notificationPrivateChats => 'Private chats';

  @override
  String get notificationGroups => 'Groups';

  @override
  String get notificationChannels => 'Channels';

  @override
  String get notificationInApp => 'In-app notifications';

  @override
  String get notificationOther => 'Other';

  @override
  String get notificationBannerHint => 'Opens the chat';

  @override
  String get reactionPicker => 'Reactions';

  @override
  String get reactionExpand => 'More reactions';

  @override
  String get reactionRecentlyUsed => 'Recently used';

  @override
  String get reactionPopular => 'Popular';

  @override
  String get reactionNothingFound => 'No reactions found';

  @override
  String reactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reactions',
      one: '1 reaction',
    );
    return '$_temp0';
  }

  @override
  String get reactionEveryone => 'Everyone';

  @override
  String get reactionBack => 'Back';

  @override
  String get suggestionsSlow => 'Looking…';

  @override
  String get suggestionsFailed => 'Couldn\'t load. Tap to retry';

  @override
  String get reactionLoadFailed => 'Couldn\'t load. Tap to retry';

  @override
  String reactionTodayAt(String time) {
    return 'today at $time';
  }

  @override
  String reactionYesterdayAt(String time) {
    return 'yesterday at $time';
  }

  @override
  String reactionDateAt(String date, String time) {
    return '$date at $time';
  }

  @override
  String reactionUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread reactions',
      one: '1 unread reaction',
    );
    return '$_temp0';
  }

  @override
  String get reactionReadAll => 'Read all reactions';

  @override
  String reactorMember(int id) {
    return 'Member $id';
  }

  @override
  String reactorProfile(String name) {
    return 'Profile: $name';
  }

  @override
  String get reactorOwnName => 'Me';

  @override
  String get reactorPeerName => 'The other person';

  @override
  String get semanticsPanelOpened => 'Panel opened';

  @override
  String get semanticsPanelClosed => 'Panel closed';

  @override
  String semanticsPageSelected(String label) {
    return '$label selected';
  }

  @override
  String get semanticsSearchFieldLabel => 'Search';

  @override
  String semanticsSearchResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
      zero: 'No results',
    );
    return '$_temp0';
  }

  @override
  String get semanticsBackspaceAction => 'Delete';

  @override
  String get semanticsVariantsAction => 'Show variants';

  @override
  String get semanticsCategoryStripLabel => 'Categories';

  @override
  String get semanticsStickerPackStripLabel => 'Sticker packs';

  @override
  String semanticsReactionChip(String reaction, int count, String mine) {
    String _temp0 = intl.Intl.selectLogic(mine, {
      'true': 'reaction $reaction, $count, chosen by you',
      'other': 'reaction $reaction, $count',
    });
    return '$_temp0';
  }

  @override
  String semanticsReactionChipCustom(int count, String mine) {
    String _temp0 = intl.Intl.selectLogic(mine, {
      'true': 'custom reaction, $count, chosen by you',
      'other': 'custom reaction, $count',
    });
    return '$_temp0';
  }

  @override
  String get bulletinFavouriteAdded => 'Sticker was added to Favorites';

  @override
  String get bulletinFavouriteRemoved => 'Sticker was removed from Favorites';

  @override
  String get bulletinRecentRemoved => 'Sticker was removed from Recent';

  @override
  String bulletinFavouritesLimit(int count) {
    return 'Limit of $count Stickers Reached';
  }

  @override
  String get bulletinFavouriteReplaced =>
      'An older sticker was replaced with this one.';

  @override
  String bulletinGifsLimit(int count) {
    return 'Limit of $count GIFs Reached';
  }

  @override
  String get bulletinGifReplaced => 'An older GIF was replaced with this one.';

  @override
  String get bulletinGifSaved => 'Added to saved GIFs';

  @override
  String bulletinCopied(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'messages': 'Message copied to clipboard.',
      'code': 'Code copied to clipboard',
      'link': 'Link copied to clipboard',
      'other': 'Text copied to clipboard',
    });
    return '$_temp0';
  }

  @override
  String get bulletinFormatOffer => 'Apply formatting';

  @override
  String bulletinNotSent(String reason) {
    String _temp0 = intl.Intl.selectLogic(reason, {
      'empty': 'Not sent: nothing to send',
      'captionTooLong': 'Not sent: the caption is too long',
      'timerWithSchedule': 'Not sent: media with a timer cannot be scheduled',
      'scheduleNotAllowed':
          'Not sent: scheduled messages are not available here',
      'other': 'Not sent',
    });
    return '$_temp0';
  }

  @override
  String get bulletinEditFailed => 'Sorry, you can\'t edit this message.';

  @override
  String denialSubject(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'sendText': 'sending messages',
      'sendPhoto': 'sending photos',
      'sendVideo': 'sending videos',
      'sendAnimation': 'sending GIFs',
      'sendFile': 'sending files',
      'sendAudio': 'sending music',
      'sendVoice': 'sending voice messages',
      'sendRoundVideo': 'sending video messages',
      'sendSticker': 'sending stickers',
      'sendLinkPreview': 'sending link previews',
      'sendPoll': 'sending polls',
      'sendInline': 'sending inline results',
      'sendNow': 'sending now',
      'copy': 'copying',
      'forward': 'forwarding',
      'save': 'saving',
      'editText': 'editing messages',
      'editMedia': 'changing a message\'\'s media',
      'react': 'reacting',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String denialEveryone(String subject) {
    return 'The admins of this chat have turned off $subject.';
  }

  @override
  String denialRestricted(String subject) {
    return 'The admins of this chat have restricted you from $subject.';
  }

  @override
  String denialRestrictedUntil(String subject, String until) {
    return 'The admins of this chat have restricted you from $subject until $until.';
  }

  @override
  String denialUnlockable(String kind, String subject) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'boost': 'Boost this chat to unlock $subject.',
      'other': 'You can lift the restriction on $subject.',
    });
    return '$_temp0';
  }

  @override
  String denialUnavailable(String subject) {
    return 'This chat doesn\'t allow $subject.';
  }

  @override
  String denialReaction(String denial) {
    String _temp0 = intl.Intl.selectLogic(denial, {
      'off': 'Reactions are turned off in this chat.',
      'notInChatList': 'This chat does not allow this reaction.',
      'customUnavailable':
          'Reactions from emoji packs are not available to you.',
      'distinctLimit':
          'This message has as many different reactions as it can hold.',
      'other': 'You cannot react in this chat.',
    });
    return '$_temp0';
  }

  @override
  String get denialReadOnly => 'Only admins can post in this channel.';

  @override
  String get denialJoin => 'Join the chat to write here.';

  @override
  String get denialRequestToJoin => 'Ask to join the chat to write here.';

  @override
  String get denialRemoved => 'You are no longer in this chat.';

  @override
  String denialSlowModeWait(String countdown) {
    return 'Slow mode is on. You can send again in $countdown.';
  }

  @override
  String get denialSlowModePending =>
      'Slow mode: wait until your last message is sent.';

  @override
  String denialUnlockAction(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'boost': 'Boost to lift',
      'other': 'Unlock',
    });
    return '$_temp0';
  }

  @override
  String saveLabel(String label) {
    String _temp0 = intl.Intl.selectLogic(label, {
      'saveToGallery': 'Save to Gallery',
      'saveToDownloads': 'Save to Downloads',
      'saveImage': 'Save Image',
      'saveVideo': 'Save Video',
      'saveGif': 'Save GIF',
      'saveToFiles': 'Save to Files',
      'saveImageAs': 'Save Image As…',
      'saveAs': 'Save As',
      'other': 'Save',
    });
    return '$_temp0';
  }

  @override
  String get saveProgress => 'Loading…';

  @override
  String get saveCancel => 'Cancel';

  @override
  String get saveDownloadsLink => 'Downloads';

  @override
  String saveOneToGallery(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Photo saved to gallery',
      'video': 'Video saved to gallery',
      'animation': 'GIF saved to gallery',
      'other': '1 item saved to gallery',
    });
    return '$_temp0';
  }

  @override
  String saveManyToGallery(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos saved to gallery',
      one: '1 photo saved to gallery',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos saved to gallery',
      one: '1 video saved to gallery',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count GIFs saved to gallery',
      one: '1 GIF saved to gallery',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items saved to gallery',
      one: '1 item saved to gallery',
    );
    String _temp4 = intl.Intl.selectLogic(kind, {
      'photo': '$_temp0',
      'video': '$_temp1',
      'animation': '$_temp2',
      'other': '$_temp3',
    });
    return '$_temp4';
  }

  @override
  String saveOneToDownloads(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Photo saved to Downloads.',
      'video': 'Video saved to Downloads.',
      'animation': 'GIF saved to Downloads.',
      'other': 'File saved to Downloads.',
    });
    return '$_temp0';
  }

  @override
  String saveManyToDownloads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0 saved to Downloads.';
  }

  @override
  String saveFailed(String failure) {
    String _temp0 = intl.Intl.selectLogic(failure, {
      'accessDenied':
          'The app needs storage access to save photos, videos and files. Allow it in Settings.',
      'noSpace': 'Not enough space to save.',
      'unsupportedFormat': 'This file can\'t be saved there.',
      'notDownloaded':
          'Couldn\'t download the file. Check the connection and try again.',
      'notFound': 'The file is no longer on this device.',
      'other': 'Couldn\'t save. Try again later.',
    });
    return '$_temp0';
  }

  @override
  String fileNoHandler(String mimeType) {
    return 'No app on this device opens files of type “$mimeType”. Install one to open it.';
  }

  @override
  String get fileMissing => 'The file is no longer on this device.';

  @override
  String get fileOpenFailed => 'Couldn\'t open the file.';

  @override
  String get fileShareFailed => 'Couldn\'t share the file.';

  @override
  String packRemoveQuestion(String title) {
    return 'Remove “$title”?';
  }

  @override
  String get packRemoveAction => 'Remove';

  @override
  String get packRemoveCancel => 'Cancel';

  @override
  String get transferTitle => 'Sending media';

  @override
  String get transferText => 'Sending continues in the background.';

  @override
  String get transferCancelAll => 'Cancel all';

  @override
  String transferUploadsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count uploads left',
      one: '1 upload left',
    );
    return '$_temp0';
  }

  @override
  String get sourceLostTitle => 'File unavailable';

  @override
  String get sourceLostMessage =>
      'The page was reloaded and the file is no longer available. Choose it again to send the message.';

  @override
  String get sourceLostPickFile => 'Choose file';

  @override
  String get sourceLostCancel => 'Cancel';

  @override
  String get notificationPromptTitle => 'Turn on notifications';

  @override
  String get notificationPromptMessage =>
      'Allow notifications to follow photos and videos being sent while the app is in the background.';

  @override
  String get notificationPromptProceed => 'Continue';

  @override
  String get notificationPromptSettings => 'Settings';

  @override
  String get notificationPromptLater => 'Not now';

  @override
  String deliveryStatus(String glyph) {
    String _temp0 = intl.Intl.selectLogic(glyph, {
      'sending': 'Sending',
      'notSent': 'Not sent',
      'other': 'Sent',
    });
    return '$_temp0';
  }

  @override
  String get deliveryRetry => 'Retry';

  @override
  String get deliveryRetryHint =>
      'The message was not sent. Retry or delete it.';

  @override
  String attachCaptionOver(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters',
      one: '1 character',
    );
    return 'The caption is $_temp0 too long';
  }

  @override
  String attachTooMany(int limit) {
    return 'You can select up to $limit';
  }

  @override
  String get attachKindNotAllowed => 'Files of this kind can\'t be sent here';

  @override
  String attachFileOverLimit(int megabytes) {
    return 'The file is larger than $megabytes MB';
  }

  @override
  String get attachFileTooLarge => 'The file is too large';

  @override
  String get attachEmptyFile => 'The file is empty';

  @override
  String get attachSlowModeAlbum =>
      'In slow mode you can send one album at a time';

  @override
  String get dayToday => 'Today';

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String monthOfDay(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      'january': 'January',
      'february': 'February',
      'march': 'March',
      'april': 'April',
      'may': 'May',
      'june': 'June',
      'july': 'July',
      'august': 'August',
      'september': 'September',
      'october': 'October',
      'november': 'November',
      'december': 'December',
      'other': '$month',
    });
    return '$_temp0';
  }

  @override
  String dayOfYear(int day, String month) {
    return '$month $day';
  }

  @override
  String dayOfOtherYear(int day, String month, String year) {
    return '$month $day, $year';
  }

  @override
  String get unreadMessages => 'Unread messages';

  @override
  String messageMenuLabel(String label) {
    String _temp0 = intl.Intl.selectLogic(label, {
      'retry': 'Retry',
      'reply': 'Reply',
      'copy': 'Copy',
      'copySelectedMessages': 'Copy Selected as Text',
      'copySelectedText': 'Copy Selected Text',
      'copyLink': 'Copy link',
      'copyCode': 'Copy code',
      'addFavourite': 'Add to Favorites',
      'deleteFavourite': 'Delete from Favorites',
      'removeFavourite': 'Remove from Favorites',
      'addToStickers': 'Add to Stickers',
      'addStickers': 'Add stickers',
      'viewStickerSet': 'View sticker set',
      'viewPack': 'View Pack',
      'saveToGifs': 'Save to GIFs',
      'saveGif': 'Save GIF',
      'saveTone': 'Save for Notifications',
      'edit': 'Edit',
      'pin': 'Pin',
      'forward': 'Forward',
      'forwardSelected': 'Forward Selected',
      'cancelSending': 'Cancel sending',
      'cancelSendingTitled': 'Cancel Sending',
      'cancelUpload': 'Cancel upload',
      'cancelEditing': 'Cancel editing',
      'cancelEditingTitled': 'Cancel Editing',
      'delete': 'Delete',
      'deleteSelected': 'Delete Selected',
      'selectMessage': 'Select',
      'selectUpTo': 'Select up to this message',
      'clearSelection': 'Clear Selection',
      'messageLogs': 'Logs of this message',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String mediaActionLabel(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'saveToGallery': 'Save to Gallery',
      'saveToDownloads': 'Save to Downloads',
      'saveAs': 'Save As…',
      'showInFolder': 'Show in Folder',
      'copyImage': 'Copy Image',
      'copyFileName': 'Copy File Name',
      'share': 'Share',
      'cancelDownload': 'Cancel Download',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String emojiFromPack(String pack) {
    return 'This message contains emoji from $pack pack.';
  }

  @override
  String emojiFromPacks(String packs) {
    return 'This message contains emoji from $packs.';
  }

  @override
  String emojiPacksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Packs',
      one: '1 Pack',
    );
    return '$_temp0';
  }

  @override
  String notBuilt(String feature) {
    String _temp0 = intl.Intl.selectLogic(feature, {
      'forward': 'forwarding',
      'reply': 'replying',
      'pin': 'pinning',
      'delete': 'deleting from here',
      'share': 'sharing',
      'copyImage': 'copying an image',
      'voice': 'voice messages',
      'downloads': 'opening Downloads',
      'pageInPlace': 'opening a page in place',
      'pastedMedia': 'sending pasted media',
      'emojiEffect': 'sending an emoji effect to the other side',
      'other': 'this',
    });
    return 'Not built yet: $_temp0';
  }

  @override
  String get actionBack => 'Back';

  @override
  String get actionSearch => 'Search';

  @override
  String get actionClear => 'Clear';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionSend => 'Send';

  @override
  String get actionRetry => 'Retry';

  @override
  String get actionCopy => 'Copy';

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionSelectText => 'Select text';

  @override
  String get actionPaste => 'Paste';

  @override
  String get actionMoreOptions => 'More options';

  @override
  String get actionCloseMenu => 'Close menu';

  @override
  String get actionClearSelection => 'Clear selection';

  @override
  String get actionCloseSearch => 'Close search';

  @override
  String get actionSearchDown => 'Search down';

  @override
  String get actionSearchUp => 'Search up';

  @override
  String get pageSettings => 'Settings';

  @override
  String get pageDebugTools => 'Debug tools';

  @override
  String linkOpen(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'mention': 'Open profile',
      'username': 'Open profile',
      'hashtag': 'Search hashtag',
      'web': 'Open link',
      'other': 'Open',
    });
    return '$_temp0';
  }

  @override
  String linkCopy(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'mention': 'Copy mention',
      'username': 'Copy mention',
      'hashtag': 'Copy hashtag',
      'other': 'Copy link URL',
    });
    return '$_temp0';
  }

  @override
  String linkNotice(String kind, String target) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'web': 'Opening: $target',
      'mention': 'Mention: $target',
      'username': 'Username: $target',
      'hashtag': 'Hashtag: $target',
      'other': 'Link: $target',
    });
    return '$_temp0';
  }

  @override
  String noticeUserProfile(String name) {
    return 'User Profile: $name';
  }

  @override
  String noticeUserProfileOf(String name, String id) {
    return 'User Profile: $name (id $id)';
  }

  @override
  String noticeResolvingUsername(String name) {
    return 'Resolving username: $name';
  }

  @override
  String noticeSearchHashtag(String tag) {
    return 'Search: #$tag';
  }

  @override
  String get noticeFileNameCopied => 'File name copied';

  @override
  String pastedMediaTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Send $count items',
      one: 'Send 1 item',
    );
    return '$_temp0';
  }

  @override
  String get pastedMediaImage => 'image';

  @override
  String get chatFallbackTitle => 'Chat';

  @override
  String chatMessagesSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String chatSubscribers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subscribers',
      one: '1 subscriber',
    );
    return '$_temp0';
  }

  @override
  String chatSearchPlace(int place, int count) {
    return '$place of $count';
  }

  @override
  String get chatSearchEmpty => 'No results';

  @override
  String get messageEdited => 'edited';

  @override
  String messageEditedAt(String time) {
    return 'edited $time';
  }

  @override
  String get messageForwardedFrom => 'Forwarded from';

  @override
  String messageNumber(int id) {
    return 'Message #$id';
  }

  @override
  String get messagesEmptyTitle => 'No messages yet';

  @override
  String get messagesEmptyHint => 'Start the conversation below.';

  @override
  String messagesFailed(int first, int last) {
    return 'Failed to load messages $first–$last';
  }

  @override
  String messagesFailedAgain(int first, int last, int attempt) {
    return 'Failed to load messages $first–$last (attempt $attempt)';
  }

  @override
  String get backendUnavailable => 'Backend unavailable';

  @override
  String get chatOpening => 'Loading messages';

  @override
  String get chatOpenFailed => 'Couldn\'t open the chat';

  @override
  String get chatOpenFailedHint => 'Check the connection and try again.';

  @override
  String get appStartFailed => 'The app could not start';

  @override
  String get actionSave => 'Save';

  @override
  String get actionClose => 'Close';

  @override
  String get actionRename => 'Rename';

  @override
  String get actionRemove => 'Remove';

  @override
  String get actionReset => 'Reset';

  @override
  String get pageFolders => 'Folders';

  @override
  String get pageFolderName => 'Folder name';

  @override
  String get pageContacts => 'Contacts';

  @override
  String get pageLogs => 'Logs';

  @override
  String get pageNotes => 'Notes';

  @override
  String folderPreset(String preset) {
    String _temp0 = intl.Intl.selectLogic(preset, {
      'personal': 'Personal',
      'groups': 'Groups',
      'channels': 'Channels',
      'unread': 'Unread',
      'other': '$preset',
    });
    return '$_temp0';
  }

  @override
  String folderKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'contacts': 'contacts',
      'nonContacts': 'non-contacts',
      'groups': 'groups',
      'channels': 'channels',
      'bots': 'bots',
      'other': '$kind',
    });
    return '$_temp0';
  }

  @override
  String get folderAllChats => 'All chats';

  @override
  String get folderUnreadOnly => 'unread only';

  @override
  String folderChatsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count added',
    );
    return '$_temp0';
  }

  @override
  String get foldersSection => 'My folders';

  @override
  String get foldersHint =>
      'Hold a folder by its handle to move it. The order is the tabs\' order over the chat list.';

  @override
  String get foldersNotChanged => 'Couldn\'t change the folders. Try again.';

  @override
  String get folderCreate => 'Create folder';

  @override
  String get folderFromPreset => 'From a preset';

  @override
  String get foldersPeopleSection => 'People';

  @override
  String get foldersPeopleHint =>
      'Who is a contact decides which direct chats the folders of contacts and non-contacts show.';

  @override
  String get folderNameSection => 'Name';

  @override
  String folderNameLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Up to $count characters.',
      one: 'Up to 1 character.',
    );
    return '$_temp0';
  }

  @override
  String get contactsUnreachable => 'Couldn\'t reach the server. Try again.';

  @override
  String contactsAdded(String name) {
    return '$name added to contacts';
  }

  @override
  String contactsRemoved(String name) {
    return '$name removed from contacts';
  }

  @override
  String get contactsRemoveTitle => 'Remove contact';

  @override
  String contactsRemoveQuestion(String name) {
    return 'Remove $name from your contacts?';
  }

  @override
  String contactsRemoveLabel(String name) {
    return 'Remove $name';
  }

  @override
  String get contactsSection => 'My contacts';

  @override
  String get contactsEmpty =>
      'No contacts yet: add the person of a direct chat.';

  @override
  String get contactsBot => 'bot';

  @override
  String get contactsAdd => 'Add contact';

  @override
  String get contactsAllAdded => 'Everyone you chat with is a contact';

  @override
  String get logsResume => 'Resume';

  @override
  String get logsPause => 'Pause';

  @override
  String get logsExport => 'Export';

  @override
  String logsShowing(int visible, int total) {
    return 'Showing $visible of $total';
  }

  @override
  String get logsEmpty => 'No events yet. What the chat reports shows up here.';

  @override
  String get logsNoMatches =>
      'No matches. Turn more levels or categories on, or clear the id.';

  @override
  String get logsFilterHint => 'Filter by id';

  @override
  String logsNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new',
    );
    return '$_temp0';
  }

  @override
  String logField(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'level': 'Level',
      'moment': 'Time',
      'source': 'Source',
      'ids': 'Ids',
      'fields': 'Fields',
      'error': 'Error',
      'stackTrace': 'Stack trace',
      'other': '$field',
    });
    return '$_temp0';
  }

  @override
  String get logCopied => 'Copied';

  @override
  String notifyKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'direct': 'Private chats',
      'group': 'Groups',
      'channel': 'Channels',
      'other': '$kind',
    });
    return '$_temp0';
  }

  @override
  String get notifyResetTitle => 'Reset notifications';

  @override
  String get notifyResetQuestion =>
      'Every notification setting goes back to its default, on this device and for your account.';

  @override
  String get notifyChatsSection => 'Notifications for chats';

  @override
  String get notifyChatsHint =>
      'Kept for your account: every device you are signed in on follows them.';

  @override
  String get notifyAllow => 'Allow notifications';

  @override
  String get notifyNotAllowedYet => 'Notifications are not allowed yet';

  @override
  String get notifyTurnedOff => 'Turned off in the system settings';

  @override
  String get notifyInAppSection => 'In-app notifications';

  @override
  String get notifyInAppSounds => 'In-app sounds';

  @override
  String get notifyInAppVibrate => 'In-app vibrate';

  @override
  String get notifyInAppPreview => 'In-app preview';

  @override
  String get notifyInChatSounds => 'In-chat sounds';

  @override
  String get notifyInChatSoundsDetail =>
      'A message in the chat you are reading';

  @override
  String get notifyBadgeSection => 'Badge counter';

  @override
  String get notifyBadgeMuted => 'Include muted chats';

  @override
  String get notifyBadgeMessages => 'Count unread messages';

  @override
  String get notifyBadgeMessagesDetail =>
      'Off, it counts chats with unread messages';

  @override
  String get notifyOtherSection => 'Other';

  @override
  String get cuesSection => 'Sounds and haptics';

  @override
  String get cuesSounds => 'Short sounds';

  @override
  String get cuesSoundsDetail =>
      'Sent and received messages, notices in the app';

  @override
  String get cuesHaptics => 'Haptics';

  @override
  String get viewOnceSection => 'View once';

  @override
  String get viewOnceOwnCounts => 'My own view counts';

  @override
  String get viewOnceOwnCountsDetail =>
      'For testing: what I sent to be opened once is gone after I open it';

  @override
  String get cuesHapticsDetail => 'Long presses, swipes, recording';

  @override
  String get raiseToListen => 'Raise to listen';

  @override
  String get raiseToListenDetail =>
      'At your ear, voice messages play through the earpiece';

  @override
  String get raiseToListenBothDetail =>
      'At your ear, voice messages play through the earpiece; with nothing to hear, one is recorded';

  @override
  String get raiseToSpeak => 'Raise to speak';

  @override
  String get raiseToSpeakDetail =>
      'In a chat, the phone at your ear plays the first unheard voice message or records one';

  @override
  String get cuesNoticeVibration => 'Vibration of notices in the app';

  @override
  String cuesNoticeVibrationOf(String choice) {
    String _temp0 = intl.Intl.selectLogic(choice, {
      'standard': 'Default',
      'short': 'Short',
      'long': 'Long',
      'whenRingerSilent': 'Only on silent',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get notifySystemSettings => 'System settings';

  @override
  String get notifySystemSettingsDetail =>
      'The app\'s notifications in the system';

  @override
  String get notifyResetAll => 'Reset all notifications';

  @override
  String notifyState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'off': 'Off',
      'withPreview': 'On, with preview',
      'other': 'On, without preview',
    });
    return '$_temp0';
  }

  @override
  String get notifyShow => 'Show notifications';

  @override
  String get notifyPreview => 'Message preview';

  @override
  String get notifyPreviewDetail => 'The message in the notification';

  @override
  String get notifySuggestionTitle => 'Turn on notifications';

  @override
  String get notifySuggestionDetail =>
      'Get new messages while this tab is in the background';

  @override
  String get notesHint =>
      'Lists are on here: start a line with \"- \" or \"1. \".';

  @override
  String get settingsMessagesSection => 'Messages';

  @override
  String get settingsMessagesHint =>
      'A message of only emoji shows large and without a bubble while large emoji is on.';

  @override
  String get settingsCorners => 'Message corners';

  @override
  String get settingsCornersQuestion => 'How round should the bubbles be?';

  @override
  String get settingsCornersAnswer => 'Move the slider and see.';

  @override
  String get settingsLargeEmoji => 'Large emoji';

  @override
  String get settingsEnlargeUpTo => 'Enlarge up to';

  @override
  String get settingsEnlargeUpToDetail =>
      'Regular emoji in a message that still shows large';

  @override
  String get settingsDoublePressSection => 'Double tap on a message';

  @override
  String get settingsDoublePressHint =>
      'A single tap waits a moment for the second one before the menu opens.';

  @override
  String settingsDoublePress(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'react': 'React',
      'reply': 'Reply',
      'nothing': 'Nothing',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String get settingsQuickReaction => 'Quick reaction';

  @override
  String get settingsReactionButton => 'Reaction button on messages';

  @override
  String get settingsChatListSection => 'Chat list';

  @override
  String get settingsQuickActionHint =>
      'Swiping a chat to the side runs the quick action, by touch or with two fingers on a trackpad.';

  @override
  String get settingsQuickAction => 'Quick action';

  @override
  String get settingsQuickActionOnSwipe => 'Quick action on swipe';

  @override
  String get settingsSwipeLeft => 'Swipe left in chat list';

  @override
  String get settingsSwipeChangeFolder => 'Change folder';

  @override
  String get settingsSwipeOff => 'Off';

  @override
  String get settingsFoldersHint =>
      'Folders show as tabs over the chat list. Who is a contact decides which direct chats a folder of contacts shows.';

  @override
  String get settingsChatFolders => 'Chat folders';

  @override
  String get settingsPrivacySection => 'Privacy';

  @override
  String get settingsPrivacyHint =>
      'Hidden, others see an approximate last seen (recently, within a week, within a month) instead of the time and whether you are online.';

  @override
  String get settingsLastSeenDetail => 'Who can see when you were last online';

  @override
  String get settingsDemosSection => 'Demos';

  @override
  String get settingsNotesDetail => 'A field with bullet and numbered lists';

  @override
  String get settingsDataSection => 'Data and diagnostics';

  @override
  String get settingsLogsDetail => 'The app\'s diagnostics journal';

  @override
  String get settingsClearCache => 'Clear message cache';

  @override
  String settingsCacheState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'clearing': 'Clearing…',
      'cleared': 'Cleared',
      'failed': 'Couldn\'t clear. Try again.',
      'other': 'Every chat is read from the server again',
    });
    return '$_temp0';
  }

  @override
  String get editorDone => 'Done';

  @override
  String get editorCancel => 'Cancel';

  @override
  String get editorReset => 'Reset';

  @override
  String get editorAuto => 'Auto';

  @override
  String get editorUndo => 'Undo';

  @override
  String get editorRedo => 'Redo';

  @override
  String get editorDiscardTitle => 'Discard changes';

  @override
  String get editorDiscardText =>
      'Are you sure you want to discard all changes?';

  @override
  String get editorDiscard => 'Discard';

  @override
  String get editorNotOpened => 'This item cannot be opened';

  @override
  String get editorNotEncodable => 'This device cannot edit this video';

  @override
  String get editorNotRestored => 'The earlier edit could not be opened';

  @override
  String get editorNotFinished => 'Could not finish the edit';

  @override
  String get editorVideoTooLarge => 'The video is too large to send';

  @override
  String get editorPaintFull => 'There is no room for more drawing';

  @override
  String get editorPhotoQuality => 'High quality';

  @override
  String get editorPhotoHd => 'HD';

  @override
  String get editorPhotoSd => 'SD';

  @override
  String get editorFrame => 'Crop';

  @override
  String get editorWheel => 'Straighten';

  @override
  String get editorTurn => 'Rotate';

  @override
  String get editorMirror => 'Mirror';

  @override
  String get editorRatios => 'Aspect ratio';

  @override
  String get editorRatioFree => 'Free';

  @override
  String get editorRatioOriginal => 'Original';

  @override
  String get editorRatioSquare => 'Square';

  @override
  String get editorCorners => 'Corners';

  @override
  String get editorCornersHint => 'Choose how rounded the corners should look.';

  @override
  String get editorCornersLarge => 'Large';

  @override
  String get editorCornersMedium => 'Medium';

  @override
  String get editorCornersSmall => 'Small';

  @override
  String get editorCornersNone => 'None';

  @override
  String get editorAdjust => 'Adjust';

  @override
  String get editorTints => 'Tints';

  @override
  String get editorBlur => 'Blur';

  @override
  String get editorCurves => 'Curves';

  @override
  String get editorSkin => 'Soften skin';

  @override
  String get editorEnhance => 'Enhance';

  @override
  String get editorExposure => 'Exposure';

  @override
  String get editorContrast => 'Contrast';

  @override
  String get editorSaturation => 'Saturation';

  @override
  String get editorWarmth => 'Warmth';

  @override
  String get editorFade => 'Fade';

  @override
  String get editorHighlights => 'Highlights';

  @override
  String get editorShadows => 'Shadows';

  @override
  String get editorVignette => 'Vignette';

  @override
  String get editorGrain => 'Grain';

  @override
  String get editorSharpen => 'Sharpen';

  @override
  String get editorBrightness => 'Brightness';

  @override
  String get editorTintShadows => 'Shadows';

  @override
  String get editorTintHighlights => 'Highlights';

  @override
  String get editorIntensity => 'Intensity';

  @override
  String get editorNone => 'None';

  @override
  String get editorBlurOff => 'Off';

  @override
  String get editorBlurRadial => 'Radial';

  @override
  String get editorBlurLinear => 'Linear';

  @override
  String get editorCurveAll => 'All';

  @override
  String get editorCurveRed => 'Red';

  @override
  String get editorCurveGreen => 'Green';

  @override
  String get editorCurveBlue => 'Blue';

  @override
  String get editorBrush => 'Draw';

  @override
  String get editorShapes => 'Shapes';

  @override
  String get editorText => 'Text';

  @override
  String get editorStickers => 'Stickers';

  @override
  String get editorAllColours => 'All colours';

  @override
  String get editorTrim => 'Trim';

  @override
  String get editorMute => 'Mute';

  @override
  String get editorQuality => 'Quality';

  @override
  String get editorCover => 'Cover';

  @override
  String get editorMuted => 'The video goes without sound';

  @override
  String get editorUnmuted => 'The video goes with its sound';

  @override
  String get editorQualityFixed => 'The video is too small for another quality';

  @override
  String get editorQualityLow => 'Low';

  @override
  String get editorQualityHigh => 'High';

  @override
  String get editorPlay => 'Play';

  @override
  String get editorPause => 'Pause';

  @override
  String get editorQualityWhole => 'Original';

  @override
  String get editorSetCover => 'Set cover';

  @override
  String get editorCoverFromPhotos => 'From photos';

  @override
  String get editorTrimStart => 'Start';

  @override
  String get editorTrimEnd => 'End';

  @override
  String get editorPosition => 'Position';

  @override
  String get editorCutout => 'Cut out';

  @override
  String get editorCutoutHint => 'Tap an object to cut it out';

  @override
  String get editorUndoCut => 'Undo cut';

  @override
  String get editorErase => 'Erase';

  @override
  String get editorRestore => 'Restore';

  @override
  String get editorOutline => 'Outline';

  @override
  String get editorBrushSize => 'Size';

  @override
  String get editorNotCutOut => 'Could not cut this out';

  @override
  String get editorMotionStill => 'Animated items will not move here';

  @override
  String get editorMotionReordered => 'Some items changed their order';

  @override
  String get editorColourGrid => 'Grid';

  @override
  String get editorColourSpectrum => 'Spectrum';

  @override
  String get editorColourSliders => 'Sliders';

  @override
  String get editorColourRed => 'Red';

  @override
  String get editorColourGreen => 'Green';

  @override
  String get editorColourBlue => 'Blue';

  @override
  String get editorColourOpacity => 'Opacity';

  @override
  String get editorColourHex => 'Hex colour #';

  @override
  String get editorColourEyedropper => 'Take a colour from the picture';

  @override
  String get editorColourDone => 'Done';

  @override
  String get editorColourCancel => 'Cancel';

  @override
  String get editorColourClose => 'Close';

  @override
  String get editorColourColor => 'Colour';

  @override
  String get editorDrawPen => 'Pen';

  @override
  String get editorDrawMarker => 'Marker';

  @override
  String get editorDrawNeon => 'Neon';

  @override
  String get editorDrawArrowBrush => 'Arrow brush';

  @override
  String get editorDrawEraser => 'Eraser';

  @override
  String get editorDrawBlur => 'Blur';

  @override
  String get editorDrawSize => 'Size';

  @override
  String get editorDrawColour => 'Colour';

  @override
  String get editorDrawClear => 'Clear drawing';

  @override
  String get editorDrawClearText => 'Clear';

  @override
  String get editorDrawAddShape => 'Add a shape';

  @override
  String get editorDrawRectangle => 'Rectangle';

  @override
  String get editorDrawEllipse => 'Circle';

  @override
  String get editorDrawStar => 'Star';

  @override
  String get editorDrawBubble => 'Bubble';

  @override
  String get editorDrawArrow => 'Arrow';

  @override
  String get editorDrawFilled => 'Filled';

  @override
  String get editorDrawAddText => 'Add text';

  @override
  String get editorDrawTextHint => 'Add text';

  @override
  String get editorDrawEmoji => 'Emoji';

  @override
  String get editorDrawKeyboard => 'Keyboard';

  @override
  String get editorDrawStyle => 'Style';

  @override
  String get editorDrawStyleFilled => 'Filled';

  @override
  String get editorDrawStyleSemi => 'Semi-transparent';

  @override
  String get editorDrawStyleFramed => 'Framed';

  @override
  String get editorDrawStylePlain => 'Plain';

  @override
  String get editorDrawTypeface => 'Font';

  @override
  String get editorDrawAlign => 'Alignment';

  @override
  String get editorDrawAlignStart => 'Start';

  @override
  String get editorDrawAlignCenter => 'Centre';

  @override
  String get editorDrawAlignEnd => 'End';

  @override
  String get editorDrawSticker => 'Sticker';

  @override
  String get editorDrawPhoto => 'Photo';

  @override
  String get editorDrawMenu => 'Actions';

  @override
  String get editorDrawBack => 'Back';

  @override
  String get editorDrawDelete => 'Delete';

  @override
  String get editorDrawEdit => 'Edit';

  @override
  String get editorDrawFlip => 'Flip';

  @override
  String get editorDrawBringForward => 'Move forward';

  @override
  String get editorDrawDuplicate => 'Duplicate';

  @override
  String editorTypeface(String typeface) {
    String _temp0 = intl.Intl.selectLogic(typeface, {
      'regular': 'Default',
      'italic': 'Italic',
      'serif': 'Serif',
      'condensed': 'Condensed',
      'mono': 'Monospace',
      'hand': 'Handwriting',
      'other': '$typeface',
    });
    return '$_temp0';
  }

  @override
  String get editorOpenFailedPhoto => 'The photo couldn\'t be opened';

  @override
  String get editorPickAnother => 'Choose another';

  @override
  String get editorUnavailableTitle => 'The editor is unavailable';

  @override
  String get editorUnavailableMessage =>
      'The app has nowhere to keep edited photos here.';

  @override
  String get editorNotKept => 'The changes couldn\'t be saved';

  @override
  String get editorCreateSticker => 'Create a sticker';

  @override
  String get attachLibraryEdited => 'edited';

  @override
  String get attachReplacePhoto => 'Replace with a photo';

  @override
  String get attachReplaceVideo => 'Replace with a video';

  @override
  String get attachReplaceFile => 'Replace with a file';

  @override
  String get attachReplaceGif => 'Replace with a GIF';

  @override
  String get attachBoxSendAsDocument => 'Send as a document';

  @override
  String get attachBoxRenameFile => 'Rename';

  @override
  String get attachBoxRenameTitle => 'Rename file';

  @override
  String get attachBoxEditCaption => 'Edit caption';

  @override
  String get attachBoxSave => 'Save';

  @override
  String get attachBoxEditHint => 'Tap a photo to edit it.';

  @override
  String get attachBoxOneFile => 'A message can take only one file.';

  @override
  String get attachDropImagesHere => 'Drop images here';

  @override
  String get attachDropPhotosHere => 'Drop photos here';

  @override
  String get attachDropMediaHere => 'Drop photos and videos here';

  @override
  String get attachDropFilesHere => 'Drop files here';

  @override
  String get attachDropFolderHere => 'Drop a folder here';

  @override
  String get attachDropToSendUncompressed => 'to send them without compression';

  @override
  String get attachDropToSendQuick => 'to send them in a quick way';

  @override
  String get attachDropToSendAsMedia => 'to send them as media';

  @override
  String get attachDropToSendAsFiles => 'to send them as documents';

  @override
  String get attachDropToSendFolderFiles => 'to send all of its files';

  @override
  String get attachDropFilesHereToSend => 'Drop files here to send them';

  @override
  String get attachDropQuickly => 'in a quick way';

  @override
  String get attachDropUncompressed => 'without compression';

  @override
  String attachDropAddItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add items',
      one: 'Add item',
    );
    return '$_temp0';
  }

  @override
  String get attachEditNotOpened => 'The file couldn\'t be opened';

  @override
  String get attachEditNotFinished => 'The changes weren\'t saved';

  @override
  String attachEditsLost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The edits of some photos were lost',
      one: 'The edits of a photo were lost',
    );
    return '$_temp0';
  }

  @override
  String get dropRefusedNotAFile => 'This can\'t be sent as files';

  @override
  String get dropRefusedTooLarge => 'The file is too large to send';

  @override
  String get dropRefusedUnreadable => 'The file couldn\'t be read';

  @override
  String get dropRefusedEmptyFolder => 'There are no files in the folder';

  @override
  String get dropRefusedNotHere => 'You can\'t send files to this chat';

  @override
  String get dropRefusedNotIntoMessage => 'This can\'t be put into a message';

  @override
  String get dropRefusedIsSending => 'The message is already on its way';

  @override
  String get messageEditAddMedia => 'Add media';

  @override
  String get messageEditAddMediaHint => 'Tap to add media';

  @override
  String messageEditMedia(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Edit photo',
      'video': 'Edit video',
      'animation': 'Edit GIF',
      'audio': 'Edit audio',
      'other': 'Edit file',
    });
    return '$_temp0';
  }

  @override
  String messageEditMediaHint(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Tap to edit the photo',
      'video': 'Tap to edit the video',
      'animation': 'Tap to edit the GIF',
      'audio': 'Tap to edit the audio',
      'other': 'Tap to edit the file',
    });
    return '$_temp0';
  }

  @override
  String messageEditReplace(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'photo': 'Replace photo',
      'video': 'Replace video',
      'animation': 'Replace GIF',
      'audio': 'Replace audio',
      'other': 'Replace file',
    });
    return '$_temp0';
  }

  @override
  String get messageEditSendAsNew => 'Send as new';

  @override
  String get messageEditGone => 'The message was deleted';

  @override
  String get messageEditNotReplaced => 'The message couldn\'t be edited';

  @override
  String get messageEditOnlyOneFile => 'A message can take only one file';

  @override
  String get messageEditNotSent => 'The message couldn\'t be sent';

  @override
  String get editLostTitle => 'The edits are gone';

  @override
  String get editLostMessage =>
      'The edited photo is gone and its edits couldn\'t be made again. You can choose the photo again, but it goes without them.';

  @override
  String get notAPhotoTitle => 'This is no photo';

  @override
  String get notAPhotoMessage =>
      'The edits are gone, and the chosen file didn\'t open as a photo. Choose another; it goes without the edits.';

  @override
  String get sourceLostPickPhoto => 'Choose photo';

  @override
  String get bulletinEditLost =>
      'Not sent: the video or the edits made to it are gone. It is never sent without them.';

  @override
  String denialNotEditable(String obstacle) {
    String _temp0 = intl.Intl.selectLogic(obstacle, {
      'notSent': 'This message has not been sent yet.',
      'forwarded': 'A forwarded message cannot be edited.',
      'notOwn': 'You can only edit your own messages.',
      'windowPassed': 'This message can no longer be edited.',
      'albumKind': 'This file cannot be part of the album.',
      'protectedContent': 'The content of this chat is protected from copying.',
      'notDownloaded': 'Download the file first.',
      'other': 'This cannot be edited.',
    });
    return '$_temp0';
  }

  @override
  String get settingsProfileSection => 'Profile';

  @override
  String get settingsAvatar => 'Profile photo';

  @override
  String get settingsPickPhoto => 'Choose photo';

  @override
  String get settingsCropOnly => 'Crop only';

  @override
  String get settingsRemovePhoto => 'Delete photo';

  @override
  String get settingsAppearanceSection => 'Appearance';

  @override
  String get settingsWallpaper => 'Chat wallpaper';

  @override
  String get settingsWallpaperDefault => 'Default';

  @override
  String get settingsWallpaperOwn => 'Your photo';

  @override
  String get settingsWallpaperReset => 'Reset to default';

  @override
  String get attachShowPreview => 'Show preview';

  @override
  String get attachLibraryFailed => 'Photos and videos couldn\'t be loaded';

  @override
  String get attachLibraryRetry => 'Try again';

  @override
  String get attachFileUnreadable => 'The file couldn\'t be opened';

  @override
  String get attachFilesUnavailable => 'The files couldn\'t be opened';

  @override
  String get attachFilesTitle => 'Select file';

  @override
  String get attachFilesBack => 'Back';

  @override
  String get attachFilesSearch => 'Search';

  @override
  String get attachFilesClearSearch => 'Clear';

  @override
  String get attachFilesCloseSearch => 'Close search';

  @override
  String get attachFilesSortByDate => 'Sort by date';

  @override
  String get attachFilesSortByName => 'Sort by name';

  @override
  String get attachFilesStorageTitle => 'Internal storage';

  @override
  String get attachFilesStorageText => 'Browse your file system';

  @override
  String get attachFilesRemovableTitle => 'SD card';

  @override
  String get attachFilesRemovableText => 'Browse the external storage';

  @override
  String get attachFilesAppFolderTitle => 'App folder';

  @override
  String get attachFilesAppFolderText => 'Browse the app\'s files';

  @override
  String get attachFilesGalleryTitle => 'Gallery';

  @override
  String get attachFilesGalleryText => 'Send images without compression';

  @override
  String get attachFilesFolder => 'Folder';

  @override
  String get attachFilesPickedElsewhere => 'Selected files';

  @override
  String get attachFilesSent => 'Recently sent files';

  @override
  String get attachFilesByName => 'Files A–Z';

  @override
  String get attachFilesLoading => 'Loading files';

  @override
  String get attachFilesNoneTitle => 'No recent files';

  @override
  String get attachFilesNoneText => 'Files you send will appear here.';

  @override
  String get attachFilesEmptyFolderTitle => 'Empty folder';

  @override
  String get attachFilesEmptyFolderText => 'There are no files here.';

  @override
  String get attachFilesNoResultsTitle => 'No results';

  @override
  String attachFilesNoResultsText(String query) {
    return 'There were no results for “$query”.';
  }

  @override
  String get attachFilesSearchFailedTitle => 'Search failed';

  @override
  String get attachFilesSearchFailedText => 'Try again later.';

  @override
  String get attachFilesNoAccessTitle => 'No access';

  @override
  String get attachFilesAccessNeeded => 'Allow access to browse these files.';

  @override
  String get attachFilesAccessDenied =>
      'Access was denied. Allow it in the system settings.';

  @override
  String get attachFilesAccessGone => 'This storage is no longer available.';

  @override
  String attachFilesDate(String day, String month, String year) {
    return '$month/$day/$year';
  }

  @override
  String get mediaVoiceKind => 'Voice message';

  @override
  String mediaSpeedAction(String speed) {
    return 'Playback speed: $speed';
  }

  @override
  String get mediaUnlistened => 'Not played';

  @override
  String get mediaTranscribeAction => 'Show transcription';

  @override
  String get mediaCloseTranscriptAction => 'Hide transcription';

  @override
  String get mediaTranscriptEmpty => 'No words recognized.';

  @override
  String get mediaTranscriptFailed => 'Could not transcribe.';

  @override
  String get mediaTranscriptTooLong =>
      'This recording is too long to transcribe.';

  @override
  String mediaTranscriptModelMissing(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'none': 'Download a language to transcribe this.',
      'other': 'Download $language to transcribe this.',
    });
    return '$_temp0';
  }

  @override
  String get mediaTranscriptDownloadFailed =>
      'Could not download the speech model.';

  @override
  String get mediaTranscriptLanguageUnknown => 'Could not tell the language.';

  @override
  String mediaTranscriptLanguageNotSupported(String language) {
    String _temp0 = intl.Intl.selectLogic(language, {
      'none': 'This language cannot be transcribed yet.',
      'other': '$language cannot be transcribed yet.',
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
      'none': 'Downloading the speech model: $received / $total',
      'other': 'Downloading $language: $received / $total',
    });
    return '$_temp0';
  }

  @override
  String speechLanguageName(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'af': 'Afrikaans',
      'am': 'Amharic',
      'ar': 'Arabic',
      'as': 'Assamese',
      'az': 'Azerbaijani',
      'ba': 'Bashkir',
      'be': 'Belarusian',
      'bg': 'Bulgarian',
      'bn': 'Bengali',
      'bs': 'Bosnian',
      'ca': 'Catalan',
      'cs': 'Czech',
      'da': 'Danish',
      'de': 'German',
      'el': 'Greek',
      'en': 'English',
      'es': 'Spanish',
      'et': 'Estonian',
      'fa': 'Persian',
      'fi': 'Finnish',
      'fr': 'French',
      'gu': 'Gujarati',
      'he': 'Hebrew',
      'hi': 'Hindi',
      'hr': 'Croatian',
      'hu': 'Hungarian',
      'hy': 'Armenian',
      'id': 'Indonesian',
      'is': 'Icelandic',
      'it': 'Italian',
      'ja': 'Japanese',
      'ka': 'Georgian',
      'kk': 'Kazakh',
      'km': 'Khmer',
      'kn': 'Kannada',
      'ko': 'Korean',
      'ku': 'Kurdish',
      'ky': 'Kyrgyz',
      'lo': 'Lao',
      'lt': 'Lithuanian',
      'lv': 'Latvian',
      'mk': 'Macedonian',
      'ml': 'Malayalam',
      'mn': 'Mongolian',
      'mr': 'Marathi',
      'ms': 'Malay',
      'my': 'Burmese',
      'ne': 'Nepali',
      'nl': 'Dutch',
      'no': 'Norwegian',
      'or': 'Odia',
      'pa': 'Punjabi',
      'pl': 'Polish',
      'pt': 'Portuguese',
      'ro': 'Romanian',
      'ru': 'Russian',
      'si': 'Sinhala',
      'sk': 'Slovak',
      'sl': 'Slovenian',
      'sq': 'Albanian',
      'sr': 'Serbian',
      'sv': 'Swedish',
      'sw': 'Swahili',
      'ta': 'Tamil',
      'te': 'Telugu',
      'tg': 'Tajik',
      'th': 'Thai',
      'tk': 'Turkmen',
      'tl': 'Tagalog',
      'tr': 'Turkish',
      'tt': 'Tatar',
      'uk': 'Ukrainian',
      'ur': 'Urdu',
      'uz': 'Uzbek',
      'vi': 'Vietnamese',
      'yue': 'Cantonese',
      'zh': 'Chinese',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get mediaRoundKind => 'Video message';

  @override
  String mediaScanSeconds(int seconds) {
    return '$seconds sec.';
  }

  @override
  String get recordSlideToCancel => 'Slide to cancel';

  @override
  String get recordReleaseToSend => 'Release outside this field to cancel';

  @override
  String get recordCancel => 'Cancel';

  @override
  String get recordPause => 'Pause';

  @override
  String get recordResume => 'Resume';

  @override
  String recordRecording(String time) {
    return 'Recording, $time';
  }

  @override
  String get recordVoiceKind => 'Voice Message';

  @override
  String get recordRoundKind => 'Video Message';

  @override
  String get recordHoldForVoice =>
      'Hold to record audio. Tap to switch to video.';

  @override
  String get recordHoldForRound =>
      'Hold to record video. Tap to switch to audio.';

  @override
  String get recordHoldForVoiceOnly => 'Hold to record audio.';

  @override
  String get recordHoldForRoundOnly => 'Hold to record video.';

  @override
  String get recordSwitchCamera => 'Switch camera';

  @override
  String get recordFlashOn => 'Turn the flash on';

  @override
  String get recordFlashOff => 'Turn the flash off';

  @override
  String get recordDelete => 'Delete';

  @override
  String get recordTrimStart => 'Start of the recording';

  @override
  String get recordTrimEnd => 'End of the recording';

  @override
  String get recordPlay => 'Play recording';

  @override
  String get recordSlideToLock => 'Slide up to lock recording';

  @override
  String get recordPauseHint => 'Pause to trim or replay';

  @override
  String get recordViewOnce => 'Play once';

  @override
  String get recordViewOnceHint => 'Tap to set this message to Play Once.';

  @override
  String get recordViewOnceVoiceOn =>
      'The recipient will be able to listen to it only once.';

  @override
  String get recordViewOnceRoundOn =>
      'The recipient will be able to play it only once.';

  @override
  String get recordDiscardVoiceTitle => 'Discard Voice Message';

  @override
  String get recordDiscardVoiceText =>
      'Are you sure you want to stop recording and discard your voice message?';

  @override
  String get recordDiscardVoiceTakeText =>
      'Are you sure you want to discard your recorded voice message?';

  @override
  String get recordDiscardRoundTitle => 'Discard Video Message';

  @override
  String get recordDiscardRoundText =>
      'Are you sure you want to stop recording and discard your video message?';

  @override
  String get recordDiscardRoundTakeText =>
      'Are you sure you want to discard your recorded video message?';

  @override
  String get recordDiscard => 'Discard';

  @override
  String get recordGoOn => 'Continue';

  @override
  String get recordStopTitle => 'Stop Recording';

  @override
  String get recordStopText =>
      'Your recording will be kept in this chat until you return.';

  @override
  String get recordStop => 'Stop';

  @override
  String get recordTrimTitle => 'Trim to selected range?';

  @override
  String get recordTrimText =>
      'Audio outside that range will be discarded, and recording will start immediately.';

  @override
  String get recordTrimConfirm => 'OK';

  @override
  String get recordListening => 'Listening…';

  @override
  String get recordNoWords => 'No text recognized';

  @override
  String get recordSendAsText => 'Send as text';

  @override
  String recordSpeechDownloading(int received, int total) {
    return 'Downloading the speech model… $received / $total MB';
  }

  @override
  String recordSpeechDownloadingShare(int percent) {
    return 'Downloading the speech model… $percent%';
  }

  @override
  String recordSpeechModelMissing(String language) {
    return '$language is not on this device yet';
  }

  @override
  String get recordSpeechModelMissingUnnamed =>
      'This language is not on this device yet';

  @override
  String recordSpeechDownload(String language) {
    return 'Download $language';
  }

  @override
  String get recordSpeechDownloadUnnamed => 'Download';

  @override
  String get recordSpeechLastWords => 'Writing the last words…';

  @override
  String get recordSpeechSkip => 'Skip';

  @override
  String recordSpeechLanguage(String language) {
    return 'Language: $language';
  }

  @override
  String get recordSpeechLanguageUnnamed => 'Language: detecting';

  @override
  String get recordSpeechDetecting => 'Detecting…';

  @override
  String get recordSpeechDetectLanguage => 'Detect automatically';

  @override
  String get recordSpeechSettings => 'Speech settings';

  @override
  String get recordSpeechSend => 'Send';

  @override
  String get recordSpeechFailed => 'Could not write down the words';

  @override
  String get recordSpeechDownloadFailed =>
      'Could not download the speech model';

  @override
  String recordSpeechNoModel(String language) {
    return 'Download $language to see the words';
  }

  @override
  String get recordSpeechNoModelUnnamed =>
      'Download a language to see the words';

  @override
  String get recordSpeechLanguageUnknown => 'Could not tell the language';

  @override
  String recordSpeechNotSupported(String language) {
    return '$language cannot be written down yet';
  }

  @override
  String get recordSpeechNotSupportedUnnamed =>
      'This language cannot be written down yet';

  @override
  String get recordSpeechTooLong => 'This recording is too long to write down';

  @override
  String get recordSpeechTextTooLong =>
      'The text does not fit into one message.';

  @override
  String get playerYou => 'You';

  @override
  String get playerVoiceKind => 'Voice message';

  @override
  String get playerRoundKind => 'Video message';

  @override
  String get playerUnknownTitle => 'Unknown title';

  @override
  String get playerUnknownPerformer => 'Unknown artist';

  @override
  String get playerNormalSpeed => 'Audio will play at normal speed.';

  @override
  String get playerDoubleSpeed => 'Audio will play two times faster.';

  @override
  String playerSpeed(String speed) {
    return 'Audio will play at ${speed}x speed.';
  }

  @override
  String get playerHoldForSpeeds => 'Long tap for more speed values.';

  @override
  String get playerControlPlay => 'Play';

  @override
  String get playerControlPause => 'Pause';

  @override
  String get playerControlRetry => 'Try again';

  @override
  String get playerControlClose => 'Close player';

  @override
  String get playerControlPrevious => 'Previous';

  @override
  String get playerControlNext => 'Next';

  @override
  String get playerControlOpen => 'Open what is playing';

  @override
  String get playerControlPosition => 'Position';

  @override
  String get playerControlVolume => 'Volume';

  @override
  String get playerControlMute => 'Mute';

  @override
  String get playerControlUnmute => 'Unmute';

  @override
  String get playerControlRepeatOff => 'Repeat: off';

  @override
  String get playerControlRepeatAll => 'Repeat: all';

  @override
  String get playerControlRepeatOne => 'Repeat: one';

  @override
  String get playerControlOrder => 'Order';

  @override
  String get playerControlReversed => 'Reverse order';

  @override
  String get playerControlShuffled => 'Shuffle';

  @override
  String get playerControlSpeedSlider => 'Speed';

  @override
  String playerControlSpeedButton(String speed) {
    return 'Speed: ${speed}x';
  }

  @override
  String get playerControlSpeedSlow => 'Slow';

  @override
  String get playerControlSpeedNormal => 'Normal';

  @override
  String get playerControlSpeedMedium => 'Medium';

  @override
  String get playerControlSpeedFast => 'Fast';

  @override
  String get playerControlSpeedVeryFast => 'Very fast';

  @override
  String get playerControlSpeedSuperFast => 'Super fast';

  @override
  String playerSentToday(String time) {
    return 'at $time';
  }

  @override
  String playerSentYesterday(String time) {
    return 'yesterday at $time';
  }

  @override
  String playerSentOnDay(String day, String month, String time) {
    return '$day $month at $time';
  }

  @override
  String playerSentOnDate(String day, String month, String year, String time) {
    return '$day $month $year at $time';
  }

  @override
  String get fullPlayerTitle => 'Music';

  @override
  String get fullPlayerBack => 'Back';

  @override
  String get fullPlayerSearch => 'Search';

  @override
  String get fullPlayerSearchHint => 'Search';

  @override
  String get fullPlayerClearSearch => 'Clear';

  @override
  String get fullPlayerNothingFound => 'No music found';

  @override
  String get fullPlayerListFailed => 'Couldn\'t load more';

  @override
  String get fullPlayerRetryList => 'Try again';

  @override
  String get fullPlayerMore => 'More options';

  @override
  String get fullPlayerForward => 'Forward';

  @override
  String get fullPlayerShare => 'Share';

  @override
  String get fullPlayerSave => 'Save to music';

  @override
  String get fullPlayerShowInChat => 'Show in chat';

  @override
  String get fullPlayerCast => 'Play on another device';

  @override
  String get fullPlayerShowCover => 'Show cover';

  @override
  String get fullPlayerCloseCover => 'Close cover';

  @override
  String fullPlayerNothingFoundFor(String query) {
    return 'There is no music that matches “$query”.';
  }

  @override
  String fullPlayerCastingTo(String device) {
    return 'Playing on $device';
  }

  @override
  String get viewOnceVoiceHint => 'This voice message can only be played once.';

  @override
  String get viewOnceRoundHint => 'This video message can only be played once.';

  @override
  String viewOnceSentVoiceHint(String name) {
    return 'This message will disappear once $name plays it once.';
  }

  @override
  String viewOnceSentRoundHint(String name) {
    return 'This video message will disappear once $name plays it once.';
  }

  @override
  String get viewOnceClose => 'Close';

  @override
  String get viewOnceCloseAndDelete => 'Delete and Close';

  @override
  String get viewOnceCloseVoiceTitle => 'Close Voice Message';

  @override
  String get viewOnceCloseVoiceText =>
      'Are you sure you want to stop listening and delete voice message?';

  @override
  String get viewOnceCloseRoundTitle => 'Close Video Message';

  @override
  String get viewOnceCloseRoundText =>
      'Are you sure you want to stop watching and delete video message?';

  @override
  String get viewOnceGoOn => 'Continue';

  @override
  String get viewOnceDelete => 'Delete';

  @override
  String get viewOnceSoundOff => 'Please turn on the sound first.';

  @override
  String get viewOnceScreenRecorded =>
      'You can\'t play this message while the screen is being recorded.';

  @override
  String viewOnceVoiceElsewhere(String name) {
    return '$name sent you a voice message that plays once. Please open it on your phone.';
  }

  @override
  String viewOnceRoundElsewhere(String name) {
    return '$name sent you a video message that plays once. Please open it on your phone.';
  }

  @override
  String get spentPhoto => 'Photo has expired';

  @override
  String get spentVideo => 'Video has expired';

  @override
  String get spentVoice => 'Expired voice message';

  @override
  String get spentRound => 'Expired video message';

  @override
  String get soundRefusedCall => 'You can\'t play this during a call.';

  @override
  String get soundRefusedMicrophone => 'You can\'t play this while recording.';

  @override
  String get soundRefusedFailed => 'Couldn\'t start playback. Try again.';

  @override
  String get soundRefusedUnplayable => 'This file can\'t be played.';

  @override
  String get soundRefusedMissing => 'This recording is no longer available.';

  @override
  String get soundRefusedElsewhere =>
      'Open this message on your phone to play it.';

  @override
  String get recordRefusedMicrophone =>
      'No access to the microphone. Allow it in the settings.';

  @override
  String get recordRefusedCamera =>
      'No access to the camera and the microphone. Allow it in the settings.';

  @override
  String get recordRefusedCall => 'You can\'t record during a call.';

  @override
  String get recordRefusedTaken =>
      'The microphone is busy with another recording.';

  @override
  String get recordRefusedFailed => 'Couldn\'t start recording. Try again.';

  @override
  String get soundPickerTitle => 'Notification sound';

  @override
  String get soundPickerBack => 'Back';

  @override
  String get soundPickerClose => 'Close';

  @override
  String get soundPickerSave => 'Save';

  @override
  String get soundPickerCancel => 'Cancel';

  @override
  String get soundPickerChoose => 'Choose your tone';

  @override
  String get soundPickerOwnTones => 'Your tones';

  @override
  String get soundPickerAppTones => 'Alert tones';

  @override
  String get soundPickerSystemTones => 'System tones';

  @override
  String get soundPickerNone => 'No sound';

  @override
  String get soundPickerStandard => 'Default';

  @override
  String get soundPickerUpload => 'Upload sound';

  @override
  String get soundPickerUploadHint =>
      'Press and hold a short voice message or MP3 file in a chat and choose “Save for notifications”. It will appear here.';

  @override
  String get soundPickerSaveHint =>
      'Right click on a short voice message or MP3 file in a chat and choose “Save for notifications”. It will appear here.';

  @override
  String get soundPickerVolume => 'Volume';

  @override
  String get soundPickerListFailed => 'Couldn\'t load your tones';

  @override
  String get soundPickerRetryList => 'Try again';

  @override
  String get soundPickerDelete => 'Delete';

  @override
  String get soundPickerShare => 'Share';

  @override
  String get soundPickerWrongType =>
      'This file can\'t be a tone. Please choose an MP3 file.';

  @override
  String get soundPickerAddFailed =>
      'Couldn\'t add the sound. Please try again.';

  @override
  String get soundPickerRemoveFailed =>
      'Couldn\'t delete the sound. Please try again.';

  @override
  String get soundPickerSaved => 'Sound added';

  @override
  String get soundPickerSavedHint =>
      'You can choose it in your notification settings.';

  @override
  String soundPickerSelected(int count) {
    return '$count selected';
  }

  @override
  String get soundPickerDeleteOneTitle => 'Delete tone';

  @override
  String soundPickerDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count tones',
      one: 'Delete $count tone',
    );
    return '$_temp0';
  }

  @override
  String soundPickerDeleteText(String name) {
    return 'Do you want to delete “$name”?';
  }

  @override
  String get soundPickerDeleteTexts =>
      'Do you want to delete these notification sounds?';

  @override
  String soundPickerTooLarge(int kilobytes) {
    return 'The file is too large. It must be under $kilobytes KB.';
  }

  @override
  String soundPickerTooLong(int seconds) {
    return 'The file is too long. It must be under $seconds seconds.';
  }

  @override
  String soundPickerTooMany(int count) {
    return 'You have $count tones already. Please delete one first.';
  }

  @override
  String get labServerPushes => 'The server changes this chat';

  @override
  String labServerRights(String rights) {
    String _temp0 = intl.Intl.selectLogic(rights, {
      'member': 'Let me do everything here',
      'readOnly': 'Let me only read here',
      'banned': 'Forbid me media and stickers here',
      'slowMode': 'Put this chat in slow mode',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get labServerRemove => 'Remove me from this chat';

  @override
  String get nowPlayingChannel => 'Playback';

  @override
  String get nowPlayingStop => 'Stop';

  @override
  String get nowPlayingBack => 'Back';

  @override
  String get nowPlayingForward => 'Forward';

  @override
  String get nowPlayingRepeat => 'Repeat';

  @override
  String get veiledPhoto => 'Self-destructing photo';

  @override
  String get veiledVideo => 'Self-destructing video';

  @override
  String get veiledVoice => 'One-time voice message';

  @override
  String get veiledRound => 'One-time video message';

  @override
  String veiledSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get viewOncePhotoHint => 'This photo can only be viewed once.';

  @override
  String get viewOnceVideoHint => 'This video can only be viewed once.';

  @override
  String viewOnceSentPhotoHint(String name) {
    return 'This photo will disappear after $name views it once.';
  }

  @override
  String viewOnceSentVideoHint(String name) {
    return 'This video will disappear after $name views it once.';
  }

  @override
  String viewOncePhotoElsewhere(String name) {
    return '$name sent you a self-destructing photo. Please view it on your phone.';
  }

  @override
  String viewOnceVideoElsewhere(String name) {
    return '$name sent you a self-destructing video. Please view it on your phone.';
  }

  @override
  String get attachTimerAbout =>
      'Choose how long the media will be kept after opening.';

  @override
  String get attachTimerOnce => 'View once';

  @override
  String attachTimerSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconds',
      one: '$seconds second',
    );
    return '$_temp0';
  }

  @override
  String get attachTimerNever => 'Do not delete';

  @override
  String get attachTimerCustom => 'Custom time…';

  @override
  String attachTimerCustomSeconds(int seconds) {
    return 'Custom time ($seconds s)';
  }

  @override
  String get attachTimerPhotoOnce => 'Photo set to view once.';

  @override
  String get attachTimerVideoOnce => 'Video set to view once.';

  @override
  String attachTimerPhotoSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Photo will be deleted $seconds seconds after opening.',
      one: 'Photo will be deleted $seconds second after opening.',
    );
    return '$_temp0';
  }

  @override
  String attachTimerVideoSeconds(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Video will be deleted $seconds seconds after opening.',
      one: 'Video will be deleted $seconds second after opening.',
    );
    return '$_temp0';
  }

  @override
  String get attachTimerPhotoKept => 'Photo will be kept.';

  @override
  String get attachTimerVideoKept => 'Video will be kept.';

  @override
  String get settingsSpeechSection => 'Speech';

  @override
  String get settingsSpeechDetail => 'Languages, downloads and privacy';

  @override
  String get speechTitle => 'Speech to text';

  @override
  String get speechLearnMore => 'Learn more';

  @override
  String get speechPrivateTitle => 'Speech stays on this device';

  @override
  String get speechPrivateText =>
      'Words are written down here and sent nowhere.';

  @override
  String get speechServerTitle => 'A server may hear recordings';

  @override
  String get speechServerText => 'It depends on what is chosen below.';

  @override
  String get speechLiveText => 'Text while recording';

  @override
  String get speechLiveTextHint =>
      'Your words appear as you speak. You can send them instead of the recording.';

  @override
  String get speechLanguagesTitle => 'Languages';

  @override
  String get speechLanguagesHint =>
      'Some languages share one file: they are downloaded and deleted together.';

  @override
  String get speechDetectLanguage => 'Detect automatically';

  @override
  String get speechDetectLanguageHint =>
      'Tap a language to use only the ones you choose.';

  @override
  String get speechWaiting => 'Waiting…';

  @override
  String get speechUnpacking => 'Getting ready…';

  @override
  String get speechReady => 'On this device';

  @override
  String get speechDownload => 'Download';

  @override
  String get speechPause => 'Pause';

  @override
  String get speechResume => 'Continue';

  @override
  String get speechUpdate => 'Update';

  @override
  String get speechRetry => 'Try again';

  @override
  String get speechMore => 'More';

  @override
  String get speechVariants => 'Write it as';

  @override
  String get speechLooking => 'Looking for languages…';

  @override
  String get speechListFailed => 'Couldn\'t load the list of languages';

  @override
  String get speechUnavailable => 'This device cannot turn speech into text.';

  @override
  String get speechDelete => 'Delete';

  @override
  String get speechDeleteAll => 'Delete all languages';

  @override
  String get speechDeleteAllTitle => 'Delete all languages?';

  @override
  String get speechCancel => 'Cancel';

  @override
  String get speechPlaceTitle => 'Text of voice messages';

  @override
  String get speechOnDevice => 'On this device';

  @override
  String get speechOnServer => 'On the server';

  @override
  String get speechPlaceHint =>
      'Recordings of secret chats are never sent to the server for this.';

  @override
  String get speechPrivacyTitle => 'Your voice stays with you';

  @override
  String get speechPrivacyServerTitle => 'Where your voice goes';

  @override
  String get speechPrivacyDone => 'Got it';

  @override
  String get speechPointDeviceTitle => 'Heard on your device';

  @override
  String get speechPointDeviceText =>
      'Your device listens and writes the words down by itself. Neither the sound nor the text is sent anywhere for this.';

  @override
  String get speechPointServerTitle => 'A server can hear recordings';

  @override
  String get speechPointServerText =>
      'With the server chosen, or when this device cannot do it, a voice message is sent to the server to be written down. Secret chats are left out.';

  @override
  String get speechPointPublicModelsTitle => 'Languages come from Hugging Face';

  @override
  String get speechPointPublicModelsText =>
      'A language is a file from a public library of that site. The site sees your network address and which file you download, but never what you say.';

  @override
  String get speechPointHostModelsTitle => 'Languages come from our server';

  @override
  String get speechPointHostModelsText =>
      'The server sees your network address and which language you download, but never what you say.';

  @override
  String get speechPointChoiceTitle => 'Only what you need';

  @override
  String get speechPointChoiceText =>
      'Languages stay until you delete them, and each can be downloaded again.';

  @override
  String speechDownloading(String received, String total) {
    return '$received of $total';
  }

  @override
  String speechPaused(String received, String total) {
    return 'Paused, $received of $total';
  }

  @override
  String speechOutdated(String size) {
    return 'Update available, $size';
  }

  @override
  String speechFailed(String size) {
    return 'Didn\'t download, $size';
  }

  @override
  String speechLanguageReady(String language) {
    return '$language is ready';
  }

  @override
  String speechDeleteTitle(String language) {
    return 'Delete $language?';
  }

  @override
  String get speechDeleteText => 'You can download it again at any time.';

  @override
  String speechDeleteTextOthers(String others) {
    return 'One file serves several languages. These will be deleted too: $others.';
  }

  @override
  String speechDeleteAllText(String languages) {
    return 'These will be deleted: $languages.';
  }

  @override
  String speechNamesMore(String names, int more) {
    return '$names and $more more';
  }

  @override
  String speechVariantName(String tag) {
    String _temp0 = intl.Intl.selectLogic(tag, {
      'no_Bokmal': 'Bokmål',
      'no_Nynorsk': 'Nynorsk',
      'sr': 'Cyrillic',
      'sr_Latn': 'Latin',
      'hi_Deva': 'Devanagari',
      'mr_Deva': 'Devanagari',
      'zh_Hans': 'Simplified',
      'zh_Hant': 'Traditional',
      'ja_Hira': 'Hiragana',
      'ja_Kana': 'Katakana',
      'ar': 'Standard',
      'ar_EG': 'Egyptian',
      'ar_Levantine': 'Levantine',
      'ar_Gulf': 'Gulf',
      'ar_IQ': 'Iraqi',
      'ar_MA': 'Moroccan',
      'ar_DZ': 'Algerian',
      'ar_TN': 'Tunisian',
      'ar_LY': 'Libyan',
      'ar_SD': 'Sudanese',
      'ar_YE': 'Yemeni',
      'ar_MR': 'Mauritanian',
      'ku_Kurmanji': 'Kurmanji',
      'ku_Sorani': 'Sorani',
      'uz_Latn': 'Latin',
      'uz_Latin_Russian': 'Latin, Russian words in Cyrillic',
      'uz_Cyrl': 'Cyrillic',
      'other': '',
    });
    return '$_temp0';
  }
}
