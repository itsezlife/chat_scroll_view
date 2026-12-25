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
  String get attachDropAsFiles =>
      'Drop files here to send them without compression';

  @override
  String get attachDropAsMedia => 'Drop files here to send them quickly';

  @override
  String get attachDropAdd => 'Add items';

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
  String get denialReadOnly => 'Only admins can post in this channel.';

  @override
  String get denialJoin => 'Join the chat to write here.';

  @override
  String get denialRequestToJoin => 'Ask to join the chat to write here.';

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
      'react': 'reactions',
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
}
