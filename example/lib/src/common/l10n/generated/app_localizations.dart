import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// The name of the app, as the system lists it.
  ///
  /// In ru, this message translates to:
  /// **'Chat Scroll View'**
  String get appTitle;

  /// No description provided for @settingsLanguageSection.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get settingsLanguageSection;

  /// A choice of the language setting; a language is named in itself.
  ///
  /// In ru, this message translates to:
  /// **'{language, select, system{Как в системе} russian{Русский} english{English} other{{language}}}'**
  String settingsLanguage(String language);

  /// A page of the emoji panel by its id.
  ///
  /// In ru, this message translates to:
  /// **'{id, select, emoji{Эмодзи} stickers{Стикеры} gif{GIF} other{{id}}}'**
  String panelTabLabel(String id);

  /// An emoji category by its id.
  ///
  /// In ru, this message translates to:
  /// **'{id, select, people{Смайлики и люди} nature{Животные и природа} food{Еда и напитки} travel{Путешествия и места} activity{Активности} objects{Предметы} symbols{Символы} other{{id}}}'**
  String panelCategoryTitle(String id);

  /// No description provided for @panelRecentlyUsedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Недавние'**
  String get panelRecentlyUsedTitle;

  /// No description provided for @panelFavouriteStickersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Избранные'**
  String get panelFavouriteStickersTitle;

  /// No description provided for @panelSearchResultsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Результат поиска'**
  String get panelSearchResultsTitle;

  /// No description provided for @panelSearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get panelSearchHint;

  /// No description provided for @panelSearchEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Эмодзи не найдены'**
  String get panelSearchEmpty;

  /// No description provided for @panelClearRecentsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Очистить недавние эмодзи'**
  String get panelClearRecentsTitle;

  /// No description provided for @panelClearRecentsMessage.
  ///
  /// In ru, this message translates to:
  /// **'Вы хотите очистить все недавние эмодзи?'**
  String get panelClearRecentsMessage;

  /// No description provided for @panelClearAction.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get panelClearAction;

  /// No description provided for @panelCancelAction.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get panelCancelAction;

  /// No description provided for @panelCopyAction.
  ///
  /// In ru, this message translates to:
  /// **'Копировать'**
  String get panelCopyAction;

  /// No description provided for @panelRemoveRecentAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить из недавних'**
  String get panelRemoveRecentAction;

  /// No description provided for @panelClearRecentAction.
  ///
  /// In ru, this message translates to:
  /// **'Очистить недавние'**
  String get panelClearRecentAction;

  /// No description provided for @panelColorAllTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выберите тон кожи по умолчанию'**
  String get panelColorAllTitle;

  /// No description provided for @panelGifsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'GIF не найдены'**
  String get panelGifsEmpty;

  /// No description provided for @panelStickersEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Стикеров пока нет'**
  String get panelStickersEmpty;

  /// No description provided for @panelGifsFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить GIF'**
  String get panelGifsFailed;

  /// No description provided for @panelRetryAction.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get panelRetryAction;

  /// No description provided for @panelClearRecentStickersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Очистить недавние стикеры'**
  String get panelClearRecentStickersTitle;

  /// No description provided for @panelClearRecentStickersMessage.
  ///
  /// In ru, this message translates to:
  /// **'Вы хотите очистить все недавние стикеры?'**
  String get panelClearRecentStickersMessage;

  /// No description provided for @panelSendStickerAction.
  ///
  /// In ru, this message translates to:
  /// **'Отправить стикер'**
  String get panelSendStickerAction;

  /// No description provided for @panelSendEmojiAction.
  ///
  /// In ru, this message translates to:
  /// **'Отправить эмодзи'**
  String get panelSendEmojiAction;

  /// No description provided for @panelSendGifAction.
  ///
  /// In ru, this message translates to:
  /// **'Отправить GIF'**
  String get panelSendGifAction;

  /// No description provided for @panelSendWithoutSoundAction.
  ///
  /// In ru, this message translates to:
  /// **'Отправить без звука'**
  String get panelSendWithoutSoundAction;

  /// No description provided for @panelAddToFavouritesAction.
  ///
  /// In ru, this message translates to:
  /// **'Добавить в избранное'**
  String get panelAddToFavouritesAction;

  /// No description provided for @panelRemoveFromFavouritesAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить из избранного'**
  String get panelRemoveFromFavouritesAction;

  /// No description provided for @panelViewPackAction.
  ///
  /// In ru, this message translates to:
  /// **'Показать набор'**
  String get panelViewPackAction;

  /// No description provided for @panelDeleteFromRecentAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить из недавних'**
  String get panelDeleteFromRecentAction;

  /// No description provided for @panelCopyEmojiAction.
  ///
  /// In ru, this message translates to:
  /// **'Копировать эмодзи'**
  String get panelCopyEmojiAction;

  /// No description provided for @panelSaveGifAction.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить в GIF'**
  String get panelSaveGifAction;

  /// No description provided for @panelDeleteGifAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get panelDeleteGifAction;

  /// No description provided for @panelRemovePackAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить набор'**
  String get panelRemovePackAction;

  /// No description provided for @panelUnavailableTab.
  ///
  /// In ru, this message translates to:
  /// **'{label}, недоступно'**
  String panelUnavailableTab(String label);

  /// No description provided for @composerMessageHint.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение'**
  String get composerMessageHint;

  /// No description provided for @composerSendAction.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get composerSendAction;

  /// No description provided for @composerConfirmEditAction.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить изменения'**
  String get composerConfirmEditAction;

  /// No description provided for @composerRecordVoiceAction.
  ///
  /// In ru, this message translates to:
  /// **'Записать голосовое сообщение'**
  String get composerRecordVoiceAction;

  /// No description provided for @composerAttachAction.
  ///
  /// In ru, this message translates to:
  /// **'Прикрепить'**
  String get composerAttachAction;

  /// No description provided for @composerShowPanelAction.
  ///
  /// In ru, this message translates to:
  /// **'Показать панель эмодзи'**
  String get composerShowPanelAction;

  /// No description provided for @composerShowKeyboardAction.
  ///
  /// In ru, this message translates to:
  /// **'Показать клавиатуру'**
  String get composerShowKeyboardAction;

  /// No description provided for @composerDismissHeaderAction.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get composerDismissHeaderAction;

  /// No description provided for @composerPastePlainAction.
  ///
  /// In ru, this message translates to:
  /// **'Вставить без форматирования'**
  String get composerPastePlainAction;

  /// No description provided for @composerReplyTo.
  ///
  /// In ru, this message translates to:
  /// **'Ответ для {name}'**
  String composerReplyTo(String name);

  /// No description provided for @composerEditingMessage.
  ///
  /// In ru, this message translates to:
  /// **'Редактирование сообщения'**
  String get composerEditingMessage;

  /// No description provided for @composerUnavailableAction.
  ///
  /// In ru, this message translates to:
  /// **'{label}, недоступно'**
  String composerUnavailableAction(String label);

  /// No description provided for @composerSlowModeStarted.
  ///
  /// In ru, this message translates to:
  /// **'Медленный режим: отправить снова можно через {countdown}'**
  String composerSlowModeStarted(String countdown);

  /// No description provided for @composerSlowModeEnded.
  ///
  /// In ru, this message translates to:
  /// **'Можно отправить сообщение'**
  String get composerSlowModeEnded;

  /// No description provided for @draftOptionsLinkTitle.
  ///
  /// In ru, this message translates to:
  /// **'Предпросмотр ссылки'**
  String get draftOptionsLinkTitle;

  /// No description provided for @draftOptionsLinkSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Вы можете настроить ссылку'**
  String get draftOptionsLinkSubtitle;

  /// No description provided for @draftOptionsMoveUp.
  ///
  /// In ru, this message translates to:
  /// **'Переместить вверх'**
  String get draftOptionsMoveUp;

  /// No description provided for @draftOptionsMoveDown.
  ///
  /// In ru, this message translates to:
  /// **'Переместить вниз'**
  String get draftOptionsMoveDown;

  /// No description provided for @draftOptionsEnlargePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Увеличить фото'**
  String get draftOptionsEnlargePhoto;

  /// No description provided for @draftOptionsShrinkPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Уменьшить фото'**
  String get draftOptionsShrinkPhoto;

  /// No description provided for @draftOptionsEnlargeVideo.
  ///
  /// In ru, this message translates to:
  /// **'Увеличить видео'**
  String get draftOptionsEnlargeVideo;

  /// No description provided for @draftOptionsShrinkVideo.
  ///
  /// In ru, this message translates to:
  /// **'Уменьшить видео'**
  String get draftOptionsShrinkVideo;

  /// No description provided for @draftOptionsApplyChanges.
  ///
  /// In ru, this message translates to:
  /// **'Применить изменения'**
  String get draftOptionsApplyChanges;

  /// No description provided for @draftOptionsDoNotPreview.
  ///
  /// In ru, this message translates to:
  /// **'Не показывать превью'**
  String get draftOptionsDoNotPreview;

  /// No description provided for @draftOptionsRemovePreview.
  ///
  /// In ru, this message translates to:
  /// **'Убрать превью'**
  String get draftOptionsRemovePreview;

  /// No description provided for @draftOptionsChooseLinkHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на ссылку, чтобы выбрать'**
  String get draftOptionsChooseLinkHint;

  /// No description provided for @draftOptionsSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get draftOptionsSave;

  /// No description provided for @draftOptionsCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get draftOptionsCancel;

  /// No description provided for @draftOptionsDismiss.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get draftOptionsDismiss;

  /// No description provided for @draftOptionsLoadingPreview.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка превью'**
  String get draftOptionsLoadingPreview;

  /// No description provided for @draftOptionsPreviewLoaded.
  ///
  /// In ru, this message translates to:
  /// **'Превью загружено'**
  String get draftOptionsPreviewLoaded;

  /// No description provided for @formattingQuoteAction.
  ///
  /// In ru, this message translates to:
  /// **'Цитата'**
  String get formattingQuoteAction;

  /// No description provided for @formattingSpoilerAction.
  ///
  /// In ru, this message translates to:
  /// **'Спойлер'**
  String get formattingSpoilerAction;

  /// No description provided for @formattingBoldAction.
  ///
  /// In ru, this message translates to:
  /// **'Жирный'**
  String get formattingBoldAction;

  /// No description provided for @formattingItalicAction.
  ///
  /// In ru, this message translates to:
  /// **'Курсив'**
  String get formattingItalicAction;

  /// No description provided for @formattingMonoAction.
  ///
  /// In ru, this message translates to:
  /// **'Моноширинный'**
  String get formattingMonoAction;

  /// No description provided for @formattingStrikethroughAction.
  ///
  /// In ru, this message translates to:
  /// **'Зачёркнутый'**
  String get formattingStrikethroughAction;

  /// No description provided for @formattingUnderlineAction.
  ///
  /// In ru, this message translates to:
  /// **'Подчёркнутый'**
  String get formattingUnderlineAction;

  /// No description provided for @formattingCreateLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Создать ссылку'**
  String get formattingCreateLinkAction;

  /// No description provided for @formattingEditLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Изменить ссылку'**
  String get formattingEditLinkAction;

  /// No description provided for @formattingRemoveLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ссылку'**
  String get formattingRemoveLinkAction;

  /// No description provided for @formattingCodeBlockAction.
  ///
  /// In ru, this message translates to:
  /// **'Блок кода'**
  String get formattingCodeBlockAction;

  /// No description provided for @formattingHeadingAction.
  ///
  /// In ru, this message translates to:
  /// **'Заголовок {level}'**
  String formattingHeadingAction(int level);

  /// No description provided for @formattingHorizontalRuleAction.
  ///
  /// In ru, this message translates to:
  /// **'Разделитель'**
  String get formattingHorizontalRuleAction;

  /// No description provided for @formattingBulletListAction.
  ///
  /// In ru, this message translates to:
  /// **'Маркированный список'**
  String get formattingBulletListAction;

  /// No description provided for @formattingNumberedListAction.
  ///
  /// In ru, this message translates to:
  /// **'Нумерованный список'**
  String get formattingNumberedListAction;

  /// No description provided for @formattingClearFormattingAction.
  ///
  /// In ru, this message translates to:
  /// **'Очистить форматирование'**
  String get formattingClearFormattingAction;

  /// No description provided for @formattingMoreAction.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get formattingMoreAction;

  /// No description provided for @formattingBackAction.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get formattingBackAction;

  /// No description provided for @formattingBulletListItem.
  ///
  /// In ru, this message translates to:
  /// **'Пункт маркированного списка'**
  String get formattingBulletListItem;

  /// No description provided for @formattingNumberedListItem.
  ///
  /// In ru, this message translates to:
  /// **'Пункт нумерованного списка {number}'**
  String formattingNumberedListItem(int number);

  /// No description provided for @editMenuUndoAction.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get editMenuUndoAction;

  /// No description provided for @editMenuRedoAction.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get editMenuRedoAction;

  /// No description provided for @editMenuCutAction.
  ///
  /// In ru, this message translates to:
  /// **'Вырезать'**
  String get editMenuCutAction;

  /// No description provided for @editMenuCopyAction.
  ///
  /// In ru, this message translates to:
  /// **'Копировать'**
  String get editMenuCopyAction;

  /// No description provided for @editMenuPasteAction.
  ///
  /// In ru, this message translates to:
  /// **'Вставить'**
  String get editMenuPasteAction;

  /// No description provided for @editMenuDeleteAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get editMenuDeleteAction;

  /// No description provided for @editMenuSelectAllAction.
  ///
  /// In ru, this message translates to:
  /// **'Выделить всё'**
  String get editMenuSelectAllAction;

  /// No description provided for @editMenuFormattingMenu.
  ///
  /// In ru, this message translates to:
  /// **'Форматирование'**
  String get editMenuFormattingMenu;

  /// No description provided for @editMenuBoldAction.
  ///
  /// In ru, this message translates to:
  /// **'Жирный'**
  String get editMenuBoldAction;

  /// No description provided for @editMenuItalicAction.
  ///
  /// In ru, this message translates to:
  /// **'Курсив'**
  String get editMenuItalicAction;

  /// No description provided for @editMenuUnderlineAction.
  ///
  /// In ru, this message translates to:
  /// **'Подчёркнутый'**
  String get editMenuUnderlineAction;

  /// No description provided for @editMenuStrikethroughAction.
  ///
  /// In ru, this message translates to:
  /// **'Зачёркнутый'**
  String get editMenuStrikethroughAction;

  /// No description provided for @editMenuQuoteAction.
  ///
  /// In ru, this message translates to:
  /// **'Цитата'**
  String get editMenuQuoteAction;

  /// No description provided for @editMenuMonospaceAction.
  ///
  /// In ru, this message translates to:
  /// **'Моноширинный'**
  String get editMenuMonospaceAction;

  /// No description provided for @editMenuSpoilerAction.
  ///
  /// In ru, this message translates to:
  /// **'Спойлер'**
  String get editMenuSpoilerAction;

  /// No description provided for @editMenuCreateLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Создать ссылку'**
  String get editMenuCreateLinkAction;

  /// No description provided for @editMenuEditLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Изменить ссылку'**
  String get editMenuEditLinkAction;

  /// No description provided for @editMenuClearFormattingAction.
  ///
  /// In ru, this message translates to:
  /// **'Очистить форматирование'**
  String get editMenuClearFormattingAction;

  /// No description provided for @editMenuPastePlainAction.
  ///
  /// In ru, this message translates to:
  /// **'Вставить без форматирования'**
  String get editMenuPastePlainAction;

  /// No description provided for @editMenuCodeBlockAction.
  ///
  /// In ru, this message translates to:
  /// **'Блок кода'**
  String get editMenuCodeBlockAction;

  /// No description provided for @editMenuRemoveLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить ссылку'**
  String get editMenuRemoveLinkAction;

  /// No description provided for @editMenuBulletListAction.
  ///
  /// In ru, this message translates to:
  /// **'Маркированный список'**
  String get editMenuBulletListAction;

  /// No description provided for @editMenuNumberedListAction.
  ///
  /// In ru, this message translates to:
  /// **'Нумерованный список'**
  String get editMenuNumberedListAction;

  /// No description provided for @editMenuSpellingMenu.
  ///
  /// In ru, this message translates to:
  /// **'Проверка орфографии'**
  String get editMenuSpellingMenu;

  /// No description provided for @editMenuAddToDictionaryAction.
  ///
  /// In ru, this message translates to:
  /// **'Добавить в словарь'**
  String get editMenuAddToDictionaryAction;

  /// No description provided for @editMenuIgnoreWordAction.
  ///
  /// In ru, this message translates to:
  /// **'Пропустить слово'**
  String get editMenuIgnoreWordAction;

  /// No description provided for @editMenuRemoveFromDictionaryAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить из словаря'**
  String get editMenuRemoveFromDictionaryAction;

  /// No description provided for @packSheetAddStickers.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Добавить {count} стикер} few{Добавить {count} стикера} many{Добавить {count} стикеров} other{Добавить {count} стикеров}}'**
  String packSheetAddStickers(int count);

  /// No description provided for @packSheetRemoveStickers.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Удалить {count} стикер} few{Удалить {count} стикера} many{Удалить {count} стикеров} other{Удалить {count} стикеров}}'**
  String packSheetRemoveStickers(int count);

  /// No description provided for @packSheetAddMasks.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Добавить {count} маску} few{Добавить {count} маски} many{Добавить {count} масок} other{Добавить {count} масок}}'**
  String packSheetAddMasks(int count);

  /// No description provided for @packSheetRemoveMasks.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Удалить {count} маску} few{Удалить {count} маски} many{Удалить {count} масок} other{Удалить {count} масок}}'**
  String packSheetRemoveMasks(int count);

  /// No description provided for @packSheetAddEmoji.
  ///
  /// In ru, this message translates to:
  /// **'Добавить {count} эмодзи'**
  String packSheetAddEmoji(int count);

  /// No description provided for @packSheetRemoveEmoji.
  ///
  /// In ru, this message translates to:
  /// **'Удалить {count} эмодзи'**
  String packSheetRemoveEmoji(int count);

  /// No description provided for @packSheetAddEmojiPacks.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Добавить {count} набор эмодзи} few{Добавить {count} набора эмодзи} many{Добавить {count} наборов эмодзи} other{Добавить {count} наборов эмодзи}}'**
  String packSheetAddEmojiPacks(int count);

  /// No description provided for @packSheetRemoveEmojiPacks.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Удалить {count} набор эмодзи} few{Удалить {count} набора эмодзи} many{Удалить {count} наборов эмодзи} other{Удалить {count} наборов эмодзи}}'**
  String packSheetRemoveEmojiPacks(int count);

  /// No description provided for @packSheetEmojiCount.
  ///
  /// In ru, this message translates to:
  /// **'{count} эмодзи'**
  String packSheetEmojiCount(int count);

  /// No description provided for @packSheetAddPackAction.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get packSheetAddPackAction;

  /// No description provided for @packSheetRemovePackAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get packSheetRemovePackAction;

  /// No description provided for @packSheetAddStickersLabel.
  ///
  /// In ru, this message translates to:
  /// **'Добавить стикеры'**
  String get packSheetAddStickersLabel;

  /// No description provided for @packSheetAddEmojiLabel.
  ///
  /// In ru, this message translates to:
  /// **'Добавить эмодзи'**
  String get packSheetAddEmojiLabel;

  /// No description provided for @packSheetRemoveStickersLabel.
  ///
  /// In ru, this message translates to:
  /// **'Удалить стикеры'**
  String get packSheetRemoveStickersLabel;

  /// No description provided for @packSheetRemoveEmojiLabel.
  ///
  /// In ru, this message translates to:
  /// **'Удалить эмодзи'**
  String get packSheetRemoveEmojiLabel;

  /// No description provided for @packSheetCloseAction.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get packSheetCloseAction;

  /// No description provided for @packSheetShareAction.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get packSheetShareAction;

  /// No description provided for @packSheetCopyLinkAction.
  ///
  /// In ru, this message translates to:
  /// **'Копировать ссылку'**
  String get packSheetCopyLinkAction;

  /// No description provided for @packSheetMoreOptionsLabel.
  ///
  /// In ru, this message translates to:
  /// **'Другие действия'**
  String get packSheetMoreOptionsLabel;

  /// No description provided for @packSheetLinkCopied.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка скопирована в буфер обмена'**
  String get packSheetLinkCopied;

  /// No description provided for @packSheetStickersNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры не найдены'**
  String get packSheetStickersNotFound;

  /// No description provided for @packSheetEmojiNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Набор эмодзи не найден.'**
  String get packSheetEmojiNotFound;

  /// No description provided for @packSheetStickersAdded.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры добавлены.'**
  String get packSheetStickersAdded;

  /// No description provided for @packSheetStickersAddedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набор «{title}» добавлен в ваши стикеры.'**
  String packSheetStickersAddedInfo(String title);

  /// No description provided for @packSheetMasksAdded.
  ///
  /// In ru, this message translates to:
  /// **'Маски добавлены.'**
  String get packSheetMasksAdded;

  /// No description provided for @packSheetMasksAddedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набор «{title}» добавлен в ваши маски.'**
  String packSheetMasksAddedInfo(String title);

  /// No description provided for @packSheetEmojiAdded.
  ///
  /// In ru, this message translates to:
  /// **'Эмодзи добавлены.'**
  String get packSheetEmojiAdded;

  /// No description provided for @packSheetEmojiAddedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набор «{title}» добавлен в ваши эмодзи.'**
  String packSheetEmojiAddedInfo(String title);

  /// No description provided for @packSheetEmojiPacksAddedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено наборов эмодзи: {count}.'**
  String packSheetEmojiPacksAddedInfo(int count);

  /// No description provided for @packSheetStickersRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры удалены.'**
  String get packSheetStickersRemoved;

  /// No description provided for @packSheetStickersRemovedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набора «{title}» больше нет в ваших стикерах.'**
  String packSheetStickersRemovedInfo(String title);

  /// No description provided for @packSheetMasksRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Маски удалены.'**
  String get packSheetMasksRemoved;

  /// No description provided for @packSheetMasksRemovedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набора «{title}» больше нет в ваших масках.'**
  String packSheetMasksRemovedInfo(String title);

  /// No description provided for @packSheetEmojiRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Эмодзи удалены.'**
  String get packSheetEmojiRemoved;

  /// No description provided for @packSheetEmojiRemovedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набора «{title}» больше нет в ваших эмодзи.'**
  String packSheetEmojiRemovedInfo(String title);

  /// No description provided for @packSheetEmojiPacksRemovedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Удалено наборов эмодзи: {count}.'**
  String packSheetEmojiPacksRemovedInfo(int count);

  /// No description provided for @packSheetStickersArchived.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры в архиве.'**
  String get packSheetStickersArchived;

  /// No description provided for @packSheetStickersArchivedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набор «{title}» перемещён в архив.'**
  String packSheetStickersArchivedInfo(String title);

  /// No description provided for @packSheetMasksArchived.
  ///
  /// In ru, this message translates to:
  /// **'Маски в архиве.'**
  String get packSheetMasksArchived;

  /// No description provided for @packSheetMasksArchivedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набор «{title}» перемещён в архив.'**
  String packSheetMasksArchivedInfo(String title);

  /// No description provided for @packSheetEmojiArchived.
  ///
  /// In ru, this message translates to:
  /// **'Эмодзи в архиве.'**
  String get packSheetEmojiArchived;

  /// No description provided for @packSheetEmojiArchivedInfo.
  ///
  /// In ru, this message translates to:
  /// **'Набор «{title}» перемещён в архив.'**
  String packSheetEmojiArchivedInfo(String title);

  /// No description provided for @packSheetUndoAction.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get packSheetUndoAction;

  /// No description provided for @bulletinUndoAction.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get bulletinUndoAction;

  /// No description provided for @bulletinDismissAction.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get bulletinDismissAction;

  /// No description provided for @attachDiscardSelectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отменить выбор?'**
  String get attachDiscardSelectionTitle;

  /// No description provided for @attachLibraryHighQuality.
  ///
  /// In ru, this message translates to:
  /// **'HD'**
  String get attachLibraryHighQuality;

  /// No description provided for @attachDiscardSelectionMessage.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть меню вложений?'**
  String get attachDiscardSelectionMessage;

  /// No description provided for @attachDiscardSelectionConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get attachDiscardSelectionConfirm;

  /// No description provided for @attachDiscardSelectionKeep.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get attachDiscardSelectionKeep;

  /// No description provided for @attachCancelSelectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отменить выбор?'**
  String get attachCancelSelectionTitle;

  /// No description provided for @attachCancelSelectionConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Да'**
  String get attachCancelSelectionConfirm;

  /// No description provided for @attachCancelSelectionKeep.
  ///
  /// In ru, this message translates to:
  /// **'Нет'**
  String get attachCancelSelectionKeep;

  /// No description provided for @attachGalleryTab.
  ///
  /// In ru, this message translates to:
  /// **'Галерея'**
  String get attachGalleryTab;

  /// No description provided for @attachFilesTab.
  ///
  /// In ru, this message translates to:
  /// **'Файл'**
  String get attachFilesTab;

  /// No description provided for @attachPermissionNeeded.
  ///
  /// In ru, this message translates to:
  /// **'Нужен доступ'**
  String get attachPermissionNeeded;

  /// No description provided for @attachCaptionPlaceholder.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подпись…'**
  String get attachCaptionPlaceholder;

  /// No description provided for @attachSendAction.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get attachSendAction;

  /// No description provided for @attachMoreOptions.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get attachMoreOptions;

  /// No description provided for @attachSendSilently.
  ///
  /// In ru, this message translates to:
  /// **'Отправить без звука'**
  String get attachSendSilently;

  /// No description provided for @attachSchedule.
  ///
  /// In ru, this message translates to:
  /// **'Отложить'**
  String get attachSchedule;

  /// No description provided for @attachSendWhenOnline.
  ///
  /// In ru, this message translates to:
  /// **'Отправить, когда будет в сети'**
  String get attachSendWhenOnline;

  /// No description provided for @attachCaptionAbove.
  ///
  /// In ru, this message translates to:
  /// **'Подпись сверху'**
  String get attachCaptionAbove;

  /// No description provided for @attachCaptionBelow.
  ///
  /// In ru, this message translates to:
  /// **'Подпись снизу'**
  String get attachCaptionBelow;

  /// No description provided for @attachOpenExternal.
  ///
  /// In ru, this message translates to:
  /// **'Открыть во внешнем приложении'**
  String get attachOpenExternal;

  /// No description provided for @attachSendAsFile.
  ///
  /// In ru, this message translates to:
  /// **'Отправить как файл'**
  String get attachSendAsFile;

  /// No description provided for @attachSendAsFiles.
  ///
  /// In ru, this message translates to:
  /// **'Отправить как файлы'**
  String get attachSendAsFiles;

  /// No description provided for @attachSendWithoutGrouping.
  ///
  /// In ru, this message translates to:
  /// **'Отправить без группировки'**
  String get attachSendWithoutGrouping;

  /// No description provided for @attachEnableSpoiler.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть под спойлер'**
  String get attachEnableSpoiler;

  /// No description provided for @attachDisableSpoiler.
  ///
  /// In ru, this message translates to:
  /// **'Убрать спойлер'**
  String get attachDisableSpoiler;

  /// No description provided for @attachHighQuality.
  ///
  /// In ru, this message translates to:
  /// **'Отправить в высоком качестве'**
  String get attachHighQuality;

  /// No description provided for @attachStandardQuality.
  ///
  /// In ru, this message translates to:
  /// **'Отправить в стандартном качестве'**
  String get attachStandardQuality;

  /// No description provided for @attachSendInHd.
  ///
  /// In ru, this message translates to:
  /// **'Отправить в HD'**
  String get attachSendInHd;

  /// No description provided for @attachLibraryPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Фото'**
  String get attachLibraryPhoto;

  /// No description provided for @attachLibraryVideo.
  ///
  /// In ru, this message translates to:
  /// **'Видео'**
  String get attachLibraryVideo;

  /// No description provided for @attachLibraryOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get attachLibraryOpen;

  /// No description provided for @attachLibrarySelect.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать'**
  String get attachLibrarySelect;

  /// No description provided for @attachLibraryGif.
  ///
  /// In ru, this message translates to:
  /// **'GIF'**
  String get attachLibraryGif;

  /// No description provided for @attachLibraryNoAccess.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите доступ к фото и видео'**
  String get attachLibraryNoAccess;

  /// No description provided for @attachLibraryAllowAccess.
  ///
  /// In ru, this message translates to:
  /// **'Разрешить'**
  String get attachLibraryAllowAccess;

  /// No description provided for @attachLibraryEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Нет фото и видео'**
  String get attachLibraryEmpty;

  /// No description provided for @attachChooseFromGallery.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать из галереи'**
  String get attachChooseFromGallery;

  /// No description provided for @attachChooseFromFiles.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать из файлов'**
  String get attachChooseFromFiles;

  /// No description provided for @attachRecentFiles.
  ///
  /// In ru, this message translates to:
  /// **'Недавние файлы'**
  String get attachRecentFiles;

  /// No description provided for @attachSendPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Отправить фото'**
  String get attachSendPhoto;

  /// No description provided for @attachSendVideo.
  ///
  /// In ru, this message translates to:
  /// **'Отправить видео'**
  String get attachSendVideo;

  /// No description provided for @attachSendFile.
  ///
  /// In ru, this message translates to:
  /// **'Отправить файл'**
  String get attachSendFile;

  /// No description provided for @attachSendGif.
  ///
  /// In ru, this message translates to:
  /// **'Отправить GIF'**
  String get attachSendGif;

  /// No description provided for @attachGroupItems.
  ///
  /// In ru, this message translates to:
  /// **'Группировать'**
  String get attachGroupItems;

  /// No description provided for @attachSendAsDocuments.
  ///
  /// In ru, this message translates to:
  /// **'Отправить как документы'**
  String get attachSendAsDocuments;

  /// No description provided for @attachRemember.
  ///
  /// In ru, this message translates to:
  /// **'Запомнить'**
  String get attachRemember;

  /// No description provided for @attachAddItems.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get attachAddItems;

  /// No description provided for @attachCancelAction.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get attachCancelAction;

  /// No description provided for @attachDeleteItem.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get attachDeleteItem;

  /// No description provided for @attachReplaceItem.
  ///
  /// In ru, this message translates to:
  /// **'Заменить'**
  String get attachReplaceItem;

  /// No description provided for @attachEditItem.
  ///
  /// In ru, this message translates to:
  /// **'Изменить'**
  String get attachEditItem;

  /// No description provided for @attachSetTimer.
  ///
  /// In ru, this message translates to:
  /// **'Таймер удаления'**
  String get attachSetTimer;

  /// No description provided for @attachSendAsMedia.
  ///
  /// In ru, this message translates to:
  /// **'Отправить как медиа'**
  String get attachSendAsMedia;

  /// No description provided for @attachGroupAll.
  ///
  /// In ru, this message translates to:
  /// **'Группировать все'**
  String get attachGroupAll;

  /// No description provided for @attachUngroupAll.
  ///
  /// In ru, this message translates to:
  /// **'Разгруппировать все'**
  String get attachUngroupAll;

  /// No description provided for @attachPhotosSelected.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано фото: {count}'**
  String attachPhotosSelected(int count);

  /// No description provided for @attachFilesSelected.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано файлов: {count}'**
  String attachFilesSelected(int count);

  /// No description provided for @attachSendPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Отправить {count} фото'**
  String attachSendPhotos(int count);

  /// No description provided for @attachSendVideos.
  ///
  /// In ru, this message translates to:
  /// **'Отправить {count} видео'**
  String attachSendVideos(int count);

  /// No description provided for @attachSendFiles.
  ///
  /// In ru, this message translates to:
  /// **'Отправить {count} файлов'**
  String attachSendFiles(int count);

  /// No description provided for @attachAlbumAllMedia.
  ///
  /// In ru, this message translates to:
  /// **'Галерея'**
  String get attachAlbumAllMedia;

  /// No description provided for @attachAlbumAllPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Все фото'**
  String get attachAlbumAllPhotos;

  /// No description provided for @attachAlbumAllVideos.
  ///
  /// In ru, this message translates to:
  /// **'Все видео'**
  String get attachAlbumAllVideos;

  /// No description provided for @attachAlbumCamera.
  ///
  /// In ru, this message translates to:
  /// **'Камера'**
  String get attachAlbumCamera;

  /// No description provided for @attachAlbumFavourites.
  ///
  /// In ru, this message translates to:
  /// **'Избранное'**
  String get attachAlbumFavourites;

  /// No description provided for @attachLibraryDeniedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доступ к медиа'**
  String get attachLibraryDeniedTitle;

  /// No description provided for @attachLibraryOpenSettings.
  ///
  /// In ru, this message translates to:
  /// **'Открыть настройки'**
  String get attachLibraryOpenSettings;

  /// No description provided for @attachLibraryCamera.
  ///
  /// In ru, this message translates to:
  /// **'Камера'**
  String get attachLibraryCamera;

  /// No description provided for @attachLibraryRestricted.
  ///
  /// In ru, this message translates to:
  /// **'Доступ к медиатеке ограничен'**
  String get attachLibraryRestricted;

  /// No description provided for @attachLibraryLimited.
  ///
  /// In ru, this message translates to:
  /// **'Вы открыли доступ только к части фото и видео'**
  String get attachLibraryLimited;

  /// No description provided for @attachLibraryManage.
  ///
  /// In ru, this message translates to:
  /// **'Управлять'**
  String get attachLibraryManage;

  /// No description provided for @attachLibrarySelectMore.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать ещё фото'**
  String get attachLibrarySelectMore;

  /// No description provided for @attachLibraryChangeSettings.
  ///
  /// In ru, this message translates to:
  /// **'Изменить настройки'**
  String get attachLibraryChangeSettings;

  /// No description provided for @attachLibraryPartial.
  ///
  /// In ru, this message translates to:
  /// **'Доступны только выбранные фото и видео'**
  String get attachLibraryPartial;

  /// No description provided for @attachLibraryCameraDenied.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите доступ к камере'**
  String get attachLibraryCameraDenied;

  /// A month standing alone, as in "January 2026".
  ///
  /// In ru, this message translates to:
  /// **'{month, select, january{Январь} february{Февраль} march{Март} april{Апрель} may{Май} june{Июнь} july{Июль} august{Август} september{Сентябрь} october{Октябрь} november{Ноябрь} december{Декабрь} other{{month}}}'**
  String monthName(String month);

  /// The heading of a month of the photo library; month is a monthName.
  ///
  /// In ru, this message translates to:
  /// **'{month} {year}'**
  String attachLibraryMonth(String month, String year);

  /// No description provided for @attachMediaNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Отправка медиа здесь запрещена'**
  String get attachMediaNotAllowed;

  /// No description provided for @attachCaptureClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get attachCaptureClose;

  /// No description provided for @attachCaptureShutter.
  ///
  /// In ru, this message translates to:
  /// **'Снять'**
  String get attachCaptureShutter;

  /// No description provided for @attachCaptureSwitchCamera.
  ///
  /// In ru, this message translates to:
  /// **'Сменить камеру'**
  String get attachCaptureSwitchCamera;

  /// No description provided for @attachCaptureFlash.
  ///
  /// In ru, this message translates to:
  /// **'Вспышка'**
  String get attachCaptureFlash;

  /// No description provided for @attachCaptureVideoNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Здесь нельзя отправлять видео'**
  String get attachCaptureVideoNotAllowed;

  /// No description provided for @attachCaptureVideoMode.
  ///
  /// In ru, this message translates to:
  /// **'Видео'**
  String get attachCaptureVideoMode;

  /// No description provided for @attachCapturePhotoMode.
  ///
  /// In ru, this message translates to:
  /// **'Фото'**
  String get attachCapturePhotoMode;

  /// No description provided for @attachCaptureMicrophoneDenied.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы снимать видео, разрешите доступ к микрофону в настройках'**
  String get attachCaptureMicrophoneDenied;

  /// No description provided for @attachCapturedPhotos.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} фотография} few{{count} фотографии} many{{count} фотографий} other{{count} фотографий}}'**
  String attachCapturedPhotos(int count);

  /// No description provided for @attachCapturedVideos.
  ///
  /// In ru, this message translates to:
  /// **'{count} видео'**
  String attachCapturedVideos(int count);

  /// No description provided for @attachCapturedMedia.
  ///
  /// In ru, this message translates to:
  /// **'{count} медиа'**
  String attachCapturedMedia(int count);

  /// No description provided for @attachCaptionAddPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фото'**
  String get attachCaptionAddPhoto;

  /// No description provided for @attachSelectedPhotos.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Выбрана {count} фотография} few{Выбрано {count} фотографии} many{Выбрано {count} фотографий} other{Выбрано {count} фотографий}}'**
  String attachSelectedPhotos(int count);

  /// No description provided for @attachSelectedVideos.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано {count} видео'**
  String attachSelectedVideos(int count);

  /// No description provided for @attachSelectedMedia.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано {count} медиа'**
  String attachSelectedMedia(int count);

  /// No description provided for @attachSelectionPreviewTitle.
  ///
  /// In ru, this message translates to:
  /// **'Предпросмотр сообщения'**
  String get attachSelectionPreviewTitle;

  /// No description provided for @attachCloseSheet.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get attachCloseSheet;

  /// No description provided for @mediaPhotoKind.
  ///
  /// In ru, this message translates to:
  /// **'Фото'**
  String get mediaPhotoKind;

  /// No description provided for @mediaVideoKind.
  ///
  /// In ru, this message translates to:
  /// **'Видео'**
  String get mediaVideoKind;

  /// No description provided for @mediaAnimationKind.
  ///
  /// In ru, this message translates to:
  /// **'GIF'**
  String get mediaAnimationKind;

  /// No description provided for @mediaFileKind.
  ///
  /// In ru, this message translates to:
  /// **'Файл'**
  String get mediaFileKind;

  /// A file size: 1.2 MB. The value is formatted already.
  ///
  /// In ru, this message translates to:
  /// **'{unit, select, b{{value} Б} kb{{value} КБ} mb{{value} МБ} gb{{value} ГБ} other{{value}}}'**
  String byteSize(String unit, String value);

  /// No description provided for @mediaDownloading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка'**
  String get mediaDownloading;

  /// No description provided for @mediaDownloadingPercent.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка, {percent}%'**
  String mediaDownloadingPercent(int percent);

  /// No description provided for @mediaDownloadAction.
  ///
  /// In ru, this message translates to:
  /// **'Скачать'**
  String get mediaDownloadAction;

  /// No description provided for @mediaCancelDownloadAction.
  ///
  /// In ru, this message translates to:
  /// **'Отменить загрузку'**
  String get mediaCancelDownloadAction;

  /// No description provided for @mediaOptionsAction.
  ///
  /// In ru, this message translates to:
  /// **'Другие действия'**
  String get mediaOptionsAction;

  /// No description provided for @mediaPagePreview.
  ///
  /// In ru, this message translates to:
  /// **'Предпросмотр страницы'**
  String get mediaPagePreview;

  /// No description provided for @mediaFileDownload.
  ///
  /// In ru, this message translates to:
  /// **'СКАЧАТЬ'**
  String get mediaFileDownload;

  /// No description provided for @mediaFileOpenWith.
  ///
  /// In ru, this message translates to:
  /// **'ОТКРЫТЬ В'**
  String get mediaFileOpenWith;

  /// No description provided for @mediaFileCancel.
  ///
  /// In ru, this message translates to:
  /// **'ОТМЕНА'**
  String get mediaFileCancel;

  /// No description provided for @connectionWaitingForNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Ожидание сети…'**
  String get connectionWaitingForNetwork;

  /// No description provided for @connectionConnecting.
  ///
  /// In ru, this message translates to:
  /// **'Соединение…'**
  String get connectionConnecting;

  /// No description provided for @connectionUpdating.
  ///
  /// In ru, this message translates to:
  /// **'Обновление…'**
  String get connectionUpdating;

  /// No description provided for @chatListDraft.
  ///
  /// In ru, this message translates to:
  /// **'Черновик'**
  String get chatListDraft;

  /// No description provided for @chatListYou.
  ///
  /// In ru, this message translates to:
  /// **'Вы'**
  String get chatListYou;

  /// No description provided for @chatListArchivedChats.
  ///
  /// In ru, this message translates to:
  /// **'Архив'**
  String get chatListArchivedChats;

  /// No description provided for @chatListLoadMoreFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить чаты'**
  String get chatListLoadMoreFailed;

  /// No description provided for @chatListRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get chatListRetry;

  /// No description provided for @weekdayShort.
  ///
  /// In ru, this message translates to:
  /// **'{weekday, select, monday{пн} tuesday{вт} wednesday{ср} thursday{чт} friday{пт} saturday{сб} sunday{вс} other{{weekday}}}'**
  String weekdayShort(String weekday);

  /// A month beside its day, shortened.
  ///
  /// In ru, this message translates to:
  /// **'{month, select, january{янв.} february{февр.} march{мар.} april{апр.} may{мая} june{июн.} july{июл.} august{авг.} september{сент.} october{окт.} november{нояб.} december{дек.} other{{month}}}'**
  String monthShort(String month);

  /// The date of a chat of this year; month is a monthShort.
  ///
  /// In ru, this message translates to:
  /// **'{day} {month}'**
  String chatListDayMonth(String day, String month);

  /// A whole date in digits, each part of two.
  ///
  /// In ru, this message translates to:
  /// **'{day}.{month}.{year}'**
  String numericDate(String day, String month, String year);

  /// No description provided for @chatListUnread.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} непрочитанное сообщение} few{{count} непрочитанных сообщения} many{{count} непрочитанных сообщений} other{{count} непрочитанных сообщений}}'**
  String chatListUnread(int count);

  /// No description provided for @chatListMentioned.
  ///
  /// In ru, this message translates to:
  /// **'Упоминание'**
  String get chatListMentioned;

  /// No description provided for @chatListReacted.
  ///
  /// In ru, this message translates to:
  /// **'Непрочитанные реакции'**
  String get chatListReacted;

  /// No description provided for @chatListMarkedUnread.
  ///
  /// In ru, this message translates to:
  /// **'Отмечен непрочитанным'**
  String get chatListMarkedUnread;

  /// No description provided for @chatListPinned.
  ///
  /// In ru, this message translates to:
  /// **'Закреплён'**
  String get chatListPinned;

  /// No description provided for @chatListMuted.
  ///
  /// In ru, this message translates to:
  /// **'Без звука'**
  String get chatListMuted;

  /// No description provided for @chatListSending.
  ///
  /// In ru, this message translates to:
  /// **'Отправляется'**
  String get chatListSending;

  /// No description provided for @chatListSent.
  ///
  /// In ru, this message translates to:
  /// **'Отправлено'**
  String get chatListSent;

  /// No description provided for @chatListRead.
  ///
  /// In ru, this message translates to:
  /// **'Прочитано'**
  String get chatListRead;

  /// No description provided for @chatListFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не отправлено'**
  String get chatListFailed;

  /// No description provided for @chatListPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Фотография'**
  String get chatListPhoto;

  /// No description provided for @chatListVideo.
  ///
  /// In ru, this message translates to:
  /// **'Видео'**
  String get chatListVideo;

  /// No description provided for @chatListGif.
  ///
  /// In ru, this message translates to:
  /// **'GIF'**
  String get chatListGif;

  /// No description provided for @chatListSticker.
  ///
  /// In ru, this message translates to:
  /// **'Стикер'**
  String get chatListSticker;

  /// No description provided for @chatListFile.
  ///
  /// In ru, this message translates to:
  /// **'Файл'**
  String get chatListFile;

  /// No description provided for @chatListVoice.
  ///
  /// In ru, this message translates to:
  /// **'Голосовое сообщение'**
  String get chatListVoice;

  /// No description provided for @chatListRoundVideo.
  ///
  /// In ru, this message translates to:
  /// **'Видеосообщение'**
  String get chatListRoundVideo;

  /// No description provided for @chatListLocation.
  ///
  /// In ru, this message translates to:
  /// **'Геопозиция'**
  String get chatListLocation;

  /// No description provided for @chatListContact.
  ///
  /// In ru, this message translates to:
  /// **'Контакт'**
  String get chatListContact;

  /// No description provided for @chatListAlbum.
  ///
  /// In ru, this message translates to:
  /// **'Альбом'**
  String get chatListAlbum;

  /// No description provided for @chatListPhotos.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} фотография} few{{count} фотографии} many{{count} фотографий} other{{count} фотографий}}'**
  String chatListPhotos(int count);

  /// No description provided for @chatListMedia.
  ///
  /// In ru, this message translates to:
  /// **'{count} медиа'**
  String chatListMedia(int count);

  /// No description provided for @chatListHeaderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Чаты'**
  String get chatListHeaderTitle;

  /// No description provided for @chatListHeaderSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get chatListHeaderSearch;

  /// No description provided for @chatListHeaderMoreOptions.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get chatListHeaderMoreOptions;

  /// No description provided for @chatListHeaderSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get chatListHeaderSettings;

  /// No description provided for @chatListFolderAllChats.
  ///
  /// In ru, this message translates to:
  /// **'Все чаты'**
  String get chatListFolderAllChats;

  /// No description provided for @chatListFolderAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get chatListFolderAll;

  /// No description provided for @chatListFolderReorder.
  ///
  /// In ru, this message translates to:
  /// **'Изменить порядок'**
  String get chatListFolderReorder;

  /// No description provided for @chatListFolderEditFolder.
  ///
  /// In ru, this message translates to:
  /// **'Изменить папку'**
  String get chatListFolderEditFolder;

  /// No description provided for @chatListFolderEditFolders.
  ///
  /// In ru, this message translates to:
  /// **'Настроить папки'**
  String get chatListFolderEditFolders;

  /// No description provided for @chatListFolderMuteAll.
  ///
  /// In ru, this message translates to:
  /// **'Выключить уведомления'**
  String get chatListFolderMuteAll;

  /// No description provided for @chatListFolderUnmuteAll.
  ///
  /// In ru, this message translates to:
  /// **'Включить уведомления'**
  String get chatListFolderUnmuteAll;

  /// No description provided for @chatListFolderMarkAllAsRead.
  ///
  /// In ru, this message translates to:
  /// **'Прочитать все'**
  String get chatListFolderMarkAllAsRead;

  /// No description provided for @chatListFolderDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get chatListFolderDelete;

  /// No description provided for @chatListFolderDeleteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить папку'**
  String get chatListFolderDeleteTitle;

  /// No description provided for @chatListFolderDeleteQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите удалить эту папку?'**
  String get chatListFolderDeleteQuestion;

  /// No description provided for @chatListFolderDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get chatListFolderDone;

  /// No description provided for @chatListFolderRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить папку'**
  String get chatListFolderRemove;

  /// No description provided for @chatListFolderEmptyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Чатов не найдено'**
  String get chatListFolderEmptyTitle;

  /// No description provided for @chatListFolderEmptyMessage.
  ///
  /// In ru, this message translates to:
  /// **'В этой папке пока нет чатов.'**
  String get chatListFolderEmptyMessage;

  /// No description provided for @chatListFolderAddToFolder.
  ///
  /// In ru, this message translates to:
  /// **'Добавить в папку'**
  String get chatListFolderAddToFolder;

  /// No description provided for @chatListFolderAddedChat.
  ///
  /// In ru, this message translates to:
  /// **'Чат добавлен в «{folder}»'**
  String chatListFolderAddedChat(String folder);

  /// No description provided for @chatListFolderAddedChats.
  ///
  /// In ru, this message translates to:
  /// **'Чатов добавлено в «{folder}»: {count}'**
  String chatListFolderAddedChats(int count, String folder);

  /// No description provided for @chatListFolderFolderLimit.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит папок.'**
  String get chatListFolderFolderLimit;

  /// No description provided for @chatListFolderChatLimit.
  ///
  /// In ru, this message translates to:
  /// **'В эту папку нельзя добавить больше чатов.'**
  String get chatListFolderChatLimit;

  /// No description provided for @chatListSwipeArchive.
  ///
  /// In ru, this message translates to:
  /// **'В архив'**
  String get chatListSwipeArchive;

  /// No description provided for @chatListSwipeUnarchive.
  ///
  /// In ru, this message translates to:
  /// **'Из архива'**
  String get chatListSwipeUnarchive;

  /// No description provided for @chatListSwipePin.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить'**
  String get chatListSwipePin;

  /// No description provided for @chatListSwipeUnpin.
  ///
  /// In ru, this message translates to:
  /// **'Открепить'**
  String get chatListSwipeUnpin;

  /// No description provided for @chatListSwipeRead.
  ///
  /// In ru, this message translates to:
  /// **'Прочитано'**
  String get chatListSwipeRead;

  /// No description provided for @chatListSwipeUnread.
  ///
  /// In ru, this message translates to:
  /// **'Не прочитано'**
  String get chatListSwipeUnread;

  /// No description provided for @chatListSwipeMute.
  ///
  /// In ru, this message translates to:
  /// **'Без звука'**
  String get chatListSwipeMute;

  /// No description provided for @chatListSwipeUnmute.
  ///
  /// In ru, this message translates to:
  /// **'Со звуком'**
  String get chatListSwipeUnmute;

  /// No description provided for @chatListSwipeDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get chatListSwipeDelete;

  /// No description provided for @chatListSwipeHideArchive.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть'**
  String get chatListSwipeHideArchive;

  /// No description provided for @chatListSwipePinArchive.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить'**
  String get chatListSwipePinArchive;

  /// No description provided for @chatListActionMarkAsRead.
  ///
  /// In ru, this message translates to:
  /// **'Пометить как прочитанное'**
  String get chatListActionMarkAsRead;

  /// No description provided for @chatListActionMarkAsUnread.
  ///
  /// In ru, this message translates to:
  /// **'Пометить как непрочитанное'**
  String get chatListActionMarkAsUnread;

  /// No description provided for @chatListActionPin.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить'**
  String get chatListActionPin;

  /// No description provided for @chatListActionUnpin.
  ///
  /// In ru, this message translates to:
  /// **'Открепить'**
  String get chatListActionUnpin;

  /// No description provided for @chatListActionMute.
  ///
  /// In ru, this message translates to:
  /// **'Выключить уведомления'**
  String get chatListActionMute;

  /// No description provided for @chatListActionUnmute.
  ///
  /// In ru, this message translates to:
  /// **'Включить уведомления'**
  String get chatListActionUnmute;

  /// No description provided for @chatListActionArchive.
  ///
  /// In ru, this message translates to:
  /// **'Архивировать'**
  String get chatListActionArchive;

  /// No description provided for @chatListActionUnarchive.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть из архива'**
  String get chatListActionUnarchive;

  /// No description provided for @chatListActionDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get chatListActionDelete;

  /// No description provided for @chatListActionCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get chatListActionCancel;

  /// No description provided for @chatListActionClearSelection.
  ///
  /// In ru, this message translates to:
  /// **'Снять выделение'**
  String get chatListActionClearSelection;

  /// No description provided for @chatListActionDeleteChatTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить чат'**
  String get chatListActionDeleteChatTitle;

  /// No description provided for @chatListActionDeleteChatQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите удалить чат с **{name}**?'**
  String chatListActionDeleteChatQuestion(String name);

  /// No description provided for @chatListActionDeleteSavedQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите удалить **Избранное**?'**
  String get chatListActionDeleteSavedQuestion;

  /// No description provided for @chatListActionAlsoDeleteFor.
  ///
  /// In ru, this message translates to:
  /// **'Также удалить для {name}'**
  String chatListActionAlsoDeleteFor(String name);

  /// No description provided for @chatListActionDeleteChatButton.
  ///
  /// In ru, this message translates to:
  /// **'Удалить чат'**
  String get chatListActionDeleteChatButton;

  /// No description provided for @chatListActionLeaveGroupTitle.
  ///
  /// In ru, this message translates to:
  /// **'Покинуть группу'**
  String get chatListActionLeaveGroupTitle;

  /// No description provided for @chatListActionDeleteAndLeaveGroupQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите удалить группу **{title}** и покинуть её?'**
  String chatListActionDeleteAndLeaveGroupQuestion(String title);

  /// No description provided for @chatListActionLeaveChannelTitle.
  ///
  /// In ru, this message translates to:
  /// **'Покинуть канал'**
  String get chatListActionLeaveChannelTitle;

  /// No description provided for @chatListActionLeaveChannelQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите покинуть **{title}**?'**
  String chatListActionLeaveChannelQuestion(String title);

  /// No description provided for @chatListActionLeaveChannelButton.
  ///
  /// In ru, this message translates to:
  /// **'Покинуть канал'**
  String get chatListActionLeaveChannelButton;

  /// No description provided for @chatListActionDeleteChatsTitle.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Удалить {count} чат} few{Удалить {count} чата} many{Удалить {count} чатов} other{Удалить {count} чатов}}'**
  String chatListActionDeleteChatsTitle(int count);

  /// No description provided for @chatListActionDeleteChatsQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите удалить выбранные чаты?'**
  String get chatListActionDeleteChatsQuestion;

  /// No description provided for @chatListActionDeleteForBothSides.
  ///
  /// In ru, this message translates to:
  /// **'Удалить у всех, где возможно'**
  String get chatListActionDeleteForBothSides;

  /// No description provided for @chatListActionChatDeleted.
  ///
  /// In ru, this message translates to:
  /// **'Чат удалён'**
  String get chatListActionChatDeleted;

  /// No description provided for @chatListActionChatsDeleted.
  ///
  /// In ru, this message translates to:
  /// **'Чаты удалены.'**
  String get chatListActionChatsDeleted;

  /// No description provided for @chatListActionLeftGroup.
  ///
  /// In ru, this message translates to:
  /// **'Вы покинули группу.'**
  String get chatListActionLeftGroup;

  /// No description provided for @chatListActionLeftChannel.
  ///
  /// In ru, this message translates to:
  /// **'Вы покинули канал.'**
  String get chatListActionLeftChannel;

  /// No description provided for @chatListActionUndo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get chatListActionUndo;

  /// No description provided for @chatListActionNotificationsMuted.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления выключены'**
  String get chatListActionNotificationsMuted;

  /// No description provided for @chatListActionNotificationsMutedFor.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления выключены на {duration}'**
  String chatListActionNotificationsMutedFor(String duration);

  /// No description provided for @chatListActionNotificationsUnmuted.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления включены'**
  String get chatListActionNotificationsUnmuted;

  /// No description provided for @chatListActionChatArchived.
  ///
  /// In ru, this message translates to:
  /// **'Чат перенесён в архив.'**
  String get chatListActionChatArchived;

  /// No description provided for @chatListActionChatsArchived.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} чат в архиве.} few{{count} чата в архиве.} many{{count} чатов в архиве.} other{{count} чатов в архиве.}}'**
  String chatListActionChatsArchived(int count);

  /// No description provided for @chatListActionChatUnarchived.
  ///
  /// In ru, this message translates to:
  /// **'Чат возвращён из архива.'**
  String get chatListActionChatUnarchived;

  /// No description provided for @chatListActionChatsUnarchived.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} чат возвращено из архива.} few{{count} чата возвращено из архива.} many{{count} чатов возвращено из архива.} other{{count} чатов возвращено из архива.}}'**
  String chatListActionChatsUnarchived(int count);

  /// No description provided for @chatListActionPinLimitReached.
  ///
  /// In ru, this message translates to:
  /// **'Больше нельзя закрепить чаты наверху списка.'**
  String get chatListActionPinLimitReached;

  /// No description provided for @chatListActionChatPinned.
  ///
  /// In ru, this message translates to:
  /// **'Чат закреплён'**
  String get chatListActionChatPinned;

  /// No description provided for @chatListActionChatsPinned.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} чат закреплено} few{{count} чата закреплено} many{{count} чатов закреплено} other{{count} чатов закреплено}}'**
  String chatListActionChatsPinned(int count);

  /// No description provided for @chatListActionChatUnpinned.
  ///
  /// In ru, this message translates to:
  /// **'Чат откреплён'**
  String get chatListActionChatUnpinned;

  /// No description provided for @chatListActionChatsUnpinned.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} чат откреплено} few{{count} чата откреплено} many{{count} чатов откреплено} other{{count} чатов откреплено}}'**
  String chatListActionChatsUnpinned(int count);

  /// No description provided for @chatListActionNotifications.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления'**
  String get chatListActionNotifications;

  /// No description provided for @durationHours.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} час} few{{count} часа} many{{count} часов} other{{count} часов}}'**
  String durationHours(int count);

  /// The duration is durationHours or durationDays.
  ///
  /// In ru, this message translates to:
  /// **'Выключить на {duration}'**
  String chatListActionMuteFor(String duration);

  /// No description provided for @durationDays.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} день} few{{count} дня} many{{count} дней} other{{count} дней}}'**
  String durationDays(int count);

  /// No description provided for @chatListActionMuteForever.
  ///
  /// In ru, this message translates to:
  /// **'Выключить'**
  String get chatListActionMuteForever;

  /// No description provided for @chatListArchiveMarkAllAsRead.
  ///
  /// In ru, this message translates to:
  /// **'Прочитать все'**
  String get chatListArchiveMarkAllAsRead;

  /// No description provided for @chatListArchiveHide.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть над списком'**
  String get chatListArchiveHide;

  /// No description provided for @chatListArchivePin.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить в списке'**
  String get chatListArchivePin;

  /// No description provided for @chatListArchiveHidden.
  ///
  /// In ru, this message translates to:
  /// **'Архив скрыт'**
  String get chatListArchiveHidden;

  /// No description provided for @chatListArchiveHiddenHint.
  ///
  /// In ru, this message translates to:
  /// **'Потяните вниз, чтобы увидеть архив.'**
  String get chatListArchiveHiddenHint;

  /// No description provided for @chatListArchiveHiddenInMenu.
  ///
  /// In ru, this message translates to:
  /// **'Архив можно открыть из меню.'**
  String get chatListArchiveHiddenInMenu;

  /// No description provided for @chatListArchivePinned.
  ///
  /// In ru, this message translates to:
  /// **'Архив закреплен'**
  String get chatListArchivePinned;

  /// No description provided for @chatListArchivePullDown.
  ///
  /// In ru, this message translates to:
  /// **'Тяните для вывода архива'**
  String get chatListArchivePullDown;

  /// No description provided for @chatListArchiveRelease.
  ///
  /// In ru, this message translates to:
  /// **'Отпустите для вывода архива'**
  String get chatListArchiveRelease;

  /// No description provided for @chatListArchiveSwipeToHide.
  ///
  /// In ru, this message translates to:
  /// **'Смахните архив влево, чтобы скрыть его.'**
  String get chatListArchiveSwipeToHide;

  /// No description provided for @chatListArchiveHelpTitle.
  ///
  /// In ru, this message translates to:
  /// **'Это Ваш архив'**
  String get chatListArchiveHelpTitle;

  /// No description provided for @chatListArchiveHelpSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Архивированные чаты остаются в архиве, когда приходят новые сообщения.'**
  String get chatListArchiveHelpSubtitle;

  /// No description provided for @chatListArchiveHelpArchivedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Архив чатов'**
  String get chatListArchiveHelpArchivedTitle;

  /// No description provided for @chatListArchiveHelpArchivedText.
  ///
  /// In ru, this message translates to:
  /// **'Чат можно перенести в архив и обратно, проведя по нему влево.'**
  String get chatListArchiveHelpArchivedText;

  /// No description provided for @chatListArchiveHelpHidingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Скрытие архива'**
  String get chatListArchiveHelpHidingTitle;

  /// No description provided for @chatListArchiveHelpHidingText.
  ///
  /// In ru, this message translates to:
  /// **'Архив можно скрыть с главного экрана, проведя по нему влево.'**
  String get chatListArchiveHelpHidingText;

  /// No description provided for @chatListArchiveHelpDone.
  ///
  /// In ru, this message translates to:
  /// **'Понятно'**
  String get chatListArchiveHelpDone;

  /// What the peer of a direct chat is doing, under their name.
  ///
  /// In ru, this message translates to:
  /// **'{action, select, typing{печатает} recordingVoice{записывает голосовое сообщение} recordingRound{записывает видеосообщение} uploadingPhoto{отправляет фото} uploadingVideo{отправляет видео} uploadingFile{отправляет файл} uploadingAudio{отправляет аудио} uploadingRound{отправляет видеосообщение} choosingSticker{выбирает стикер} choosingLocation{выбирает место} choosingContact{выбирает контакт} other{{action}}}'**
  String presenceAction(String action);

  /// What a member of a group is doing.
  ///
  /// In ru, this message translates to:
  /// **'{action, select, typing{{name} печатает} recordingVoice{{name} записывает голосовое сообщение} recordingRound{{name} записывает видеосообщение} uploadingPhoto{{name} отправляет фото} uploadingVideo{{name} отправляет видео} uploadingFile{{name} отправляет файл} uploadingAudio{{name} отправляет аудио} uploadingRound{{name} отправляет видеосообщение} choosingSticker{{name} выбирает стикер} choosingLocation{{name} выбирает место} choosingContact{{name} выбирает контакт} other{{name}}}'**
  String presenceActionOf(String action, String name);

  /// No description provided for @presenceTwoTyping.
  ///
  /// In ru, this message translates to:
  /// **'{first}, {second} печатают'**
  String presenceTwoTyping(String first, String second);

  /// No description provided for @presenceManyTyping.
  ///
  /// In ru, this message translates to:
  /// **'{first}, {second} и ещё {more} печатают'**
  String presenceManyTyping(String first, String second, int more);

  /// No description provided for @presenceOnline.
  ///
  /// In ru, this message translates to:
  /// **'в сети'**
  String get presenceOnline;

  /// No description provided for @presenceLastSeenAt.
  ///
  /// In ru, this message translates to:
  /// **'был(а) в {time}'**
  String presenceLastSeenAt(String time);

  /// No description provided for @presenceLastSeenYesterdayAt.
  ///
  /// In ru, this message translates to:
  /// **'был(а) вчера в {time}'**
  String presenceLastSeenYesterdayAt(String time);

  /// No description provided for @presenceLastSeenDateAt.
  ///
  /// In ru, this message translates to:
  /// **'был(а) {date} в {time}'**
  String presenceLastSeenDateAt(String date, String time);

  /// No description provided for @presenceLastSeenRecently.
  ///
  /// In ru, this message translates to:
  /// **'был(а) недавно'**
  String get presenceLastSeenRecently;

  /// No description provided for @presenceLastSeenWithinWeek.
  ///
  /// In ru, this message translates to:
  /// **'был(а) на этой неделе'**
  String get presenceLastSeenWithinWeek;

  /// No description provided for @presenceLastSeenWithinMonth.
  ///
  /// In ru, this message translates to:
  /// **'был(а) в этом месяце'**
  String get presenceLastSeenWithinMonth;

  /// No description provided for @presenceLastSeenLongAgo.
  ///
  /// In ru, this message translates to:
  /// **'был(а) давно'**
  String get presenceLastSeenLongAgo;

  /// No description provided for @presenceMembers.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} участник} few{{count} участника} many{{count} участников} other{{count} участников}}'**
  String presenceMembers(int count);

  /// members is presenceMembers.
  ///
  /// In ru, this message translates to:
  /// **'{members}, {online} в сети'**
  String presenceMembersOnline(String members, int online);

  /// No description provided for @presenceOnlineLabel.
  ///
  /// In ru, this message translates to:
  /// **'В сети'**
  String get presenceOnlineLabel;

  /// No description provided for @presenceLastSeenPrivacyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Последняя активность'**
  String get presenceLastSeenPrivacyTitle;

  /// No description provided for @presenceLastSeenPrivacyQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Кто видит время моего последнего входа?'**
  String get presenceLastSeenPrivacyQuestion;

  /// Who sees when the user was last seen, by the name of the choice.
  ///
  /// In ru, this message translates to:
  /// **'{who, select, nobody{Никто} other{Все}}'**
  String presenceLastSeenAudience(String who);

  /// No description provided for @presenceLastSeenMyContacts.
  ///
  /// In ru, this message translates to:
  /// **'Мои контакты'**
  String get presenceLastSeenMyContacts;

  /// No description provided for @presenceLastSeenPrivacyInfo.
  ///
  /// In ru, this message translates to:
  /// **'Вы не будете видеть время последнего входа и статус «в сети» тех, с кем не делитесь своим. Вместо этого будет показано примерное время (недавно, на этой неделе, в этом месяце).'**
  String get presenceLastSeenPrivacyInfo;

  /// No description provided for @notificationNewMessage.
  ///
  /// In ru, this message translates to:
  /// **'Новое сообщение'**
  String get notificationNewMessage;

  /// No description provided for @notificationReply.
  ///
  /// In ru, this message translates to:
  /// **'Ответить'**
  String get notificationReply;

  /// messages is notificationNewMessages, chats is notificationFromChats.
  ///
  /// In ru, this message translates to:
  /// **'{messages} из {chats}'**
  String notificationSummary(String messages, String chats);

  /// No description provided for @notificationNewMessages.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} новое сообщение} few{{count} новых сообщения} many{{count} новых сообщений} other{{count} новых сообщений}}'**
  String notificationNewMessages(int count);

  /// No description provided for @notificationFromChats.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} чата} few{{count} чатов} many{{count} чатов} other{{count} чатов}}'**
  String notificationFromChats(int count);

  /// No description provided for @notificationSenderInChat.
  ///
  /// In ru, this message translates to:
  /// **'{sender} @ {chat}'**
  String notificationSenderInChat(String sender, String chat);

  /// No description provided for @notificationSenderLine.
  ///
  /// In ru, this message translates to:
  /// **'{sender}: {text}'**
  String notificationSenderLine(String sender, String text);

  /// No description provided for @notificationPrivateChats.
  ///
  /// In ru, this message translates to:
  /// **'Личные чаты'**
  String get notificationPrivateChats;

  /// No description provided for @notificationGroups.
  ///
  /// In ru, this message translates to:
  /// **'Группы'**
  String get notificationGroups;

  /// No description provided for @notificationChannels.
  ///
  /// In ru, this message translates to:
  /// **'Каналы'**
  String get notificationChannels;

  /// No description provided for @notificationInApp.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления в приложении'**
  String get notificationInApp;

  /// No description provided for @notificationOther.
  ///
  /// In ru, this message translates to:
  /// **'Другое'**
  String get notificationOther;

  /// No description provided for @notificationBannerHint.
  ///
  /// In ru, this message translates to:
  /// **'Открывает чат'**
  String get notificationBannerHint;

  /// No description provided for @reactionPicker.
  ///
  /// In ru, this message translates to:
  /// **'Реакции'**
  String get reactionPicker;

  /// No description provided for @reactionExpand.
  ///
  /// In ru, this message translates to:
  /// **'Больше реакций'**
  String get reactionExpand;

  /// No description provided for @reactionRecentlyUsed.
  ///
  /// In ru, this message translates to:
  /// **'Недавние'**
  String get reactionRecentlyUsed;

  /// No description provided for @reactionPopular.
  ///
  /// In ru, this message translates to:
  /// **'Популярные'**
  String get reactionPopular;

  /// No description provided for @reactionNothingFound.
  ///
  /// In ru, this message translates to:
  /// **'Реакции не найдены'**
  String get reactionNothingFound;

  /// How many reactions a message has.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} реакция} few{{count} реакции} many{{count} реакций} other{{count} реакций}}'**
  String reactionCount(int count);

  /// No description provided for @reactionEveryone.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get reactionEveryone;

  /// No description provided for @reactionBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get reactionBack;

  /// In place of the people or hashtags a message may name, while the server is slow to answer.
  ///
  /// In ru, this message translates to:
  /// **'Ищем…'**
  String get suggestionsSlow;

  /// In place of the people or hashtags a message may name, when the server did not answer.
  ///
  /// In ru, this message translates to:
  /// **'Не загрузилось. Нажмите, чтобы повторить'**
  String get suggestionsFailed;

  /// No description provided for @reactionLoadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не загрузилось. Нажмите, чтобы повторить'**
  String get reactionLoadFailed;

  /// When a member reacted.
  ///
  /// In ru, this message translates to:
  /// **'сегодня в {time}'**
  String reactionTodayAt(String time);

  /// When a member reacted.
  ///
  /// In ru, this message translates to:
  /// **'вчера в {time}'**
  String reactionYesterdayAt(String time);

  /// When a member reacted.
  ///
  /// In ru, this message translates to:
  /// **'{date} в {time}'**
  String reactionDateAt(String date, String time);

  /// The unread reactions button of a chat, as a screen reader says it.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} непрочитанная реакция} few{{count} непрочитанные реакции} many{{count} непрочитанных реакций} other{{count} непрочитанных реакций}}'**
  String reactionUnread(int count);

  /// No description provided for @reactionReadAll.
  ///
  /// In ru, this message translates to:
  /// **'Прочитать все реакции'**
  String get reactionReadAll;

  /// Who reacted, where the chat does not know the name.
  ///
  /// In ru, this message translates to:
  /// **'Участник {id}'**
  String reactorMember(int id);

  /// The notice of a member pressed in a list of who reacted.
  ///
  /// In ru, this message translates to:
  /// **'Профиль: {name}'**
  String reactorProfile(String name);

  /// No description provided for @reactorOwnName.
  ///
  /// In ru, this message translates to:
  /// **'Я'**
  String get reactorOwnName;

  /// No description provided for @reactorPeerName.
  ///
  /// In ru, this message translates to:
  /// **'Собеседник'**
  String get reactorPeerName;

  /// No description provided for @semanticsPanelOpened.
  ///
  /// In ru, this message translates to:
  /// **'Панель открыта'**
  String get semanticsPanelOpened;

  /// No description provided for @semanticsPanelClosed.
  ///
  /// In ru, this message translates to:
  /// **'Панель закрыта'**
  String get semanticsPanelClosed;

  /// No description provided for @semanticsPageSelected.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано: {label}'**
  String semanticsPageSelected(String label);

  /// No description provided for @semanticsSearchFieldLabel.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get semanticsSearchFieldLabel;

  /// No description provided for @semanticsSearchResultCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} результат} few{{count} результата} many{{count} результатов} other{{count} результатов}}'**
  String semanticsSearchResultCount(int count);

  /// No description provided for @semanticsBackspaceAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get semanticsBackspaceAction;

  /// No description provided for @semanticsVariantsAction.
  ///
  /// In ru, this message translates to:
  /// **'Показать варианты'**
  String get semanticsVariantsAction;

  /// No description provided for @semanticsCategoryStripLabel.
  ///
  /// In ru, this message translates to:
  /// **'Категории'**
  String get semanticsCategoryStripLabel;

  /// No description provided for @semanticsStickerPackStripLabel.
  ///
  /// In ru, this message translates to:
  /// **'Наборы стикеров'**
  String get semanticsStickerPackStripLabel;

  /// A reaction under a message, as a screen reader says it.
  ///
  /// In ru, this message translates to:
  /// **'{mine, select, true{реакция {reaction}, {count}, выбрана вами} other{реакция {reaction}, {count}}}'**
  String semanticsReactionChip(String reaction, int count, String mine);

  /// A custom emoji reaction under a message, as a screen reader says it.
  ///
  /// In ru, this message translates to:
  /// **'{mine, select, true{реакция своим эмодзи, {count}, выбрана вами} other{реакция своим эмодзи, {count}}}'**
  String semanticsReactionChipCustom(int count, String mine);

  /// No description provided for @bulletinFavouriteAdded.
  ///
  /// In ru, this message translates to:
  /// **'Стикер добавлен в Избранное'**
  String get bulletinFavouriteAdded;

  /// No description provided for @bulletinFavouriteRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Стикер удалён из Избранного'**
  String get bulletinFavouriteRemoved;

  /// No description provided for @bulletinRecentRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Стикер удалён из Недавних'**
  String get bulletinRecentRemoved;

  /// No description provided for @bulletinFavouritesLimit.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит в {count, plural, one{{count} стикер} few{{count} стикера} many{{count} стикеров} other{{count} стикеров}}'**
  String bulletinFavouritesLimit(int count);

  /// No description provided for @bulletinFavouriteReplaced.
  ///
  /// In ru, this message translates to:
  /// **'Более старый стикер заменён этим.'**
  String get bulletinFavouriteReplaced;

  /// No description provided for @bulletinGifsLimit.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит в {count} GIF'**
  String bulletinGifsLimit(int count);

  /// No description provided for @bulletinGifReplaced.
  ///
  /// In ru, this message translates to:
  /// **'Более старый GIF заменён этим.'**
  String get bulletinGifReplaced;

  /// No description provided for @bulletinGifSaved.
  ///
  /// In ru, this message translates to:
  /// **'GIF добавлен в сохранённые'**
  String get bulletinGifSaved;

  /// What was copied: messages, code, link or a text selection.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, messages{Сообщение скопировано в буфер обмена.} code{Код скопирован в буфер обмена} link{Ссылка скопирована в буфер обмена} other{Текст скопирован в буфер обмена}}'**
  String bulletinCopied(String kind);

  /// No description provided for @bulletinFormatOffer.
  ///
  /// In ru, this message translates to:
  /// **'Применить форматирование'**
  String get bulletinFormatOffer;

  /// Why a send was refused.
  ///
  /// In ru, this message translates to:
  /// **'{reason, select, empty{Не отправлено: нечего отправлять} captionTooLong{Не отправлено: подпись слишком длинная} timerWithSchedule{Не отправлено: медиа с таймером нельзя запланировать} scheduleNotAllowed{Не отправлено: отложенная отправка здесь недоступна} other{Не отправлено}}'**
  String bulletinNotSent(String reason);

  /// No description provided for @bulletinEditFailed.
  ///
  /// In ru, this message translates to:
  /// **'К сожалению, это сообщение нельзя изменить.'**
  String get bulletinEditFailed;

  /// A denied action as the object of the sentences below.
  ///
  /// In ru, this message translates to:
  /// **'{action, select, sendText{отправку сообщений} sendPhoto{отправку фото} sendVideo{отправку видео} sendAnimation{отправку GIF} sendFile{отправку файлов} sendAudio{отправку музыки} sendVoice{отправку голосовых сообщений} sendRoundVideo{отправку видеосообщений} sendSticker{отправку стикеров} sendLinkPreview{отправку превью ссылок} sendPoll{отправку опросов} sendInline{отправку инлайн-результатов} sendNow{отправку сейчас} copy{копирование} forward{пересылку} save{сохранение} editText{изменение сообщений} editMedia{замену медиа в сообщениях} react{реакции} other{{action}}}'**
  String denialSubject(String action);

  /// No description provided for @denialEveryone.
  ///
  /// In ru, this message translates to:
  /// **'Администраторы запретили {subject} в этом чате.'**
  String denialEveryone(String subject);

  /// No description provided for @denialRestricted.
  ///
  /// In ru, this message translates to:
  /// **'Администраторы ограничили вам {subject}.'**
  String denialRestricted(String subject);

  /// No description provided for @denialRestrictedUntil.
  ///
  /// In ru, this message translates to:
  /// **'Администраторы ограничили вам {subject} до {until}.'**
  String denialRestrictedUntil(String subject, String until);

  /// No description provided for @denialUnlockable.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, boost{Бустните чат, чтобы снять запрет на {subject}.} other{Снимите ограничение на {subject}.}}'**
  String denialUnlockable(String kind, String subject);

  /// No description provided for @denialUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'В этом чате не разрешили {subject}.'**
  String denialUnavailable(String subject);

  /// Why a reaction was refused, by the reason.
  ///
  /// In ru, this message translates to:
  /// **'{denial, select, off{Реакции в этом чате отключены.} notInChatList{В этом чате нельзя поставить эту реакцию.} customUnavailable{Реакции из наборов эмодзи вам недоступны.} distinctLimit{На сообщении уже максимум разных реакций.} other{Вы не можете ставить реакции в этом чате.}}'**
  String denialReaction(String denial);

  /// No description provided for @denialReadOnly.
  ///
  /// In ru, this message translates to:
  /// **'Писать в этом канале могут только администраторы.'**
  String get denialReadOnly;

  /// No description provided for @denialJoin.
  ///
  /// In ru, this message translates to:
  /// **'Вступите в чат, чтобы писать.'**
  String get denialJoin;

  /// No description provided for @denialRequestToJoin.
  ///
  /// In ru, this message translates to:
  /// **'Подайте заявку на вступление, чтобы писать.'**
  String get denialRequestToJoin;

  /// No description provided for @denialRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Вы больше не состоите в этом чате.'**
  String get denialRemoved;

  /// No description provided for @denialSlowModeWait.
  ///
  /// In ru, this message translates to:
  /// **'Включён медленный режим. Отправить снова можно через {countdown}.'**
  String denialSlowModeWait(String countdown);

  /// No description provided for @denialSlowModePending.
  ///
  /// In ru, this message translates to:
  /// **'Медленный режим: дождитесь отправки предыдущего сообщения.'**
  String get denialSlowModePending;

  /// No description provided for @denialUnlockAction.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, boost{Бустнуть, чтобы снять} other{Снять ограничение}}'**
  String denialUnlockAction(String kind);

  /// A save's row in a menu, as each platform names its own.
  ///
  /// In ru, this message translates to:
  /// **'{label, select, saveToGallery{Сохранить в галерею} saveToDownloads{Сохранить в загрузки} saveImage{Сохранить изображение} saveVideo{Сохранить видео} saveGif{Сохранить GIF} saveToFiles{Сохранить в Файлы} saveImageAs{Сохранить изображение как…} saveAs{Сохранить как…} other{Сохранить}}'**
  String saveLabel(String label);

  /// No description provided for @saveProgress.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка…'**
  String get saveProgress;

  /// No description provided for @saveCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get saveCancel;

  /// The word inside the "saved to Downloads" texts that opens them: spelled the same there.
  ///
  /// In ru, this message translates to:
  /// **'Загрузки'**
  String get saveDownloadsLink;

  /// No description provided for @saveOneToGallery.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, photo{Фото сохранено в галерею} video{Видео сохранено в галерею} animation{GIF сохранён в галерею} other{Сохранено в галерею: 1 объект}}'**
  String saveOneToGallery(String kind);

  /// No description provided for @saveManyToGallery.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, photo{Сохранено в галерею: {count} фото} video{Сохранено в галерею: {count} видео} animation{Сохранено в галерею: {count} GIF} other{Сохранено в галерею: {count, plural, one{{count} объект} few{{count} объекта} many{{count} объектов} other{{count} объектов}}}}'**
  String saveManyToGallery(String kind, int count);

  /// No description provided for @saveOneToDownloads.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, photo{Фото сохранено в Загрузки.} video{Видео сохранено в Загрузки.} animation{GIF сохранён в Загрузки.} other{Файл сохранён в Загрузки.}}'**
  String saveOneToDownloads(String kind);

  /// No description provided for @saveManyToDownloads.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено в Загрузки: {count, plural, one{{count} файл} few{{count} файла} many{{count} файлов} other{{count} файлов}}.'**
  String saveManyToDownloads(int count);

  /// No description provided for @saveFailed.
  ///
  /// In ru, this message translates to:
  /// **'{failure, select, accessDenied{Приложению нужен доступ к хранилищу, чтобы сохранять фото, видео и файлы. Разрешите его в настройках.} noSpace{Недостаточно места для сохранения.} unsupportedFormat{Этот файл нельзя сохранить сюда.} notDownloaded{Не удалось загрузить файл. Проверьте подключение и попробуйте снова.} notFound{Файла больше нет на этом устройстве.} other{Не удалось сохранить. Попробуйте позже.}}'**
  String saveFailed(String failure);

  /// No description provided for @fileNoHandler.
  ///
  /// In ru, this message translates to:
  /// **'На устройстве нет приложения для файлов типа «{mimeType}». Установите его, чтобы открыть файл.'**
  String fileNoHandler(String mimeType);

  /// No description provided for @fileMissing.
  ///
  /// In ru, this message translates to:
  /// **'Файла больше нет на этом устройстве.'**
  String get fileMissing;

  /// No description provided for @fileOpenFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть файл.'**
  String get fileOpenFailed;

  /// No description provided for @fileShareFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось поделиться файлом.'**
  String get fileShareFailed;

  /// No description provided for @packRemoveQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Удалить «{title}»?'**
  String packRemoveQuestion(String title);

  /// No description provided for @packRemoveAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get packRemoveAction;

  /// No description provided for @packRemoveCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get packRemoveCancel;

  /// The title of the system notification that keeps uploads running; it also names its channel.
  ///
  /// In ru, this message translates to:
  /// **'Отправка медиа'**
  String get transferTitle;

  /// No description provided for @transferText.
  ///
  /// In ru, this message translates to:
  /// **'Отправка продолжится в фоне.'**
  String get transferText;

  /// No description provided for @transferCancelAll.
  ///
  /// In ru, this message translates to:
  /// **'Отменить все'**
  String get transferCancelAll;

  /// No description provided for @transferUploadsLeft.
  ///
  /// In ru, this message translates to:
  /// **'Осталось {count, plural, one{{count} отправка} few{{count} отправки} many{{count} отправок} other{{count} отправок}}'**
  String transferUploadsLeft(int count);

  /// No description provided for @sourceLostTitle.
  ///
  /// In ru, this message translates to:
  /// **'Файл недоступен'**
  String get sourceLostTitle;

  /// No description provided for @sourceLostMessage.
  ///
  /// In ru, this message translates to:
  /// **'Страница перезагрузилась, и файл больше недоступен. Выберите его снова, чтобы отправить сообщение.'**
  String get sourceLostMessage;

  /// No description provided for @sourceLostPickFile.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать файл'**
  String get sourceLostPickFile;

  /// No description provided for @sourceLostCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get sourceLostCancel;

  /// No description provided for @notificationPromptTitle.
  ///
  /// In ru, this message translates to:
  /// **'Включите уведомления'**
  String get notificationPromptTitle;

  /// No description provided for @notificationPromptMessage.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите уведомления, чтобы видеть, как идёт отправка фото и видео, когда приложение свёрнуто.'**
  String get notificationPromptMessage;

  /// No description provided for @notificationPromptProceed.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get notificationPromptProceed;

  /// No description provided for @notificationPromptSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get notificationPromptSettings;

  /// No description provided for @notificationPromptLater.
  ///
  /// In ru, this message translates to:
  /// **'Позже'**
  String get notificationPromptLater;

  /// The spoken status of an outgoing message, by its delivery glyph; read is still sent.
  ///
  /// In ru, this message translates to:
  /// **'{glyph, select, sending{Отправляется} notSent{Не отправлено} other{Отправлено}}'**
  String deliveryStatus(String glyph);

  /// No description provided for @deliveryRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get deliveryRetry;

  /// No description provided for @deliveryRetryHint.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение не отправлено. Повторите отправку или удалите его.'**
  String get deliveryRetryHint;

  /// No description provided for @attachCaptionOver.
  ///
  /// In ru, this message translates to:
  /// **'Подпись длиннее на {count}'**
  String attachCaptionOver(int count);

  /// No description provided for @attachTooMany.
  ///
  /// In ru, this message translates to:
  /// **'Можно выбрать не больше {limit}'**
  String attachTooMany(int limit);

  /// No description provided for @attachKindNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Такие файлы здесь отправлять нельзя'**
  String get attachKindNotAllowed;

  /// No description provided for @attachFileOverLimit.
  ///
  /// In ru, this message translates to:
  /// **'Файл больше {megabytes} МБ'**
  String attachFileOverLimit(int megabytes);

  /// No description provided for @attachFileTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Файл слишком большой'**
  String get attachFileTooLarge;

  /// No description provided for @attachEmptyFile.
  ///
  /// In ru, this message translates to:
  /// **'Пустой файл'**
  String get attachEmptyFile;

  /// No description provided for @attachSlowModeAlbum.
  ///
  /// In ru, this message translates to:
  /// **'В медленном режиме можно отправить один альбом'**
  String get attachSlowModeAlbum;

  /// No description provided for @dayToday.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In ru, this message translates to:
  /// **'Вчера'**
  String get dayYesterday;

  /// A month beside its day.
  ///
  /// In ru, this message translates to:
  /// **'{month, select, january{января} february{февраля} march{марта} april{апреля} may{мая} june{июня} july{июля} august{августа} september{сентября} october{октября} november{ноября} december{декабря} other{{month}}}'**
  String monthOfDay(String month);

  /// The heading of a day of this year; month is a monthOfDay.
  ///
  /// In ru, this message translates to:
  /// **'{day} {month}'**
  String dayOfYear(int day, String month);

  /// No description provided for @dayOfOtherYear.
  ///
  /// In ru, this message translates to:
  /// **'{day} {month} {year}'**
  String dayOfOtherYear(int day, String month, String year);

  /// No description provided for @unreadMessages.
  ///
  /// In ru, this message translates to:
  /// **'Непрочитанные сообщения'**
  String get unreadMessages;

  /// A row of the message menu; `label` is a MessageMenuLabel name. The platforms word some rows their own way.
  ///
  /// In ru, this message translates to:
  /// **'{label, select, retry{Повторить} reply{Ответить} copy{Копировать} copySelectedMessages{Копировать выбранное как текст} copySelectedText{Копировать выделенный текст} copyLink{Копировать ссылку} copyCode{Копировать код} addFavourite{Добавить в Избранное} deleteFavourite{Удалить из Избранного} removeFavourite{Убрать из Избранного} addToStickers{Добавить в стикеры} addStickers{Добавить стикеры} viewStickerSet{Посмотреть набор стикеров} viewPack{Посмотреть набор} saveToGifs{Сохранить в GIF} saveGif{Сохранить GIF} saveTone{Сохранить для уведомлений} edit{Изменить} pin{Закрепить} forward{Переслать} forwardSelected{Переслать выбранные} cancelSending{Отменить отправку} cancelSendingTitled{Отменить отправку} cancelUpload{Отменить загрузку} cancelEditing{Отменить изменение} cancelEditingTitled{Отменить изменение} delete{Удалить} deleteSelected{Удалить выбранные} selectMessage{Выбрать} selectUpTo{Выбрать до этого сообщения} clearSelection{Снять выделение} messageLogs{Журнал этого сообщения} other{}}'**
  String messageMenuLabel(String label);

  /// A row of the message menu that acts on one media item; `action` is a MediaItemAction name.
  ///
  /// In ru, this message translates to:
  /// **'{action, select, saveToGallery{Сохранить в галерею} saveToDownloads{Сохранить в загрузки} saveAs{Сохранить как…} showInFolder{Показать в папке} copyImage{Копировать изображение} copyFileName{Копировать имя файла} share{Поделиться} cancelDownload{Отменить загрузку} other{}}'**
  String mediaActionLabel(String action);

  /// The entry under the message menu; `pack` is the title, drawn bold.
  ///
  /// In ru, this message translates to:
  /// **'В сообщении эмодзи из набора {pack}.'**
  String emojiFromPack(String pack);

  /// The entry under the message menu; `packs` is emojiPacksCount, drawn bold.
  ///
  /// In ru, this message translates to:
  /// **'В сообщении эмодзи из {packs}.'**
  String emojiFromPacks(String packs);

  /// Inside emojiFromPacks: "from 3 Packs".
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} набора} few{{count} наборов} many{{count} наборов} other{{count} набора}}'**
  String emojiPacksCount(int count);

  /// Tapping something the app has a place for but no implementation of; `feature` is a NotBuilt name.
  ///
  /// In ru, this message translates to:
  /// **'Пока не сделано: {feature, select, forward{пересылка} reply{ответ} pin{закрепление} delete{удаление отсюда} share{отправка в другое приложение} copyImage{копирование изображения} voice{голосовые сообщения} downloads{открытие Загрузок} pageInPlace{открытие страницы на месте} pastedMedia{отправка вставленных медиа} emojiEffect{отправка эффекта эмодзи собеседнику} other{это}}'**
  String notBuilt(String feature);

  /// No description provided for @actionBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get actionBack;

  /// No description provided for @actionSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get actionSearch;

  /// No description provided for @actionClear.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get actionClear;

  /// No description provided for @actionCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get actionCancel;

  /// No description provided for @actionSend.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get actionSend;

  /// No description provided for @actionRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get actionRetry;

  /// No description provided for @actionCopy.
  ///
  /// In ru, this message translates to:
  /// **'Копировать'**
  String get actionCopy;

  /// No description provided for @actionDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get actionDelete;

  /// No description provided for @actionEdit.
  ///
  /// In ru, this message translates to:
  /// **'Изменить'**
  String get actionEdit;

  /// No description provided for @actionSelectText.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать текст'**
  String get actionSelectText;

  /// No description provided for @actionPaste.
  ///
  /// In ru, this message translates to:
  /// **'Вставить'**
  String get actionPaste;

  /// No description provided for @actionMoreOptions.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get actionMoreOptions;

  /// No description provided for @actionCloseMenu.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть меню'**
  String get actionCloseMenu;

  /// No description provided for @actionClearSelection.
  ///
  /// In ru, this message translates to:
  /// **'Снять выделение'**
  String get actionClearSelection;

  /// No description provided for @actionCloseSearch.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть поиск'**
  String get actionCloseSearch;

  /// No description provided for @actionSearchDown.
  ///
  /// In ru, this message translates to:
  /// **'Следующий результат'**
  String get actionSearchDown;

  /// No description provided for @actionSearchUp.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущий результат'**
  String get actionSearchUp;

  /// No description provided for @pageSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get pageSettings;

  /// No description provided for @pageDebugTools.
  ///
  /// In ru, this message translates to:
  /// **'Инструменты отладки'**
  String get pageDebugTools;

  /// The row that opens a link held down.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, mention{Открыть профиль} username{Открыть профиль} hashtag{Искать хештег} web{Открыть ссылку} other{Открыть}}'**
  String linkOpen(String kind);

  /// No description provided for @linkCopy.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, mention{Копировать упоминание} username{Копировать упоминание} hashtag{Копировать хештег} other{Копировать ссылку}}'**
  String linkCopy(String kind);

  /// No description provided for @linkNotice.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, web{Открываем: {target}} mention{Упоминание: {target}} username{Имя пользователя: {target}} hashtag{Хештег: {target}} other{Ссылка: {target}}}'**
  String linkNotice(String kind, String target);

  /// No description provided for @noticeUserProfile.
  ///
  /// In ru, this message translates to:
  /// **'Профиль: {name}'**
  String noticeUserProfile(String name);

  /// No description provided for @noticeUserProfileOf.
  ///
  /// In ru, this message translates to:
  /// **'Профиль: {name} (id {id})'**
  String noticeUserProfileOf(String name, String id);

  /// No description provided for @noticeResolvingUsername.
  ///
  /// In ru, this message translates to:
  /// **'Ищем пользователя: {name}'**
  String noticeResolvingUsername(String name);

  /// No description provided for @noticeSearchHashtag.
  ///
  /// In ru, this message translates to:
  /// **'Поиск: #{tag}'**
  String noticeSearchHashtag(String tag);

  /// No description provided for @noticeFileNameCopied.
  ///
  /// In ru, this message translates to:
  /// **'Имя файла скопировано'**
  String get noticeFileNameCopied;

  /// No description provided for @pastedMediaTitle.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Отправить {count} объект} few{Отправить {count} объекта} other{Отправить {count} объектов}}'**
  String pastedMediaTitle(int count);

  /// No description provided for @pastedMediaImage.
  ///
  /// In ru, this message translates to:
  /// **'изображение'**
  String get pastedMediaImage;

  /// The name of a chat opened without one.
  ///
  /// In ru, this message translates to:
  /// **'Чат'**
  String get chatFallbackTitle;

  /// The selection's count in the header.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} сообщение} few{{count} сообщения} other{{count} сообщений}}'**
  String chatMessagesSelected(int count);

  /// No description provided for @chatSubscribers.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} подписчик} few{{count} подписчика} other{{count} подписчиков}}'**
  String chatSubscribers(int count);

  /// No description provided for @chatSearchPlace.
  ///
  /// In ru, this message translates to:
  /// **'{place} из {count}'**
  String chatSearchPlace(int place, int count);

  /// No description provided for @chatSearchEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get chatSearchEmpty;

  /// No description provided for @messageEdited.
  ///
  /// In ru, this message translates to:
  /// **'изменено'**
  String get messageEdited;

  /// No description provided for @messageEditedAt.
  ///
  /// In ru, this message translates to:
  /// **'изменено {time}'**
  String messageEditedAt(String time);

  /// No description provided for @messageForwardedFrom.
  ///
  /// In ru, this message translates to:
  /// **'Переслано от'**
  String get messageForwardedFrom;

  /// No description provided for @messageNumber.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение №{id}'**
  String messageNumber(int id);

  /// No description provided for @messagesEmptyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сообщений пока нет'**
  String get messagesEmptyTitle;

  /// No description provided for @messagesEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'Начните разговор ниже.'**
  String get messagesEmptyHint;

  /// No description provided for @messagesFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить сообщения {first}–{last}'**
  String messagesFailed(int first, int last);

  /// No description provided for @messagesFailedAgain.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить сообщения {first}–{last} (попытка {attempt})'**
  String messagesFailedAgain(int first, int last, int attempt);

  /// No description provided for @backendUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Сервер недоступен'**
  String get backendUnavailable;

  /// No description provided for @chatOpening.
  ///
  /// In ru, this message translates to:
  /// **'Сообщения загружаются'**
  String get chatOpening;

  /// No description provided for @chatOpenFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть чат'**
  String get chatOpenFailed;

  /// No description provided for @chatOpenFailedHint.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте подключение и попробуйте ещё раз.'**
  String get chatOpenFailedHint;

  /// No description provided for @appStartFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось запустить приложение'**
  String get appStartFailed;

  /// No description provided for @actionSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get actionSave;

  /// No description provided for @actionClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get actionClose;

  /// No description provided for @actionRename.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать'**
  String get actionRename;

  /// No description provided for @actionRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get actionRemove;

  /// No description provided for @actionReset.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить'**
  String get actionReset;

  /// No description provided for @pageFolders.
  ///
  /// In ru, this message translates to:
  /// **'Папки'**
  String get pageFolders;

  /// No description provided for @pageFolderName.
  ///
  /// In ru, this message translates to:
  /// **'Название папки'**
  String get pageFolderName;

  /// No description provided for @pageContacts.
  ///
  /// In ru, this message translates to:
  /// **'Контакты'**
  String get pageContacts;

  /// No description provided for @pageLogs.
  ///
  /// In ru, this message translates to:
  /// **'Журнал'**
  String get pageLogs;

  /// No description provided for @pageNotes.
  ///
  /// In ru, this message translates to:
  /// **'Заметки'**
  String get pageNotes;

  /// The title of a folder made from a preset.
  ///
  /// In ru, this message translates to:
  /// **'{preset, select, personal{Личные} groups{Группы} channels{Каналы} unread{Непрочитанные} other{{preset}}}'**
  String folderPreset(String preset);

  /// A kind of chat a folder shows, in a list of them; the first word of the line is capitalized in code.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, contacts{контакты} nonContacts{не контакты} groups{группы} channels{каналы} bots{боты} other{{kind}}}'**
  String folderKind(String kind);

  /// No description provided for @folderAllChats.
  ///
  /// In ru, this message translates to:
  /// **'Все чаты'**
  String get folderAllChats;

  /// No description provided for @folderUnreadOnly.
  ///
  /// In ru, this message translates to:
  /// **'только непрочитанные'**
  String get folderUnreadOnly;

  /// No description provided for @folderChatsAdded.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, other{добавлено: {count}}}'**
  String folderChatsAdded(int count);

  /// No description provided for @foldersSection.
  ///
  /// In ru, this message translates to:
  /// **'Мои папки'**
  String get foldersSection;

  /// No description provided for @foldersHint.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы переместить папку, удерживайте её за ручку. В том же порядке идут вкладки над списком чатов.'**
  String get foldersHint;

  /// No description provided for @foldersNotChanged.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить папки. Попробуйте ещё раз.'**
  String get foldersNotChanged;

  /// No description provided for @folderCreate.
  ///
  /// In ru, this message translates to:
  /// **'Создать папку'**
  String get folderCreate;

  /// No description provided for @folderFromPreset.
  ///
  /// In ru, this message translates to:
  /// **'Из шаблона'**
  String get folderFromPreset;

  /// No description provided for @foldersPeopleSection.
  ///
  /// In ru, this message translates to:
  /// **'Люди'**
  String get foldersPeopleSection;

  /// No description provided for @foldersPeopleHint.
  ///
  /// In ru, this message translates to:
  /// **'От того, кто в контактах, зависит, какие личные чаты показывают папки контактов и не контактов.'**
  String get foldersPeopleHint;

  /// No description provided for @folderNameSection.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get folderNameSection;

  /// No description provided for @folderNameLimit.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{До {count} символа.} other{До {count} символов.}}'**
  String folderNameLimit(int count);

  /// No description provided for @contactsUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось связаться с сервером. Попробуйте ещё раз.'**
  String get contactsUnreachable;

  /// No description provided for @contactsAdded.
  ///
  /// In ru, this message translates to:
  /// **'{name}: добавлено в контакты'**
  String contactsAdded(String name);

  /// No description provided for @contactsRemoved.
  ///
  /// In ru, this message translates to:
  /// **'{name}: удалено из контактов'**
  String contactsRemoved(String name);

  /// No description provided for @contactsRemoveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить контакт'**
  String get contactsRemoveTitle;

  /// No description provided for @contactsRemoveQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Удалить {name} из контактов?'**
  String contactsRemoveQuestion(String name);

  /// No description provided for @contactsRemoveLabel.
  ///
  /// In ru, this message translates to:
  /// **'Удалить: {name}'**
  String contactsRemoveLabel(String name);

  /// No description provided for @contactsSection.
  ///
  /// In ru, this message translates to:
  /// **'Мои контакты'**
  String get contactsSection;

  /// No description provided for @contactsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Контактов пока нет: добавьте собеседника из личного чата.'**
  String get contactsEmpty;

  /// No description provided for @contactsBot.
  ///
  /// In ru, this message translates to:
  /// **'бот'**
  String get contactsBot;

  /// No description provided for @contactsAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить контакт'**
  String get contactsAdd;

  /// No description provided for @contactsAllAdded.
  ///
  /// In ru, this message translates to:
  /// **'Все ваши собеседники уже в контактах'**
  String get contactsAllAdded;

  /// No description provided for @logsResume.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get logsResume;

  /// No description provided for @logsPause.
  ///
  /// In ru, this message translates to:
  /// **'Пауза'**
  String get logsPause;

  /// No description provided for @logsExport.
  ///
  /// In ru, this message translates to:
  /// **'Экспорт'**
  String get logsExport;

  /// No description provided for @logsShowing.
  ///
  /// In ru, this message translates to:
  /// **'Показано {visible} из {total}'**
  String logsShowing(int visible, int total);

  /// No description provided for @logsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Событий пока нет. Здесь появится то, о чём сообщает чат.'**
  String get logsEmpty;

  /// No description provided for @logsNoMatches.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено. Включите больше уровней или категорий либо очистите id.'**
  String get logsNoMatches;

  /// No description provided for @logsFilterHint.
  ///
  /// In ru, this message translates to:
  /// **'Фильтр по id'**
  String get logsFilterHint;

  /// No description provided for @logsNew.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} новое} other{{count} новых}}'**
  String logsNew(int count);

  /// The heading of a part of a journal record.
  ///
  /// In ru, this message translates to:
  /// **'{field, select, level{Уровень} moment{Время} source{Источник} ids{Идентификаторы} fields{Поля} error{Ошибка} stackTrace{Стек вызовов} other{{field}}}'**
  String logField(String field);

  /// No description provided for @logCopied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано'**
  String get logCopied;

  /// No description provided for @notifyKind.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, direct{Личные чаты} group{Группы} channel{Каналы} other{{kind}}}'**
  String notifyKind(String kind);

  /// No description provided for @notifyResetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить уведомления'**
  String get notifyResetTitle;

  /// No description provided for @notifyResetQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Все настройки уведомлений вернутся к исходным: на этом устройстве и для вашего аккаунта.'**
  String get notifyResetQuestion;

  /// No description provided for @notifyChatsSection.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления из чатов'**
  String get notifyChatsSection;

  /// No description provided for @notifyChatsHint.
  ///
  /// In ru, this message translates to:
  /// **'Хранятся в вашем аккаунте: их соблюдает каждое устройство, на котором вы вошли.'**
  String get notifyChatsHint;

  /// No description provided for @notifyAllow.
  ///
  /// In ru, this message translates to:
  /// **'Разрешить уведомления'**
  String get notifyAllow;

  /// No description provided for @notifyNotAllowedYet.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления ещё не разрешены'**
  String get notifyNotAllowedYet;

  /// No description provided for @notifyTurnedOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключены в настройках системы'**
  String get notifyTurnedOff;

  /// No description provided for @notifyInAppSection.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления в приложении'**
  String get notifyInAppSection;

  /// No description provided for @notifyInAppSounds.
  ///
  /// In ru, this message translates to:
  /// **'Звуки в приложении'**
  String get notifyInAppSounds;

  /// No description provided for @notifyInAppVibrate.
  ///
  /// In ru, this message translates to:
  /// **'Вибрация в приложении'**
  String get notifyInAppVibrate;

  /// No description provided for @notifyInAppPreview.
  ///
  /// In ru, this message translates to:
  /// **'Текст в приложении'**
  String get notifyInAppPreview;

  /// No description provided for @notifyInChatSounds.
  ///
  /// In ru, this message translates to:
  /// **'Звуки в чате'**
  String get notifyInChatSounds;

  /// No description provided for @notifyInChatSoundsDetail.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение в чате, который вы читаете'**
  String get notifyInChatSoundsDetail;

  /// No description provided for @notifyBadgeSection.
  ///
  /// In ru, this message translates to:
  /// **'Счётчик на значке'**
  String get notifyBadgeSection;

  /// No description provided for @notifyBadgeMuted.
  ///
  /// In ru, this message translates to:
  /// **'Учитывать чаты без звука'**
  String get notifyBadgeMuted;

  /// No description provided for @notifyBadgeMessages.
  ///
  /// In ru, this message translates to:
  /// **'Считать непрочитанные сообщения'**
  String get notifyBadgeMessages;

  /// No description provided for @notifyBadgeMessagesDetail.
  ///
  /// In ru, this message translates to:
  /// **'Если выключено, считаются чаты с непрочитанными'**
  String get notifyBadgeMessagesDetail;

  /// No description provided for @notifyOtherSection.
  ///
  /// In ru, this message translates to:
  /// **'Другое'**
  String get notifyOtherSection;

  /// No description provided for @cuesSection.
  ///
  /// In ru, this message translates to:
  /// **'Звуки и вибрация'**
  String get cuesSection;

  /// No description provided for @cuesSounds.
  ///
  /// In ru, this message translates to:
  /// **'Короткие звуки'**
  String get cuesSounds;

  /// No description provided for @cuesSoundsDetail.
  ///
  /// In ru, this message translates to:
  /// **'Отправка и приём сообщений, уведомления в приложении'**
  String get cuesSoundsDetail;

  /// No description provided for @cuesHaptics.
  ///
  /// In ru, this message translates to:
  /// **'Виброотклик'**
  String get cuesHaptics;

  /// No description provided for @viewOnceSection.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовые сообщения'**
  String get viewOnceSection;

  /// No description provided for @viewOnceOwnCounts.
  ///
  /// In ru, this message translates to:
  /// **'Учитывать мой просмотр'**
  String get viewOnceOwnCounts;

  /// No description provided for @viewOnceOwnCountsDetail.
  ///
  /// In ru, this message translates to:
  /// **'Для проверки: моё одноразовое сообщение исчезает и после моего просмотра'**
  String get viewOnceOwnCountsDetail;

  /// No description provided for @cuesHapticsDetail.
  ///
  /// In ru, this message translates to:
  /// **'Долгие нажатия, свайпы, запись'**
  String get cuesHapticsDetail;

  /// No description provided for @raiseToListen.
  ///
  /// In ru, this message translates to:
  /// **'Слушать у уха'**
  String get raiseToListen;

  /// No description provided for @raiseToListenDetail.
  ///
  /// In ru, this message translates to:
  /// **'Поднесите телефон к уху, и голосовое сообщение зазвучит в разговорном динамике'**
  String get raiseToListenDetail;

  /// No description provided for @raiseToListenBothDetail.
  ///
  /// In ru, this message translates to:
  /// **'У уха голосовые сообщения звучат в разговорном динамике, а если слушать нечего, начинается запись'**
  String get raiseToListenBothDetail;

  /// No description provided for @raiseToSpeak.
  ///
  /// In ru, this message translates to:
  /// **'Говорить у уха'**
  String get raiseToSpeak;

  /// No description provided for @raiseToSpeakDetail.
  ///
  /// In ru, this message translates to:
  /// **'В чате телефон у уха включает первое непрослушанное голосовое сообщение или начинает запись'**
  String get raiseToSpeakDetail;

  /// No description provided for @cuesNoticeVibration.
  ///
  /// In ru, this message translates to:
  /// **'Вибрация уведомлений в приложении'**
  String get cuesNoticeVibration;

  /// No description provided for @cuesNoticeVibrationOf.
  ///
  /// In ru, this message translates to:
  /// **'{choice, select, standard{По умолчанию} short{Короткая} long{Длинная} whenRingerSilent{Только без звука} other{}}'**
  String cuesNoticeVibrationOf(String choice);

  /// No description provided for @notifySystemSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки системы'**
  String get notifySystemSettings;

  /// No description provided for @notifySystemSettingsDetail.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления приложения в системе'**
  String get notifySystemSettingsDetail;

  /// No description provided for @notifyResetAll.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить все уведомления'**
  String get notifyResetAll;

  /// No description provided for @notifyState.
  ///
  /// In ru, this message translates to:
  /// **'{state, select, off{Выключены} withPreview{Включены, с текстом} other{Включены, без текста}}'**
  String notifyState(String state);

  /// No description provided for @notifyShow.
  ///
  /// In ru, this message translates to:
  /// **'Показывать уведомления'**
  String get notifyShow;

  /// No description provided for @notifyPreview.
  ///
  /// In ru, this message translates to:
  /// **'Текст сообщения'**
  String get notifyPreview;

  /// No description provided for @notifyPreviewDetail.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение в уведомлении'**
  String get notifyPreviewDetail;

  /// No description provided for @notifySuggestionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Включите уведомления'**
  String get notifySuggestionTitle;

  /// No description provided for @notifySuggestionDetail.
  ///
  /// In ru, this message translates to:
  /// **'Узнавайте о новых сообщениях, пока эта вкладка в фоне'**
  String get notifySuggestionDetail;

  /// No description provided for @notesHint.
  ///
  /// In ru, this message translates to:
  /// **'Списки включены: начните строку с «- » или «1. ».'**
  String get notesHint;

  /// No description provided for @settingsMessagesSection.
  ///
  /// In ru, this message translates to:
  /// **'Сообщения'**
  String get settingsMessagesSection;

  /// No description provided for @settingsMessagesHint.
  ///
  /// In ru, this message translates to:
  /// **'Когда крупные эмодзи включены, сообщение из одних эмодзи показывается крупно и без пузыря.'**
  String get settingsMessagesHint;

  /// No description provided for @settingsCorners.
  ///
  /// In ru, this message translates to:
  /// **'Углы сообщений'**
  String get settingsCorners;

  /// No description provided for @settingsCornersQuestion.
  ///
  /// In ru, this message translates to:
  /// **'Насколько скруглить пузыри?'**
  String get settingsCornersQuestion;

  /// No description provided for @settingsCornersAnswer.
  ///
  /// In ru, this message translates to:
  /// **'Подвигайте ползунок и посмотрите.'**
  String get settingsCornersAnswer;

  /// No description provided for @settingsLargeEmoji.
  ///
  /// In ru, this message translates to:
  /// **'Крупные эмодзи'**
  String get settingsLargeEmoji;

  /// No description provided for @settingsEnlargeUpTo.
  ///
  /// In ru, this message translates to:
  /// **'Увеличивать до'**
  String get settingsEnlargeUpTo;

  /// No description provided for @settingsEnlargeUpToDetail.
  ///
  /// In ru, this message translates to:
  /// **'Сколько обычных эмодзи в сообщении ещё показываются крупно'**
  String get settingsEnlargeUpToDetail;

  /// No description provided for @settingsDoublePressSection.
  ///
  /// In ru, this message translates to:
  /// **'Двойное нажатие на сообщение'**
  String get settingsDoublePressSection;

  /// No description provided for @settingsDoublePressHint.
  ///
  /// In ru, this message translates to:
  /// **'Одиночное нажатие ждёт мгновение, не будет ли второго, и только потом открывает меню.'**
  String get settingsDoublePressHint;

  /// What a double press on a message does.
  ///
  /// In ru, this message translates to:
  /// **'{action, select, react{Реакция} reply{Ответ} nothing{Ничего} other{{action}}}'**
  String settingsDoublePress(String action);

  /// No description provided for @settingsQuickReaction.
  ///
  /// In ru, this message translates to:
  /// **'Быстрая реакция'**
  String get settingsQuickReaction;

  /// No description provided for @settingsReactionButton.
  ///
  /// In ru, this message translates to:
  /// **'Кнопка реакции на сообщениях'**
  String get settingsReactionButton;

  /// No description provided for @settingsChatListSection.
  ///
  /// In ru, this message translates to:
  /// **'Список чатов'**
  String get settingsChatListSection;

  /// No description provided for @settingsQuickActionHint.
  ///
  /// In ru, this message translates to:
  /// **'Смахните чат в сторону пальцем или двумя пальцами на трекпаде, чтобы выполнить быстрое действие.'**
  String get settingsQuickActionHint;

  /// No description provided for @settingsQuickAction.
  ///
  /// In ru, this message translates to:
  /// **'Быстрое действие'**
  String get settingsQuickAction;

  /// No description provided for @settingsQuickActionOnSwipe.
  ///
  /// In ru, this message translates to:
  /// **'Быстрое действие при смахивании'**
  String get settingsQuickActionOnSwipe;

  /// No description provided for @settingsSwipeLeft.
  ///
  /// In ru, this message translates to:
  /// **'Смахивание влево в списке чатов'**
  String get settingsSwipeLeft;

  /// No description provided for @settingsSwipeChangeFolder.
  ///
  /// In ru, this message translates to:
  /// **'Сменить папку'**
  String get settingsSwipeChangeFolder;

  /// No description provided for @settingsSwipeOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключено'**
  String get settingsSwipeOff;

  /// No description provided for @settingsFoldersHint.
  ///
  /// In ru, this message translates to:
  /// **'Папки показываются вкладками над списком чатов. От того, кто в контактах, зависит, какие личные чаты показывает папка контактов.'**
  String get settingsFoldersHint;

  /// No description provided for @settingsChatFolders.
  ///
  /// In ru, this message translates to:
  /// **'Папки с чатами'**
  String get settingsChatFolders;

  /// No description provided for @settingsPrivacySection.
  ///
  /// In ru, this message translates to:
  /// **'Конфиденциальность'**
  String get settingsPrivacySection;

  /// No description provided for @settingsPrivacyHint.
  ///
  /// In ru, this message translates to:
  /// **'Если скрыть, другие увидят примерное время (недавно, на этой неделе, в этом месяце) вместо точного и статуса «в сети».'**
  String get settingsPrivacyHint;

  /// No description provided for @settingsLastSeenDetail.
  ///
  /// In ru, this message translates to:
  /// **'Кто видит, когда вы были в сети'**
  String get settingsLastSeenDetail;

  /// No description provided for @settingsDemosSection.
  ///
  /// In ru, this message translates to:
  /// **'Примеры'**
  String get settingsDemosSection;

  /// No description provided for @settingsNotesDetail.
  ///
  /// In ru, this message translates to:
  /// **'Поле с маркированными и нумерованными списками'**
  String get settingsNotesDetail;

  /// No description provided for @settingsDataSection.
  ///
  /// In ru, this message translates to:
  /// **'Данные и диагностика'**
  String get settingsDataSection;

  /// No description provided for @settingsLogsDetail.
  ///
  /// In ru, this message translates to:
  /// **'Журнал диагностики приложения'**
  String get settingsLogsDetail;

  /// No description provided for @settingsClearCache.
  ///
  /// In ru, this message translates to:
  /// **'Очистить кэш сообщений'**
  String get settingsClearCache;

  /// No description provided for @settingsCacheState.
  ///
  /// In ru, this message translates to:
  /// **'{state, select, clearing{Очищаем…} cleared{Очищено} failed{Не удалось очистить. Попробуйте ещё раз.} other{Все чаты снова прочитаются с сервера}}'**
  String settingsCacheState(String state);

  /// No description provided for @editorDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get editorDone;

  /// No description provided for @editorCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get editorCancel;

  /// No description provided for @editorReset.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить'**
  String get editorReset;

  /// No description provided for @editorAuto.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get editorAuto;

  /// No description provided for @editorUndo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get editorUndo;

  /// No description provided for @editorRedo.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get editorRedo;

  /// No description provided for @editorDiscardTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отменить изменения'**
  String get editorDiscardTitle;

  /// No description provided for @editorDiscardText.
  ///
  /// In ru, this message translates to:
  /// **'Вы точно хотите отменить все изменения?'**
  String get editorDiscardText;

  /// No description provided for @editorDiscard.
  ///
  /// In ru, this message translates to:
  /// **'Не сохранять'**
  String get editorDiscard;

  /// No description provided for @editorNotOpened.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть'**
  String get editorNotOpened;

  /// No description provided for @editorNotEncodable.
  ///
  /// In ru, this message translates to:
  /// **'На этом устройстве это видео нельзя изменить'**
  String get editorNotEncodable;

  /// No description provided for @editorNotRestored.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть прошлые изменения'**
  String get editorNotRestored;

  /// No description provided for @editorNotFinished.
  ///
  /// In ru, this message translates to:
  /// **'Изменения не сохранены'**
  String get editorNotFinished;

  /// No description provided for @editorVideoTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Видео слишком большое для отправки'**
  String get editorVideoTooLarge;

  /// No description provided for @editorPaintFull.
  ///
  /// In ru, this message translates to:
  /// **'Больше рисовать нельзя: нет места'**
  String get editorPaintFull;

  /// No description provided for @editorPhotoQuality.
  ///
  /// In ru, this message translates to:
  /// **'Высокое качество'**
  String get editorPhotoQuality;

  /// No description provided for @editorPhotoHd.
  ///
  /// In ru, this message translates to:
  /// **'HD'**
  String get editorPhotoHd;

  /// No description provided for @editorPhotoSd.
  ///
  /// In ru, this message translates to:
  /// **'SD'**
  String get editorPhotoSd;

  /// No description provided for @editorFrame.
  ///
  /// In ru, this message translates to:
  /// **'Обрезка'**
  String get editorFrame;

  /// No description provided for @editorWheel.
  ///
  /// In ru, this message translates to:
  /// **'Выравнивание'**
  String get editorWheel;

  /// No description provided for @editorTurn.
  ///
  /// In ru, this message translates to:
  /// **'Повернуть'**
  String get editorTurn;

  /// No description provided for @editorMirror.
  ///
  /// In ru, this message translates to:
  /// **'Отразить'**
  String get editorMirror;

  /// No description provided for @editorRatios.
  ///
  /// In ru, this message translates to:
  /// **'Соотношение сторон'**
  String get editorRatios;

  /// No description provided for @editorRatioFree.
  ///
  /// In ru, this message translates to:
  /// **'Свободно'**
  String get editorRatioFree;

  /// No description provided for @editorRatioOriginal.
  ///
  /// In ru, this message translates to:
  /// **'Оригинал'**
  String get editorRatioOriginal;

  /// No description provided for @editorRatioSquare.
  ///
  /// In ru, this message translates to:
  /// **'Квадрат'**
  String get editorRatioSquare;

  /// No description provided for @editorCorners.
  ///
  /// In ru, this message translates to:
  /// **'Углы'**
  String get editorCorners;

  /// No description provided for @editorCornersHint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите, насколько скруглить углы.'**
  String get editorCornersHint;

  /// No description provided for @editorCornersLarge.
  ///
  /// In ru, this message translates to:
  /// **'Большие'**
  String get editorCornersLarge;

  /// No description provided for @editorCornersMedium.
  ///
  /// In ru, this message translates to:
  /// **'Средние'**
  String get editorCornersMedium;

  /// No description provided for @editorCornersSmall.
  ///
  /// In ru, this message translates to:
  /// **'Маленькие'**
  String get editorCornersSmall;

  /// No description provided for @editorCornersNone.
  ///
  /// In ru, this message translates to:
  /// **'Без скругления'**
  String get editorCornersNone;

  /// No description provided for @editorAdjust.
  ///
  /// In ru, this message translates to:
  /// **'Коррекция'**
  String get editorAdjust;

  /// No description provided for @editorTints.
  ///
  /// In ru, this message translates to:
  /// **'Оттенки'**
  String get editorTints;

  /// No description provided for @editorBlur.
  ///
  /// In ru, this message translates to:
  /// **'Размытие'**
  String get editorBlur;

  /// No description provided for @editorCurves.
  ///
  /// In ru, this message translates to:
  /// **'Кривые'**
  String get editorCurves;

  /// No description provided for @editorSkin.
  ///
  /// In ru, this message translates to:
  /// **'Сглаживание кожи'**
  String get editorSkin;

  /// No description provided for @editorEnhance.
  ///
  /// In ru, this message translates to:
  /// **'Улучшение'**
  String get editorEnhance;

  /// No description provided for @editorExposure.
  ///
  /// In ru, this message translates to:
  /// **'Экспозиция'**
  String get editorExposure;

  /// No description provided for @editorContrast.
  ///
  /// In ru, this message translates to:
  /// **'Контраст'**
  String get editorContrast;

  /// No description provided for @editorSaturation.
  ///
  /// In ru, this message translates to:
  /// **'Насыщенность'**
  String get editorSaturation;

  /// No description provided for @editorWarmth.
  ///
  /// In ru, this message translates to:
  /// **'Теплота'**
  String get editorWarmth;

  /// No description provided for @editorFade.
  ///
  /// In ru, this message translates to:
  /// **'Выцветание'**
  String get editorFade;

  /// No description provided for @editorHighlights.
  ///
  /// In ru, this message translates to:
  /// **'Света'**
  String get editorHighlights;

  /// No description provided for @editorShadows.
  ///
  /// In ru, this message translates to:
  /// **'Тени'**
  String get editorShadows;

  /// No description provided for @editorVignette.
  ///
  /// In ru, this message translates to:
  /// **'Виньетка'**
  String get editorVignette;

  /// No description provided for @editorGrain.
  ///
  /// In ru, this message translates to:
  /// **'Зерно'**
  String get editorGrain;

  /// No description provided for @editorSharpen.
  ///
  /// In ru, this message translates to:
  /// **'Резкость'**
  String get editorSharpen;

  /// No description provided for @editorBrightness.
  ///
  /// In ru, this message translates to:
  /// **'Яркость'**
  String get editorBrightness;

  /// No description provided for @editorTintShadows.
  ///
  /// In ru, this message translates to:
  /// **'Тени'**
  String get editorTintShadows;

  /// No description provided for @editorTintHighlights.
  ///
  /// In ru, this message translates to:
  /// **'Света'**
  String get editorTintHighlights;

  /// No description provided for @editorIntensity.
  ///
  /// In ru, this message translates to:
  /// **'Интенсивность'**
  String get editorIntensity;

  /// No description provided for @editorNone.
  ///
  /// In ru, this message translates to:
  /// **'Нет'**
  String get editorNone;

  /// No description provided for @editorBlurOff.
  ///
  /// In ru, this message translates to:
  /// **'Выкл.'**
  String get editorBlurOff;

  /// No description provided for @editorBlurRadial.
  ///
  /// In ru, this message translates to:
  /// **'Круговое'**
  String get editorBlurRadial;

  /// No description provided for @editorBlurLinear.
  ///
  /// In ru, this message translates to:
  /// **'Линейное'**
  String get editorBlurLinear;

  /// No description provided for @editorCurveAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get editorCurveAll;

  /// No description provided for @editorCurveRed.
  ///
  /// In ru, this message translates to:
  /// **'Красный'**
  String get editorCurveRed;

  /// No description provided for @editorCurveGreen.
  ///
  /// In ru, this message translates to:
  /// **'Зелёный'**
  String get editorCurveGreen;

  /// No description provided for @editorCurveBlue.
  ///
  /// In ru, this message translates to:
  /// **'Синий'**
  String get editorCurveBlue;

  /// No description provided for @editorBrush.
  ///
  /// In ru, this message translates to:
  /// **'Рисунок'**
  String get editorBrush;

  /// No description provided for @editorShapes.
  ///
  /// In ru, this message translates to:
  /// **'Фигуры'**
  String get editorShapes;

  /// No description provided for @editorText.
  ///
  /// In ru, this message translates to:
  /// **'Текст'**
  String get editorText;

  /// No description provided for @editorStickers.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры'**
  String get editorStickers;

  /// No description provided for @editorAllColours.
  ///
  /// In ru, this message translates to:
  /// **'Все цвета'**
  String get editorAllColours;

  /// No description provided for @editorTrim.
  ///
  /// In ru, this message translates to:
  /// **'Обрезка по времени'**
  String get editorTrim;

  /// No description provided for @editorMute.
  ///
  /// In ru, this message translates to:
  /// **'Без звука'**
  String get editorMute;

  /// No description provided for @editorQuality.
  ///
  /// In ru, this message translates to:
  /// **'Качество'**
  String get editorQuality;

  /// No description provided for @editorCover.
  ///
  /// In ru, this message translates to:
  /// **'Обложка'**
  String get editorCover;

  /// No description provided for @editorMuted.
  ///
  /// In ru, this message translates to:
  /// **'Видео отправится без звука'**
  String get editorMuted;

  /// No description provided for @editorUnmuted.
  ///
  /// In ru, this message translates to:
  /// **'Видео отправится со звуком'**
  String get editorUnmuted;

  /// No description provided for @editorQualityFixed.
  ///
  /// In ru, this message translates to:
  /// **'Видео слишком маленькое для выбора качества'**
  String get editorQualityFixed;

  /// No description provided for @editorQualityLow.
  ///
  /// In ru, this message translates to:
  /// **'Низкое'**
  String get editorQualityLow;

  /// No description provided for @editorQualityHigh.
  ///
  /// In ru, this message translates to:
  /// **'Высокое'**
  String get editorQualityHigh;

  /// No description provided for @editorPlay.
  ///
  /// In ru, this message translates to:
  /// **'Воспроизвести'**
  String get editorPlay;

  /// No description provided for @editorPause.
  ///
  /// In ru, this message translates to:
  /// **'Пауза'**
  String get editorPause;

  /// No description provided for @editorQualityWhole.
  ///
  /// In ru, this message translates to:
  /// **'Оригинал'**
  String get editorQualityWhole;

  /// No description provided for @editorSetCover.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать обложку'**
  String get editorSetCover;

  /// No description provided for @editorCoverFromPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Из галереи'**
  String get editorCoverFromPhotos;

  /// No description provided for @editorTrimStart.
  ///
  /// In ru, this message translates to:
  /// **'Начало'**
  String get editorTrimStart;

  /// No description provided for @editorTrimEnd.
  ///
  /// In ru, this message translates to:
  /// **'Конец'**
  String get editorTrimEnd;

  /// No description provided for @editorPosition.
  ///
  /// In ru, this message translates to:
  /// **'Позиция'**
  String get editorPosition;

  /// No description provided for @editorCutout.
  ///
  /// In ru, this message translates to:
  /// **'Вырезать'**
  String get editorCutout;

  /// No description provided for @editorCutoutHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на объект, чтобы вырезать его'**
  String get editorCutoutHint;

  /// No description provided for @editorUndoCut.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть фон'**
  String get editorUndoCut;

  /// No description provided for @editorErase.
  ///
  /// In ru, this message translates to:
  /// **'Стереть'**
  String get editorErase;

  /// No description provided for @editorRestore.
  ///
  /// In ru, this message translates to:
  /// **'Восстановить'**
  String get editorRestore;

  /// No description provided for @editorOutline.
  ///
  /// In ru, this message translates to:
  /// **'Контур'**
  String get editorOutline;

  /// No description provided for @editorBrushSize.
  ///
  /// In ru, this message translates to:
  /// **'Размер'**
  String get editorBrushSize;

  /// No description provided for @editorNotCutOut.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось вырезать объект'**
  String get editorNotCutOut;

  /// No description provided for @editorMotionStill.
  ///
  /// In ru, this message translates to:
  /// **'Анимация здесь не проигрывается'**
  String get editorMotionStill;

  /// No description provided for @editorMotionReordered.
  ///
  /// In ru, this message translates to:
  /// **'Порядок некоторых элементов изменился'**
  String get editorMotionReordered;

  /// No description provided for @editorColourGrid.
  ///
  /// In ru, this message translates to:
  /// **'Сетка'**
  String get editorColourGrid;

  /// No description provided for @editorColourSpectrum.
  ///
  /// In ru, this message translates to:
  /// **'Спектр'**
  String get editorColourSpectrum;

  /// No description provided for @editorColourSliders.
  ///
  /// In ru, this message translates to:
  /// **'Ползунки'**
  String get editorColourSliders;

  /// No description provided for @editorColourRed.
  ///
  /// In ru, this message translates to:
  /// **'Красный'**
  String get editorColourRed;

  /// No description provided for @editorColourGreen.
  ///
  /// In ru, this message translates to:
  /// **'Зелёный'**
  String get editorColourGreen;

  /// No description provided for @editorColourBlue.
  ///
  /// In ru, this message translates to:
  /// **'Синий'**
  String get editorColourBlue;

  /// No description provided for @editorColourOpacity.
  ///
  /// In ru, this message translates to:
  /// **'Непрозрачность'**
  String get editorColourOpacity;

  /// No description provided for @editorColourHex.
  ///
  /// In ru, this message translates to:
  /// **'Цвет в HEX #'**
  String get editorColourHex;

  /// No description provided for @editorColourEyedropper.
  ///
  /// In ru, this message translates to:
  /// **'Взять цвет с изображения'**
  String get editorColourEyedropper;

  /// No description provided for @editorColourDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get editorColourDone;

  /// No description provided for @editorColourCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get editorColourCancel;

  /// No description provided for @editorColourClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get editorColourClose;

  /// No description provided for @editorColourColor.
  ///
  /// In ru, this message translates to:
  /// **'Цвет'**
  String get editorColourColor;

  /// No description provided for @editorDrawPen.
  ///
  /// In ru, this message translates to:
  /// **'Ручка'**
  String get editorDrawPen;

  /// No description provided for @editorDrawMarker.
  ///
  /// In ru, this message translates to:
  /// **'Маркер'**
  String get editorDrawMarker;

  /// No description provided for @editorDrawNeon.
  ///
  /// In ru, this message translates to:
  /// **'Неон'**
  String get editorDrawNeon;

  /// No description provided for @editorDrawArrowBrush.
  ///
  /// In ru, this message translates to:
  /// **'Кисть-стрелка'**
  String get editorDrawArrowBrush;

  /// No description provided for @editorDrawEraser.
  ///
  /// In ru, this message translates to:
  /// **'Ластик'**
  String get editorDrawEraser;

  /// No description provided for @editorDrawBlur.
  ///
  /// In ru, this message translates to:
  /// **'Размытие'**
  String get editorDrawBlur;

  /// No description provided for @editorDrawSize.
  ///
  /// In ru, this message translates to:
  /// **'Размер'**
  String get editorDrawSize;

  /// No description provided for @editorDrawColour.
  ///
  /// In ru, this message translates to:
  /// **'Цвет'**
  String get editorDrawColour;

  /// No description provided for @editorDrawClear.
  ///
  /// In ru, this message translates to:
  /// **'Очистить рисунок'**
  String get editorDrawClear;

  /// No description provided for @editorDrawClearText.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get editorDrawClearText;

  /// No description provided for @editorDrawAddShape.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фигуру'**
  String get editorDrawAddShape;

  /// No description provided for @editorDrawRectangle.
  ///
  /// In ru, this message translates to:
  /// **'Прямоугольник'**
  String get editorDrawRectangle;

  /// No description provided for @editorDrawEllipse.
  ///
  /// In ru, this message translates to:
  /// **'Круг'**
  String get editorDrawEllipse;

  /// No description provided for @editorDrawStar.
  ///
  /// In ru, this message translates to:
  /// **'Звезда'**
  String get editorDrawStar;

  /// No description provided for @editorDrawBubble.
  ///
  /// In ru, this message translates to:
  /// **'Облачко'**
  String get editorDrawBubble;

  /// No description provided for @editorDrawArrow.
  ///
  /// In ru, this message translates to:
  /// **'Стрелка'**
  String get editorDrawArrow;

  /// No description provided for @editorDrawFilled.
  ///
  /// In ru, this message translates to:
  /// **'С заливкой'**
  String get editorDrawFilled;

  /// No description provided for @editorDrawAddText.
  ///
  /// In ru, this message translates to:
  /// **'Добавить текст'**
  String get editorDrawAddText;

  /// No description provided for @editorDrawTextHint.
  ///
  /// In ru, this message translates to:
  /// **'Ваш текст'**
  String get editorDrawTextHint;

  /// No description provided for @editorDrawEmoji.
  ///
  /// In ru, this message translates to:
  /// **'Эмодзи'**
  String get editorDrawEmoji;

  /// No description provided for @editorDrawKeyboard.
  ///
  /// In ru, this message translates to:
  /// **'Клавиатура'**
  String get editorDrawKeyboard;

  /// No description provided for @editorDrawStyle.
  ///
  /// In ru, this message translates to:
  /// **'Стиль'**
  String get editorDrawStyle;

  /// No description provided for @editorDrawStyleFilled.
  ///
  /// In ru, this message translates to:
  /// **'С заливкой'**
  String get editorDrawStyleFilled;

  /// No description provided for @editorDrawStyleSemi.
  ///
  /// In ru, this message translates to:
  /// **'Полупрозрачный'**
  String get editorDrawStyleSemi;

  /// No description provided for @editorDrawStyleFramed.
  ///
  /// In ru, this message translates to:
  /// **'С обводкой'**
  String get editorDrawStyleFramed;

  /// No description provided for @editorDrawStylePlain.
  ///
  /// In ru, this message translates to:
  /// **'Обычный'**
  String get editorDrawStylePlain;

  /// No description provided for @editorDrawTypeface.
  ///
  /// In ru, this message translates to:
  /// **'Шрифт'**
  String get editorDrawTypeface;

  /// No description provided for @editorDrawAlign.
  ///
  /// In ru, this message translates to:
  /// **'Выравнивание'**
  String get editorDrawAlign;

  /// No description provided for @editorDrawAlignStart.
  ///
  /// In ru, this message translates to:
  /// **'По началу'**
  String get editorDrawAlignStart;

  /// No description provided for @editorDrawAlignCenter.
  ///
  /// In ru, this message translates to:
  /// **'По центру'**
  String get editorDrawAlignCenter;

  /// No description provided for @editorDrawAlignEnd.
  ///
  /// In ru, this message translates to:
  /// **'По концу'**
  String get editorDrawAlignEnd;

  /// No description provided for @editorDrawSticker.
  ///
  /// In ru, this message translates to:
  /// **'Стикер'**
  String get editorDrawSticker;

  /// No description provided for @editorDrawPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Фото'**
  String get editorDrawPhoto;

  /// No description provided for @editorDrawMenu.
  ///
  /// In ru, this message translates to:
  /// **'Действия'**
  String get editorDrawMenu;

  /// No description provided for @editorDrawBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get editorDrawBack;

  /// No description provided for @editorDrawDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get editorDrawDelete;

  /// No description provided for @editorDrawEdit.
  ///
  /// In ru, this message translates to:
  /// **'Изменить'**
  String get editorDrawEdit;

  /// No description provided for @editorDrawFlip.
  ///
  /// In ru, this message translates to:
  /// **'Отразить'**
  String get editorDrawFlip;

  /// No description provided for @editorDrawBringForward.
  ///
  /// In ru, this message translates to:
  /// **'На передний план'**
  String get editorDrawBringForward;

  /// No description provided for @editorDrawDuplicate.
  ///
  /// In ru, this message translates to:
  /// **'Дублировать'**
  String get editorDrawDuplicate;

  /// A typeface of the media editor by its id.
  ///
  /// In ru, this message translates to:
  /// **'{typeface, select, regular{Обычный} italic{Курсив} serif{С засечками} condensed{Узкий} mono{Моноширинный} hand{Рукописный} other{{typeface}}}'**
  String editorTypeface(String typeface);

  /// No description provided for @editorOpenFailedPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть фото'**
  String get editorOpenFailedPhoto;

  /// No description provided for @editorPickAnother.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать другое'**
  String get editorPickAnother;

  /// No description provided for @editorUnavailableTitle.
  ///
  /// In ru, this message translates to:
  /// **'Редактор недоступен'**
  String get editorUnavailableTitle;

  /// No description provided for @editorUnavailableMessage.
  ///
  /// In ru, this message translates to:
  /// **'Здесь приложению негде хранить изменённые фото.'**
  String get editorUnavailableMessage;

  /// No description provided for @editorNotKept.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить изменения'**
  String get editorNotKept;

  /// No description provided for @editorCreateSticker.
  ///
  /// In ru, this message translates to:
  /// **'Создать стикер'**
  String get editorCreateSticker;

  /// No description provided for @attachLibraryEdited.
  ///
  /// In ru, this message translates to:
  /// **'изменено'**
  String get attachLibraryEdited;

  /// No description provided for @attachReplacePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Заменить на фото'**
  String get attachReplacePhoto;

  /// No description provided for @attachReplaceVideo.
  ///
  /// In ru, this message translates to:
  /// **'Заменить на видео'**
  String get attachReplaceVideo;

  /// No description provided for @attachReplaceFile.
  ///
  /// In ru, this message translates to:
  /// **'Заменить на файл'**
  String get attachReplaceFile;

  /// No description provided for @attachReplaceGif.
  ///
  /// In ru, this message translates to:
  /// **'Заменить на GIF'**
  String get attachReplaceGif;

  /// No description provided for @attachBoxSendAsDocument.
  ///
  /// In ru, this message translates to:
  /// **'Отправить как документ'**
  String get attachBoxSendAsDocument;

  /// No description provided for @attachBoxRenameFile.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать'**
  String get attachBoxRenameFile;

  /// No description provided for @attachBoxRenameTitle.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать файл'**
  String get attachBoxRenameTitle;

  /// No description provided for @attachBoxEditCaption.
  ///
  /// In ru, this message translates to:
  /// **'Изменить подпись'**
  String get attachBoxEditCaption;

  /// No description provided for @attachBoxSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get attachBoxSave;

  /// No description provided for @attachBoxEditHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на фото, чтобы изменить его.'**
  String get attachBoxEditHint;

  /// No description provided for @attachBoxOneFile.
  ///
  /// In ru, this message translates to:
  /// **'В сообщение можно вставить только один файл.'**
  String get attachBoxOneFile;

  /// No description provided for @attachDropImagesHere.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите сюда изображения'**
  String get attachDropImagesHere;

  /// No description provided for @attachDropPhotosHere.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите сюда фото'**
  String get attachDropPhotosHere;

  /// No description provided for @attachDropMediaHere.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите сюда фото и видео'**
  String get attachDropMediaHere;

  /// No description provided for @attachDropFilesHere.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите сюда файлы'**
  String get attachDropFilesHere;

  /// No description provided for @attachDropFolderHere.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите сюда папку'**
  String get attachDropFolderHere;

  /// No description provided for @attachDropToSendUncompressed.
  ///
  /// In ru, this message translates to:
  /// **'чтобы отправить их без сжатия'**
  String get attachDropToSendUncompressed;

  /// No description provided for @attachDropToSendQuick.
  ///
  /// In ru, this message translates to:
  /// **'для быстрой отправки'**
  String get attachDropToSendQuick;

  /// No description provided for @attachDropToSendAsMedia.
  ///
  /// In ru, this message translates to:
  /// **'чтобы отправить их как медиа'**
  String get attachDropToSendAsMedia;

  /// No description provided for @attachDropToSendAsFiles.
  ///
  /// In ru, this message translates to:
  /// **'чтобы отправить их как документы'**
  String get attachDropToSendAsFiles;

  /// No description provided for @attachDropToSendFolderFiles.
  ///
  /// In ru, this message translates to:
  /// **'чтобы отправить все её файлы'**
  String get attachDropToSendFolderFiles;

  /// No description provided for @attachDropFilesHereToSend.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите файлы сюда для отправки'**
  String get attachDropFilesHereToSend;

  /// No description provided for @attachDropQuickly.
  ///
  /// In ru, this message translates to:
  /// **'быстрым способом'**
  String get attachDropQuickly;

  /// No description provided for @attachDropUncompressed.
  ///
  /// In ru, this message translates to:
  /// **'без сжатия'**
  String get attachDropUncompressed;

  /// No description provided for @attachDropAddItems.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =1{Добавить файл} other{Добавить файлы}}'**
  String attachDropAddItems(int count);

  /// No description provided for @attachEditNotOpened.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть файл'**
  String get attachEditNotOpened;

  /// No description provided for @attachEditNotFinished.
  ///
  /// In ru, this message translates to:
  /// **'Изменения не сохранены'**
  String get attachEditNotFinished;

  /// No description provided for @attachEditsLost.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =1{Правки фото не сохранились} other{Правки некоторых фото не сохранились}}'**
  String attachEditsLost(int count);

  /// No description provided for @dropRefusedNotAFile.
  ///
  /// In ru, this message translates to:
  /// **'Это нельзя отправить файлами'**
  String get dropRefusedNotAFile;

  /// No description provided for @dropRefusedTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Файл слишком большой для отправки'**
  String get dropRefusedTooLarge;

  /// No description provided for @dropRefusedUnreadable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать файл'**
  String get dropRefusedUnreadable;

  /// No description provided for @dropRefusedEmptyFolder.
  ///
  /// In ru, this message translates to:
  /// **'В папке нет файлов'**
  String get dropRefusedEmptyFolder;

  /// No description provided for @dropRefusedNotHere.
  ///
  /// In ru, this message translates to:
  /// **'В этот чат нельзя отправлять файлы'**
  String get dropRefusedNotHere;

  /// No description provided for @dropRefusedNotIntoMessage.
  ///
  /// In ru, this message translates to:
  /// **'Это нельзя вставить в сообщение'**
  String get dropRefusedNotIntoMessage;

  /// No description provided for @dropRefusedIsSending.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение уже отправляется'**
  String get dropRefusedIsSending;

  /// No description provided for @messageEditAddMedia.
  ///
  /// In ru, this message translates to:
  /// **'Добавить медиа'**
  String get messageEditAddMedia;

  /// No description provided for @messageEditAddMediaHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы добавить медиа'**
  String get messageEditAddMediaHint;

  /// Opens the media of an edited message in the editor, by its kind.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, photo{Изменить фото} video{Изменить видео} animation{Изменить GIF} audio{Изменить аудио} other{Изменить файл}}'**
  String messageEditMedia(String kind);

  /// No description provided for @messageEditMediaHint.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, photo{Нажмите, чтобы изменить фото} video{Нажмите, чтобы изменить видео} animation{Нажмите, чтобы изменить GIF} audio{Нажмите, чтобы изменить аудио} other{Нажмите, чтобы изменить файл}}'**
  String messageEditMediaHint(String kind);

  /// No description provided for @messageEditReplace.
  ///
  /// In ru, this message translates to:
  /// **'{kind, select, photo{Заменить фото} video{Заменить видео} animation{Заменить GIF} audio{Заменить аудио} other{Заменить файл}}'**
  String messageEditReplace(String kind);

  /// No description provided for @messageEditSendAsNew.
  ///
  /// In ru, this message translates to:
  /// **'Отправить как новое'**
  String get messageEditSendAsNew;

  /// No description provided for @messageEditGone.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение удалено'**
  String get messageEditGone;

  /// No description provided for @messageEditNotReplaced.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить сообщение'**
  String get messageEditNotReplaced;

  /// No description provided for @messageEditOnlyOneFile.
  ///
  /// In ru, this message translates to:
  /// **'В сообщение можно вставить только один файл'**
  String get messageEditOnlyOneFile;

  /// No description provided for @messageEditNotSent.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось отправить сообщение'**
  String get messageEditNotSent;

  /// No description provided for @editLostTitle.
  ///
  /// In ru, this message translates to:
  /// **'Правки потеряны'**
  String get editLostTitle;

  /// No description provided for @editLostMessage.
  ///
  /// In ru, this message translates to:
  /// **'Отредактированного фото больше нет, и восстановить правки не удалось. Можно выбрать фото снова, но оно отправится без правок.'**
  String get editLostMessage;

  /// No description provided for @notAPhotoTitle.
  ///
  /// In ru, this message translates to:
  /// **'Это не фото'**
  String get notAPhotoTitle;

  /// No description provided for @notAPhotoMessage.
  ///
  /// In ru, this message translates to:
  /// **'Правки потеряны, а выбранный файл не открылся как фото. Выберите другое, оно отправится без правок.'**
  String get notAPhotoMessage;

  /// No description provided for @sourceLostPickPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать фото'**
  String get sourceLostPickPhoto;

  /// No description provided for @bulletinEditLost.
  ///
  /// In ru, this message translates to:
  /// **'Не отправлено: исходного видео или правок больше нет. Без правок оно не отправляется.'**
  String get bulletinEditLost;

  /// Why a message or its media cannot be edited.
  ///
  /// In ru, this message translates to:
  /// **'{obstacle, select, notSent{Сообщение ещё не отправлено.} forwarded{Пересланное сообщение нельзя изменить.} notOwn{Изменять можно только свои сообщения.} windowPassed{Время на изменение сообщения истекло.} albumKind{Этот файл нельзя добавить в альбом.} protectedContent{Содержимое этого чата защищено от копирования.} notDownloaded{Сначала скачайте файл.} other{Это нельзя изменить.}}'**
  String denialNotEditable(String obstacle);

  /// No description provided for @settingsProfileSection.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get settingsProfileSection;

  /// No description provided for @settingsAvatar.
  ///
  /// In ru, this message translates to:
  /// **'Фото профиля'**
  String get settingsAvatar;

  /// No description provided for @settingsPickPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать фото'**
  String get settingsPickPhoto;

  /// No description provided for @settingsCropOnly.
  ///
  /// In ru, this message translates to:
  /// **'Только обрезать'**
  String get settingsCropOnly;

  /// No description provided for @settingsRemovePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Удалить фото'**
  String get settingsRemovePhoto;

  /// No description provided for @settingsAppearanceSection.
  ///
  /// In ru, this message translates to:
  /// **'Оформление'**
  String get settingsAppearanceSection;

  /// No description provided for @settingsWallpaper.
  ///
  /// In ru, this message translates to:
  /// **'Фон чатов'**
  String get settingsWallpaper;

  /// No description provided for @settingsWallpaperDefault.
  ///
  /// In ru, this message translates to:
  /// **'Стандартный'**
  String get settingsWallpaperDefault;

  /// No description provided for @settingsWallpaperOwn.
  ///
  /// In ru, this message translates to:
  /// **'Своё фото'**
  String get settingsWallpaperOwn;

  /// No description provided for @settingsWallpaperReset.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть стандартный'**
  String get settingsWallpaperReset;

  /// No description provided for @attachShowPreview.
  ///
  /// In ru, this message translates to:
  /// **'Показать предпросмотр'**
  String get attachShowPreview;

  /// No description provided for @attachLibraryFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить фото и видео'**
  String get attachLibraryFailed;

  /// No description provided for @attachLibraryRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get attachLibraryRetry;

  /// No description provided for @attachFileUnreadable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть файл'**
  String get attachFileUnreadable;

  /// No description provided for @attachFilesUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть файлы'**
  String get attachFilesUnavailable;

  /// No description provided for @attachFilesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выберите файл'**
  String get attachFilesTitle;

  /// No description provided for @attachFilesBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get attachFilesBack;

  /// No description provided for @attachFilesSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get attachFilesSearch;

  /// No description provided for @attachFilesClearSearch.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get attachFilesClearSearch;

  /// No description provided for @attachFilesCloseSearch.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть поиск'**
  String get attachFilesCloseSearch;

  /// No description provided for @attachFilesSortByDate.
  ///
  /// In ru, this message translates to:
  /// **'Сортировать по дате'**
  String get attachFilesSortByDate;

  /// No description provided for @attachFilesSortByName.
  ///
  /// In ru, this message translates to:
  /// **'Сортировать по имени'**
  String get attachFilesSortByName;

  /// No description provided for @attachFilesStorageTitle.
  ///
  /// In ru, this message translates to:
  /// **'Внутренняя память'**
  String get attachFilesStorageTitle;

  /// No description provided for @attachFilesStorageText.
  ///
  /// In ru, this message translates to:
  /// **'Обзор файловой системы'**
  String get attachFilesStorageText;

  /// No description provided for @attachFilesRemovableTitle.
  ///
  /// In ru, this message translates to:
  /// **'Карта памяти'**
  String get attachFilesRemovableTitle;

  /// No description provided for @attachFilesRemovableText.
  ///
  /// In ru, this message translates to:
  /// **'Обзор внешнего накопителя'**
  String get attachFilesRemovableText;

  /// No description provided for @attachFilesAppFolderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Папка приложения'**
  String get attachFilesAppFolderTitle;

  /// No description provided for @attachFilesAppFolderText.
  ///
  /// In ru, this message translates to:
  /// **'Обзор файлов приложения'**
  String get attachFilesAppFolderText;

  /// No description provided for @attachFilesGalleryTitle.
  ///
  /// In ru, this message translates to:
  /// **'Галерея'**
  String get attachFilesGalleryTitle;

  /// No description provided for @attachFilesGalleryText.
  ///
  /// In ru, this message translates to:
  /// **'Отправка изображений без сжатия'**
  String get attachFilesGalleryText;

  /// No description provided for @attachFilesFolder.
  ///
  /// In ru, this message translates to:
  /// **'Папка'**
  String get attachFilesFolder;

  /// No description provided for @attachFilesPickedElsewhere.
  ///
  /// In ru, this message translates to:
  /// **'Выбранные файлы'**
  String get attachFilesPickedElsewhere;

  /// No description provided for @attachFilesSent.
  ///
  /// In ru, this message translates to:
  /// **'Недавно отправленные файлы'**
  String get attachFilesSent;

  /// No description provided for @attachFilesByName.
  ///
  /// In ru, this message translates to:
  /// **'Файлы А–Я'**
  String get attachFilesByName;

  /// No description provided for @attachFilesLoading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка файлов'**
  String get attachFilesLoading;

  /// No description provided for @attachFilesNoneTitle.
  ///
  /// In ru, this message translates to:
  /// **'Нет недавних файлов'**
  String get attachFilesNoneTitle;

  /// No description provided for @attachFilesNoneText.
  ///
  /// In ru, this message translates to:
  /// **'Здесь появятся отправленные файлы.'**
  String get attachFilesNoneText;

  /// No description provided for @attachFilesEmptyFolderTitle.
  ///
  /// In ru, this message translates to:
  /// **'Пустая папка'**
  String get attachFilesEmptyFolderTitle;

  /// No description provided for @attachFilesEmptyFolderText.
  ///
  /// In ru, this message translates to:
  /// **'Здесь нет файлов.'**
  String get attachFilesEmptyFolderText;

  /// No description provided for @attachFilesNoResultsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get attachFilesNoResultsTitle;

  /// No description provided for @attachFilesNoResultsText.
  ///
  /// In ru, this message translates to:
  /// **'По запросу «{query}» ничего не найдено.'**
  String attachFilesNoResultsText(String query);

  /// No description provided for @attachFilesSearchFailedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Поиск не удался'**
  String get attachFilesSearchFailedTitle;

  /// No description provided for @attachFilesSearchFailedText.
  ///
  /// In ru, this message translates to:
  /// **'Попробуйте ещё раз позже.'**
  String get attachFilesSearchFailedText;

  /// No description provided for @attachFilesNoAccessTitle.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа'**
  String get attachFilesNoAccessTitle;

  /// No description provided for @attachFilesAccessNeeded.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите доступ, чтобы видеть эти файлы.'**
  String get attachFilesAccessNeeded;

  /// No description provided for @attachFilesAccessDenied.
  ///
  /// In ru, this message translates to:
  /// **'Доступ запрещён. Разрешите его в настройках системы.'**
  String get attachFilesAccessDenied;

  /// No description provided for @attachFilesAccessGone.
  ///
  /// In ru, this message translates to:
  /// **'Это хранилище больше недоступно.'**
  String get attachFilesAccessGone;

  /// No description provided for @attachFilesDate.
  ///
  /// In ru, this message translates to:
  /// **'{day}.{month}.{year}'**
  String attachFilesDate(String day, String month, String year);

  /// No description provided for @mediaVoiceKind.
  ///
  /// In ru, this message translates to:
  /// **'Голосовое сообщение'**
  String get mediaVoiceKind;

  /// The spoken action of the speed button, with the speed in digits.
  ///
  /// In ru, this message translates to:
  /// **'Скорость воспроизведения: {speed}'**
  String mediaSpeedAction(String speed);

  /// No description provided for @mediaUnlistened.
  ///
  /// In ru, this message translates to:
  /// **'Не прослушано'**
  String get mediaUnlistened;

  /// No description provided for @mediaTranscribeAction.
  ///
  /// In ru, this message translates to:
  /// **'Показать расшифровку'**
  String get mediaTranscribeAction;

  /// No description provided for @mediaCloseTranscriptAction.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть расшифровку'**
  String get mediaCloseTranscriptAction;

  /// No description provided for @mediaTranscriptEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Слова не распознаны.'**
  String get mediaTranscriptEmpty;

  /// No description provided for @mediaTranscriptFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось расшифровать.'**
  String get mediaTranscriptFailed;

  /// No description provided for @mediaTranscriptTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Запись слишком длинная для расшифровки.'**
  String get mediaTranscriptTooLong;

  /// No description provided for @mediaTranscriptModelMissing.
  ///
  /// In ru, this message translates to:
  /// **'{language, select, none{Для расшифровки скачайте язык.} other{Для расшифровки скачайте язык: {language}.}}'**
  String mediaTranscriptModelMissing(String language);

  /// No description provided for @mediaTranscriptDownloadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось скачать модель речи.'**
  String get mediaTranscriptDownloadFailed;

  /// No description provided for @mediaTranscriptLanguageUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось определить язык.'**
  String get mediaTranscriptLanguageUnknown;

  /// No description provided for @mediaTranscriptLanguageNotSupported.
  ///
  /// In ru, this message translates to:
  /// **'{language, select, none{Этот язык пока не расшифровывается.} other{Этот язык пока не расшифровывается: {language}.}}'**
  String mediaTranscriptLanguageNotSupported(String language);

  /// No description provided for @mediaTranscriptDownloading.
  ///
  /// In ru, this message translates to:
  /// **'{language, select, none{Загрузка модели речи: {received} / {total}} other{Загрузка языка ({language}): {received} / {total}}}'**
  String mediaTranscriptDownloading(
    String language,
    String received,
    String total,
  );

  /// No description provided for @speechLanguageName.
  ///
  /// In ru, this message translates to:
  /// **'{code, select, af{африкаанс} am{амхарский} ar{арабский} as{ассамский} az{азербайджанский} ba{башкирский} be{белорусский} bg{болгарский} bn{бенгальский} bs{боснийский} ca{каталанский} cs{чешский} da{датский} de{немецкий} el{греческий} en{английский} es{испанский} et{эстонский} fa{персидский} fi{финский} fr{французский} gu{гуджарати} he{иврит} hi{хинди} hr{хорватский} hu{венгерский} hy{армянский} id{индонезийский} is{исландский} it{итальянский} ja{японский} ka{грузинский} kk{казахский} km{кхмерский} kn{каннада} ko{корейский} ku{курдский} ky{киргизский} lo{лаосский} lt{литовский} lv{латышский} mk{македонский} ml{малаялам} mn{монгольский} mr{маратхи} ms{малайский} my{бирманский} ne{непальский} nl{нидерландский} no{норвежский} or{ория} pa{панджаби} pl{польский} pt{португальский} ro{румынский} ru{русский} si{сингальский} sk{словацкий} sl{словенский} sq{албанский} sr{сербский} sv{шведский} sw{суахили} ta{тамильский} te{телугу} tg{таджикский} th{тайский} tk{туркменский} tl{тагальский} tr{турецкий} tt{татарский} uk{украинский} ur{урду} uz{узбекский} vi{вьетнамский} yue{кантонский} zh{китайский} other{}}'**
  String speechLanguageName(String code);

  /// No description provided for @mediaRoundKind.
  ///
  /// In ru, this message translates to:
  /// **'Видеосообщение'**
  String get mediaRoundKind;

  /// How far a held side of a round video has run it.
  ///
  /// In ru, this message translates to:
  /// **'{seconds} сек.'**
  String mediaScanSeconds(int seconds);

  /// No description provided for @recordSlideToCancel.
  ///
  /// In ru, this message translates to:
  /// **'Влево — отмена'**
  String get recordSlideToCancel;

  /// No description provided for @recordReleaseToSend.
  ///
  /// In ru, this message translates to:
  /// **'Для отмены отпустите курсор вне поля'**
  String get recordReleaseToSend;

  /// No description provided for @recordCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get recordCancel;

  /// No description provided for @recordPause.
  ///
  /// In ru, this message translates to:
  /// **'Пауза'**
  String get recordPause;

  /// No description provided for @recordResume.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get recordResume;

  /// Spoken while recording, with the time as it is shown.
  ///
  /// In ru, this message translates to:
  /// **'Идёт запись, {time}'**
  String recordRecording(String time);

  /// No description provided for @recordVoiceKind.
  ///
  /// In ru, this message translates to:
  /// **'Голосовое сообщение'**
  String get recordVoiceKind;

  /// No description provided for @recordRoundKind.
  ///
  /// In ru, this message translates to:
  /// **'Видеосообщение'**
  String get recordRoundKind;

  /// No description provided for @recordHoldForVoice.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте для записи звука. Нажмите для переключения в режим видео.'**
  String get recordHoldForVoice;

  /// No description provided for @recordHoldForRound.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте для записи видео. Нажмите для переключения в голосовой режим.'**
  String get recordHoldForRound;

  /// No description provided for @recordHoldForVoiceOnly.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте для записи звука.'**
  String get recordHoldForVoiceOnly;

  /// No description provided for @recordHoldForRoundOnly.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте для записи видео.'**
  String get recordHoldForRoundOnly;

  /// No description provided for @recordSwitchCamera.
  ///
  /// In ru, this message translates to:
  /// **'Сменить камеру'**
  String get recordSwitchCamera;

  /// No description provided for @recordFlashOn.
  ///
  /// In ru, this message translates to:
  /// **'Включить вспышку'**
  String get recordFlashOn;

  /// No description provided for @recordFlashOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключить вспышку'**
  String get recordFlashOff;

  /// No description provided for @recordDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get recordDelete;

  /// No description provided for @recordTrimStart.
  ///
  /// In ru, this message translates to:
  /// **'Начало записи'**
  String get recordTrimStart;

  /// No description provided for @recordTrimEnd.
  ///
  /// In ru, this message translates to:
  /// **'Конец записи'**
  String get recordTrimEnd;

  /// No description provided for @recordPlay.
  ///
  /// In ru, this message translates to:
  /// **'Прослушать запись'**
  String get recordPlay;

  /// No description provided for @recordSlideToLock.
  ///
  /// In ru, this message translates to:
  /// **'Проведите вверх, чтобы зафиксировать запись'**
  String get recordSlideToLock;

  /// No description provided for @recordPauseHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на паузу, чтобы обрезать или прослушать'**
  String get recordPauseHint;

  /// No description provided for @recordViewOnce.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовое'**
  String get recordViewOnce;

  /// No description provided for @recordViewOnceHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы сделать сообщение одноразовым.'**
  String get recordViewOnceHint;

  /// No description provided for @recordViewOnceVoiceOn.
  ///
  /// In ru, this message translates to:
  /// **'Получатель сможет прослушать его только один раз.'**
  String get recordViewOnceVoiceOn;

  /// No description provided for @recordViewOnceRoundOn.
  ///
  /// In ru, this message translates to:
  /// **'Получатель сможет воспроизвести его только один раз.'**
  String get recordViewOnceRoundOn;

  /// No description provided for @recordDiscardVoiceTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить голосовое сообщение'**
  String get recordDiscardVoiceTitle;

  /// No description provided for @recordDiscardVoiceText.
  ///
  /// In ru, this message translates to:
  /// **'Остановить запись и удалить голосовое сообщение?'**
  String get recordDiscardVoiceText;

  /// No description provided for @recordDiscardVoiceTakeText.
  ///
  /// In ru, this message translates to:
  /// **'Удалить записанное голосовое сообщение?'**
  String get recordDiscardVoiceTakeText;

  /// No description provided for @recordDiscardRoundTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить видеосообщение'**
  String get recordDiscardRoundTitle;

  /// No description provided for @recordDiscardRoundText.
  ///
  /// In ru, this message translates to:
  /// **'Остановить запись и удалить видеосообщение?'**
  String get recordDiscardRoundText;

  /// No description provided for @recordDiscardRoundTakeText.
  ///
  /// In ru, this message translates to:
  /// **'Удалить записанное видеосообщение?'**
  String get recordDiscardRoundTakeText;

  /// No description provided for @recordDiscard.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get recordDiscard;

  /// No description provided for @recordGoOn.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get recordGoOn;

  /// No description provided for @recordStopTitle.
  ///
  /// In ru, this message translates to:
  /// **'Остановить запись'**
  String get recordStopTitle;

  /// No description provided for @recordStopText.
  ///
  /// In ru, this message translates to:
  /// **'Запись останется в этом чате до вашего возвращения.'**
  String get recordStopText;

  /// No description provided for @recordStop.
  ///
  /// In ru, this message translates to:
  /// **'Остановить'**
  String get recordStop;

  /// No description provided for @recordTrimTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обрезать до выбранного фрагмента?'**
  String get recordTrimTitle;

  /// No description provided for @recordTrimText.
  ///
  /// In ru, this message translates to:
  /// **'Звук за пределами фрагмента будет удалён, и запись сразу продолжится.'**
  String get recordTrimText;

  /// No description provided for @recordTrimConfirm.
  ///
  /// In ru, this message translates to:
  /// **'ОК'**
  String get recordTrimConfirm;

  /// No description provided for @recordListening.
  ///
  /// In ru, this message translates to:
  /// **'Слушаю…'**
  String get recordListening;

  /// No description provided for @recordNoWords.
  ///
  /// In ru, this message translates to:
  /// **'Текст не распознан'**
  String get recordNoWords;

  /// No description provided for @recordSendAsText.
  ///
  /// In ru, this message translates to:
  /// **'Отправить текстом'**
  String get recordSendAsText;

  /// Under a recording whose words wait for a model, in megabytes.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка модели речи… {received} / {total} МБ'**
  String recordSpeechDownloading(int received, int total);

  /// The same where there is little room.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка модели речи… {percent}%'**
  String recordSpeechDownloadingShare(int percent);

  /// A recording cannot be written down before the language is downloaded.
  ///
  /// In ru, this message translates to:
  /// **'Этого языка ещё нет на устройстве: {language}'**
  String recordSpeechModelMissing(String language);

  /// The same where the language has no name.
  ///
  /// In ru, this message translates to:
  /// **'Этого языка ещё нет на устройстве'**
  String get recordSpeechModelMissingUnnamed;

  /// The button beside it.
  ///
  /// In ru, this message translates to:
  /// **'Скачать: {language}'**
  String recordSpeechDownload(String language);

  /// No description provided for @recordSpeechDownloadUnnamed.
  ///
  /// In ru, this message translates to:
  /// **'Скачать'**
  String get recordSpeechDownloadUnnamed;

  /// The recording is over and its text is not.
  ///
  /// In ru, this message translates to:
  /// **'Дописываем последние слова…'**
  String get recordSpeechLastWords;

  /// Does not wait for the last words.
  ///
  /// In ru, this message translates to:
  /// **'Пропустить'**
  String get recordSpeechSkip;

  /// The button that chooses the language of a recording, for a screen reader.
  ///
  /// In ru, this message translates to:
  /// **'Язык: {language}'**
  String recordSpeechLanguage(String language);

  /// No description provided for @recordSpeechLanguageUnnamed.
  ///
  /// In ru, this message translates to:
  /// **'Язык определяется'**
  String get recordSpeechLanguageUnnamed;

  /// On that button while the language is not known.
  ///
  /// In ru, this message translates to:
  /// **'Определение…'**
  String get recordSpeechDetecting;

  /// The first choice of its menu.
  ///
  /// In ru, this message translates to:
  /// **'Определять автоматически'**
  String get recordSpeechDetectLanguage;

  /// No description provided for @recordSpeechSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки речи'**
  String get recordSpeechSettings;

  /// Sends the text of a dictation.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get recordSpeechSend;

  /// No description provided for @recordSpeechFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось записать слова'**
  String get recordSpeechFailed;

  /// No description provided for @recordSpeechDownloadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось скачать модель речи'**
  String get recordSpeechDownloadFailed;

  /// Why a recording has no text.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы видеть слова, скачайте язык: {language}'**
  String recordSpeechNoModel(String language);

  /// No description provided for @recordSpeechNoModelUnnamed.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы видеть слова, скачайте язык'**
  String get recordSpeechNoModelUnnamed;

  /// No description provided for @recordSpeechLanguageUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось определить язык'**
  String get recordSpeechLanguageUnknown;

  /// No description provided for @recordSpeechNotSupported.
  ///
  /// In ru, this message translates to:
  /// **'Этот язык пока не записывается: {language}'**
  String recordSpeechNotSupported(String language);

  /// No description provided for @recordSpeechNotSupportedUnnamed.
  ///
  /// In ru, this message translates to:
  /// **'Этот язык пока не записывается'**
  String get recordSpeechNotSupportedUnnamed;

  /// No description provided for @recordSpeechTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Запись слишком длинная, чтобы записать слова'**
  String get recordSpeechTooLong;

  /// Spoken words are longer than a message may be.
  ///
  /// In ru, this message translates to:
  /// **'Текст не помещается в одно сообщение.'**
  String get recordSpeechTextTooLong;

  /// No description provided for @playerYou.
  ///
  /// In ru, this message translates to:
  /// **'Вы'**
  String get playerYou;

  /// No description provided for @playerVoiceKind.
  ///
  /// In ru, this message translates to:
  /// **'Голосовое сообщение'**
  String get playerVoiceKind;

  /// No description provided for @playerRoundKind.
  ///
  /// In ru, this message translates to:
  /// **'Видеосообщение'**
  String get playerRoundKind;

  /// No description provided for @playerUnknownTitle.
  ///
  /// In ru, this message translates to:
  /// **'Неизвестный трек'**
  String get playerUnknownTitle;

  /// No description provided for @playerUnknownPerformer.
  ///
  /// In ru, this message translates to:
  /// **'Неизвестный исполнитель'**
  String get playerUnknownPerformer;

  /// No description provided for @playerNormalSpeed.
  ///
  /// In ru, this message translates to:
  /// **'Звук будет проигрываться с обычной скоростью.'**
  String get playerNormalSpeed;

  /// No description provided for @playerDoubleSpeed.
  ///
  /// In ru, this message translates to:
  /// **'Звук будет проигрываться в два раза быстрее.'**
  String get playerDoubleSpeed;

  /// Told as the speed changes; the speed is in digits (1.5).
  ///
  /// In ru, this message translates to:
  /// **'Звук будет проигрываться со скоростью {speed}x.'**
  String playerSpeed(String speed);

  /// No description provided for @playerHoldForSpeeds.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте для более точного выбора скорости.'**
  String get playerHoldForSpeeds;

  /// No description provided for @playerControlPlay.
  ///
  /// In ru, this message translates to:
  /// **'Воспроизвести'**
  String get playerControlPlay;

  /// No description provided for @playerControlPause.
  ///
  /// In ru, this message translates to:
  /// **'Пауза'**
  String get playerControlPause;

  /// No description provided for @playerControlRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить попытку'**
  String get playerControlRetry;

  /// No description provided for @playerControlClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть плеер'**
  String get playerControlClose;

  /// No description provided for @playerControlPrevious.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущий'**
  String get playerControlPrevious;

  /// No description provided for @playerControlNext.
  ///
  /// In ru, this message translates to:
  /// **'Следующий'**
  String get playerControlNext;

  /// No description provided for @playerControlOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть то, что играет'**
  String get playerControlOpen;

  /// No description provided for @playerControlPosition.
  ///
  /// In ru, this message translates to:
  /// **'Позиция'**
  String get playerControlPosition;

  /// No description provided for @playerControlVolume.
  ///
  /// In ru, this message translates to:
  /// **'Громкость'**
  String get playerControlVolume;

  /// No description provided for @playerControlMute.
  ///
  /// In ru, this message translates to:
  /// **'Выключить звук'**
  String get playerControlMute;

  /// No description provided for @playerControlUnmute.
  ///
  /// In ru, this message translates to:
  /// **'Включить звук'**
  String get playerControlUnmute;

  /// No description provided for @playerControlRepeatOff.
  ///
  /// In ru, this message translates to:
  /// **'Повтор: выключен'**
  String get playerControlRepeatOff;

  /// No description provided for @playerControlRepeatAll.
  ///
  /// In ru, this message translates to:
  /// **'Повтор: все'**
  String get playerControlRepeatAll;

  /// No description provided for @playerControlRepeatOne.
  ///
  /// In ru, this message translates to:
  /// **'Повтор: один'**
  String get playerControlRepeatOne;

  /// No description provided for @playerControlOrder.
  ///
  /// In ru, this message translates to:
  /// **'Порядок'**
  String get playerControlOrder;

  /// No description provided for @playerControlReversed.
  ///
  /// In ru, this message translates to:
  /// **'Обратный порядок'**
  String get playerControlReversed;

  /// No description provided for @playerControlShuffled.
  ///
  /// In ru, this message translates to:
  /// **'Случайный порядок'**
  String get playerControlShuffled;

  /// No description provided for @playerControlSpeedSlider.
  ///
  /// In ru, this message translates to:
  /// **'Скорость'**
  String get playerControlSpeedSlider;

  /// No description provided for @playerControlSpeedButton.
  ///
  /// In ru, this message translates to:
  /// **'Скорость: {speed}x'**
  String playerControlSpeedButton(String speed);

  /// No description provided for @playerControlSpeedSlow.
  ///
  /// In ru, this message translates to:
  /// **'Медленно'**
  String get playerControlSpeedSlow;

  /// No description provided for @playerControlSpeedNormal.
  ///
  /// In ru, this message translates to:
  /// **'Обычная'**
  String get playerControlSpeedNormal;

  /// No description provided for @playerControlSpeedMedium.
  ///
  /// In ru, this message translates to:
  /// **'Средняя'**
  String get playerControlSpeedMedium;

  /// No description provided for @playerControlSpeedFast.
  ///
  /// In ru, this message translates to:
  /// **'Быстро'**
  String get playerControlSpeedFast;

  /// No description provided for @playerControlSpeedVeryFast.
  ///
  /// In ru, this message translates to:
  /// **'Очень быстро'**
  String get playerControlSpeedVeryFast;

  /// No description provided for @playerControlSpeedSuperFast.
  ///
  /// In ru, this message translates to:
  /// **'Сверхбыстро'**
  String get playerControlSpeedSuperFast;

  /// When what plays was sent, after its sender.
  ///
  /// In ru, this message translates to:
  /// **'в {time}'**
  String playerSentToday(String time);

  /// When what plays was sent, after its sender.
  ///
  /// In ru, this message translates to:
  /// **'вчера в {time}'**
  String playerSentYesterday(String time);

  /// When what plays was sent, after its sender.
  ///
  /// In ru, this message translates to:
  /// **'{day} {month} в {time}'**
  String playerSentOnDay(String day, String month, String time);

  /// When what plays was sent, after its sender.
  ///
  /// In ru, this message translates to:
  /// **'{day} {month} {year} в {time}'**
  String playerSentOnDate(String day, String month, String year, String time);

  /// No description provided for @fullPlayerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Музыка'**
  String get fullPlayerTitle;

  /// No description provided for @fullPlayerBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get fullPlayerBack;

  /// No description provided for @fullPlayerSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get fullPlayerSearch;

  /// No description provided for @fullPlayerSearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск'**
  String get fullPlayerSearchHint;

  /// No description provided for @fullPlayerClearSearch.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get fullPlayerClearSearch;

  /// No description provided for @fullPlayerNothingFound.
  ///
  /// In ru, this message translates to:
  /// **'Музыка не найдена'**
  String get fullPlayerNothingFound;

  /// No description provided for @fullPlayerListFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить ещё'**
  String get fullPlayerListFailed;

  /// No description provided for @fullPlayerRetryList.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get fullPlayerRetryList;

  /// No description provided for @fullPlayerMore.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get fullPlayerMore;

  /// No description provided for @fullPlayerForward.
  ///
  /// In ru, this message translates to:
  /// **'Переслать'**
  String get fullPlayerForward;

  /// No description provided for @fullPlayerShare.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get fullPlayerShare;

  /// No description provided for @fullPlayerSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить в музыку'**
  String get fullPlayerSave;

  /// No description provided for @fullPlayerShowInChat.
  ///
  /// In ru, this message translates to:
  /// **'Показать в чате'**
  String get fullPlayerShowInChat;

  /// No description provided for @fullPlayerCast.
  ///
  /// In ru, this message translates to:
  /// **'Воспроизвести на другом устройстве'**
  String get fullPlayerCast;

  /// No description provided for @fullPlayerShowCover.
  ///
  /// In ru, this message translates to:
  /// **'Показать обложку'**
  String get fullPlayerShowCover;

  /// No description provided for @fullPlayerCloseCover.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть обложку'**
  String get fullPlayerCloseCover;

  /// What was searched for.
  ///
  /// In ru, this message translates to:
  /// **'Нет музыки по запросу «{query}».'**
  String fullPlayerNothingFoundFor(String query);

  /// The device by name.
  ///
  /// In ru, this message translates to:
  /// **'Играет на {device}'**
  String fullPlayerCastingTo(String device);

  /// No description provided for @viewOnceVoiceHint.
  ///
  /// In ru, this message translates to:
  /// **'Это голосовое сообщение можно прослушать только один раз.'**
  String get viewOnceVoiceHint;

  /// No description provided for @viewOnceRoundHint.
  ///
  /// In ru, this message translates to:
  /// **'Это видеосообщение можно посмотреть только один раз.'**
  String get viewOnceRoundHint;

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение исчезнет, как только {name} его прослушает.'**
  String viewOnceSentVoiceHint(String name);

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Видеосообщение исчезнет, как только {name} его посмотрит.'**
  String viewOnceSentRoundHint(String name);

  /// No description provided for @viewOnceClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get viewOnceClose;

  /// No description provided for @viewOnceCloseAndDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить и закрыть'**
  String get viewOnceCloseAndDelete;

  /// No description provided for @viewOnceCloseVoiceTitle.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть голосовое сообщение'**
  String get viewOnceCloseVoiceTitle;

  /// No description provided for @viewOnceCloseVoiceText.
  ///
  /// In ru, this message translates to:
  /// **'Прекратить прослушивание и удалить сообщение?'**
  String get viewOnceCloseVoiceText;

  /// No description provided for @viewOnceCloseRoundTitle.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть видеосообщение'**
  String get viewOnceCloseRoundTitle;

  /// No description provided for @viewOnceCloseRoundText.
  ///
  /// In ru, this message translates to:
  /// **'Прекратить просмотр и удалить видеосообщение?'**
  String get viewOnceCloseRoundText;

  /// No description provided for @viewOnceGoOn.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get viewOnceGoOn;

  /// No description provided for @viewOnceDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get viewOnceDelete;

  /// No description provided for @viewOnceSoundOff.
  ///
  /// In ru, this message translates to:
  /// **'Сначала включите звук.'**
  String get viewOnceSoundOff;

  /// No description provided for @viewOnceScreenRecorded.
  ///
  /// In ru, this message translates to:
  /// **'Это сообщение нельзя воспроизвести во время записи экрана.'**
  String get viewOnceScreenRecorded;

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовое голосовое сообщение. Отправитель: {name}. Откройте его на телефоне.'**
  String viewOnceVoiceElsewhere(String name);

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовое видеосообщение. Отправитель: {name}. Откройте его на телефоне.'**
  String viewOnceRoundElsewhere(String name);

  /// No description provided for @spentPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Истёкшая фотография'**
  String get spentPhoto;

  /// No description provided for @spentVideo.
  ///
  /// In ru, this message translates to:
  /// **'Истёкшее видео'**
  String get spentVideo;

  /// No description provided for @spentVoice.
  ///
  /// In ru, this message translates to:
  /// **'Истёкшее голосовое сообщение'**
  String get spentVoice;

  /// No description provided for @spentRound.
  ///
  /// In ru, this message translates to:
  /// **'Истёкшее видеосообщение'**
  String get spentRound;

  /// No description provided for @soundRefusedCall.
  ///
  /// In ru, this message translates to:
  /// **'Во время звонка воспроизведение недоступно.'**
  String get soundRefusedCall;

  /// No description provided for @soundRefusedMicrophone.
  ///
  /// In ru, this message translates to:
  /// **'Во время записи воспроизведение недоступно.'**
  String get soundRefusedMicrophone;

  /// No description provided for @soundRefusedFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось начать воспроизведение. Попробуйте ещё раз.'**
  String get soundRefusedFailed;

  /// No description provided for @soundRefusedUnplayable.
  ///
  /// In ru, this message translates to:
  /// **'Этот файл нельзя воспроизвести.'**
  String get soundRefusedUnplayable;

  /// No description provided for @soundRefusedMissing.
  ///
  /// In ru, this message translates to:
  /// **'Эта запись больше недоступна.'**
  String get soundRefusedMissing;

  /// No description provided for @soundRefusedElsewhere.
  ///
  /// In ru, this message translates to:
  /// **'Откройте это сообщение на телефоне, чтобы воспроизвести его.'**
  String get soundRefusedElsewhere;

  /// No description provided for @recordRefusedMicrophone.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа к микрофону. Разрешите его в настройках.'**
  String get recordRefusedMicrophone;

  /// No description provided for @recordRefusedCamera.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа к камере и микрофону. Разрешите его в настройках.'**
  String get recordRefusedCamera;

  /// No description provided for @recordRefusedCall.
  ///
  /// In ru, this message translates to:
  /// **'Во время звонка запись недоступна.'**
  String get recordRefusedCall;

  /// No description provided for @recordRefusedTaken.
  ///
  /// In ru, this message translates to:
  /// **'Микрофон уже занят другой записью.'**
  String get recordRefusedTaken;

  /// No description provided for @recordRefusedFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось начать запись. Попробуйте ещё раз.'**
  String get recordRefusedFailed;

  /// No description provided for @soundPickerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Звук уведомлений'**
  String get soundPickerTitle;

  /// No description provided for @soundPickerBack.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get soundPickerBack;

  /// No description provided for @soundPickerClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get soundPickerClose;

  /// No description provided for @soundPickerSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get soundPickerSave;

  /// No description provided for @soundPickerCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get soundPickerCancel;

  /// No description provided for @soundPickerChoose.
  ///
  /// In ru, this message translates to:
  /// **'Выберите звук'**
  String get soundPickerChoose;

  /// No description provided for @soundPickerOwnTones.
  ///
  /// In ru, this message translates to:
  /// **'Ваши звуки'**
  String get soundPickerOwnTones;

  /// No description provided for @soundPickerAppTones.
  ///
  /// In ru, this message translates to:
  /// **'Звуки приложения'**
  String get soundPickerAppTones;

  /// No description provided for @soundPickerSystemTones.
  ///
  /// In ru, this message translates to:
  /// **'Системные звуки'**
  String get soundPickerSystemTones;

  /// No description provided for @soundPickerNone.
  ///
  /// In ru, this message translates to:
  /// **'Без звука'**
  String get soundPickerNone;

  /// No description provided for @soundPickerStandard.
  ///
  /// In ru, this message translates to:
  /// **'По умолчанию'**
  String get soundPickerStandard;

  /// No description provided for @soundPickerUpload.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить звук'**
  String get soundPickerUpload;

  /// No description provided for @soundPickerUploadHint.
  ///
  /// In ru, this message translates to:
  /// **'Удерживайте короткое голосовое сообщение или файл MP3 в чате и выберите «Сохранить для уведомлений». Звук появится здесь.'**
  String get soundPickerUploadHint;

  /// No description provided for @soundPickerSaveHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите правой кнопкой на короткое голосовое сообщение или файл MP3 в чате и выберите «Сохранить для уведомлений». Звук появится здесь.'**
  String get soundPickerSaveHint;

  /// No description provided for @soundPickerVolume.
  ///
  /// In ru, this message translates to:
  /// **'Громкость'**
  String get soundPickerVolume;

  /// No description provided for @soundPickerListFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить ваши звуки'**
  String get soundPickerListFailed;

  /// No description provided for @soundPickerRetryList.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get soundPickerRetryList;

  /// No description provided for @soundPickerDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get soundPickerDelete;

  /// No description provided for @soundPickerShare.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get soundPickerShare;

  /// No description provided for @soundPickerWrongType.
  ///
  /// In ru, this message translates to:
  /// **'Этот файл не подходит. Выберите файл MP3.'**
  String get soundPickerWrongType;

  /// No description provided for @soundPickerAddFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось добавить звук. Попробуйте ещё раз.'**
  String get soundPickerAddFailed;

  /// No description provided for @soundPickerRemoveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось удалить звук. Попробуйте ещё раз.'**
  String get soundPickerRemoveFailed;

  /// No description provided for @soundPickerSaved.
  ///
  /// In ru, this message translates to:
  /// **'Звук добавлен'**
  String get soundPickerSaved;

  /// No description provided for @soundPickerSavedHint.
  ///
  /// In ru, this message translates to:
  /// **'Его можно выбрать в настройках уведомлений.'**
  String get soundPickerSavedHint;

  /// No description provided for @soundPickerSelected.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано: {count}'**
  String soundPickerSelected(int count);

  /// No description provided for @soundPickerDeleteOneTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить звук'**
  String get soundPickerDeleteOneTitle;

  /// No description provided for @soundPickerDeleteTitle.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Удалить {count} звук} few{Удалить {count} звука} many{Удалить {count} звуков} other{Удалить {count} звука}}'**
  String soundPickerDeleteTitle(int count);

  /// No description provided for @soundPickerDeleteText.
  ///
  /// In ru, this message translates to:
  /// **'Удалить звук «{name}»?'**
  String soundPickerDeleteText(String name);

  /// No description provided for @soundPickerDeleteTexts.
  ///
  /// In ru, this message translates to:
  /// **'Удалить эти звуки уведомлений?'**
  String get soundPickerDeleteTexts;

  /// No description provided for @soundPickerTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Файл слишком большой. Он должен быть меньше {kilobytes} КБ.'**
  String soundPickerTooLarge(int kilobytes);

  /// No description provided for @soundPickerTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Звук слишком длинный. Он должен быть короче {seconds} секунд.'**
  String soundPickerTooLong(int seconds);

  /// No description provided for @soundPickerTooMany.
  ///
  /// In ru, this message translates to:
  /// **'У вас уже {count} звуков. Сначала удалите один.'**
  String soundPickerTooMany(int count);

  /// Heading in the lab's server panel: what the server can push into the open chat.
  ///
  /// In ru, this message translates to:
  /// **'Сервер меняет этот чат'**
  String get labServerPushes;

  /// In the lab's server panel: the server gives the user these rights in the open chat.
  ///
  /// In ru, this message translates to:
  /// **'{rights, select, member{Разрешить мне здесь всё} readOnly{Оставить мне только чтение} banned{Запретить мне медиа и стикеры} slowMode{Включить медленный режим} other{}}'**
  String labServerRights(String rights);

  /// In the lab's server panel: the server takes the user out of the open group or channel.
  ///
  /// In ru, this message translates to:
  /// **'Исключить меня из этого чата'**
  String get labServerRemove;

  /// Android's notification channel of what plays, in the system's settings.
  ///
  /// In ru, this message translates to:
  /// **'Воспроизведение'**
  String get nowPlayingChannel;

  /// A button of the system entry of what plays: ends it.
  ///
  /// In ru, this message translates to:
  /// **'Остановить'**
  String get nowPlayingStop;

  /// A button of the system entry of what plays: skips some seconds back.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get nowPlayingBack;

  /// A button of the system entry of what plays: skips some seconds on.
  ///
  /// In ru, this message translates to:
  /// **'Вперёд'**
  String get nowPlayingForward;

  /// A button of the system entry of what plays: what repeats.
  ///
  /// In ru, this message translates to:
  /// **'Повтор'**
  String get nowPlayingRepeat;

  /// No description provided for @veiledPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Исчезающая фотография'**
  String get veiledPhoto;

  /// No description provided for @veiledVideo.
  ///
  /// In ru, this message translates to:
  /// **'Исчезающее видео'**
  String get veiledVideo;

  /// No description provided for @veiledVoice.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовое голосовое сообщение'**
  String get veiledVoice;

  /// No description provided for @veiledRound.
  ///
  /// In ru, this message translates to:
  /// **'Одноразовое видеосообщение'**
  String get veiledRound;

  /// How many seconds a photo or a video stays once opened, over its picture.
  ///
  /// In ru, this message translates to:
  /// **'{seconds} с'**
  String veiledSeconds(int seconds);

  /// No description provided for @viewOncePhotoHint.
  ///
  /// In ru, this message translates to:
  /// **'Эту фотографию можно посмотреть только один раз.'**
  String get viewOncePhotoHint;

  /// No description provided for @viewOnceVideoHint.
  ///
  /// In ru, this message translates to:
  /// **'Это видео можно посмотреть только один раз.'**
  String get viewOnceVideoHint;

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Фотография исчезнет, как только {name} её посмотрит.'**
  String viewOnceSentPhotoHint(String name);

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Видео исчезнет, как только {name} его посмотрит.'**
  String viewOnceSentVideoHint(String name);

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Исчезающая фотография. Отправитель: {name}. Откройте её на телефоне.'**
  String viewOncePhotoElsewhere(String name);

  /// A person by name.
  ///
  /// In ru, this message translates to:
  /// **'Исчезающее видео. Отправитель: {name}. Откройте его на телефоне.'**
  String viewOnceVideoElsewhere(String name);

  /// No description provided for @attachTimerAbout.
  ///
  /// In ru, this message translates to:
  /// **'Выберите, через какое время после открытия медиафайл исчезнет.'**
  String get attachTimerAbout;

  /// No description provided for @attachTimerOnce.
  ///
  /// In ru, this message translates to:
  /// **'Один просмотр'**
  String get attachTimerOnce;

  /// How many seconds.
  ///
  /// In ru, this message translates to:
  /// **'{seconds, plural, one{{seconds} секунда} few{{seconds} секунды} many{{seconds} секунд} other{{seconds} секунды}}'**
  String attachTimerSeconds(int seconds);

  /// No description provided for @attachTimerNever.
  ///
  /// In ru, this message translates to:
  /// **'Не удалять'**
  String get attachTimerNever;

  /// No description provided for @attachTimerCustom.
  ///
  /// In ru, this message translates to:
  /// **'Своё время…'**
  String get attachTimerCustom;

  /// No description provided for @attachTimerCustomSeconds.
  ///
  /// In ru, this message translates to:
  /// **'Своё время ({seconds} с)'**
  String attachTimerCustomSeconds(int seconds);

  /// No description provided for @attachTimerPhotoOnce.
  ///
  /// In ru, this message translates to:
  /// **'Фотография исчезнет после просмотра.'**
  String get attachTimerPhotoOnce;

  /// No description provided for @attachTimerVideoOnce.
  ///
  /// In ru, this message translates to:
  /// **'Видео исчезнет после просмотра.'**
  String get attachTimerVideoOnce;

  /// How many seconds.
  ///
  /// In ru, this message translates to:
  /// **'{seconds, plural, one{Фотография исчезнет через {seconds} секунду после открытия.} few{Фотография исчезнет через {seconds} секунды после открытия.} many{Фотография исчезнет через {seconds} секунд после открытия.} other{Фотография исчезнет через {seconds} секунды после открытия.}}'**
  String attachTimerPhotoSeconds(int seconds);

  /// How many seconds.
  ///
  /// In ru, this message translates to:
  /// **'{seconds, plural, one{Видео исчезнет через {seconds} секунду после открытия.} few{Видео исчезнет через {seconds} секунды после открытия.} many{Видео исчезнет через {seconds} секунд после открытия.} other{Видео исчезнет через {seconds} секунды после открытия.}}'**
  String attachTimerVideoSeconds(int seconds);

  /// No description provided for @attachTimerPhotoKept.
  ///
  /// In ru, this message translates to:
  /// **'Фотография не будет удалена.'**
  String get attachTimerPhotoKept;

  /// No description provided for @attachTimerVideoKept.
  ///
  /// In ru, this message translates to:
  /// **'Видео не будет удалено.'**
  String get attachTimerVideoKept;

  /// No description provided for @settingsSpeechSection.
  ///
  /// In ru, this message translates to:
  /// **'Речь'**
  String get settingsSpeechSection;

  /// No description provided for @settingsSpeechDetail.
  ///
  /// In ru, this message translates to:
  /// **'Языки, загрузки и конфиденциальность'**
  String get settingsSpeechDetail;

  /// Over the whole of the settings.
  ///
  /// In ru, this message translates to:
  /// **'Речь в текст'**
  String get speechTitle;

  /// Opens the text about privacy.
  ///
  /// In ru, this message translates to:
  /// **'Подробнее'**
  String get speechLearnMore;

  /// What becomes of speech, where none of it leaves the device.
  ///
  /// In ru, this message translates to:
  /// **'Речь остаётся на этом устройстве'**
  String get speechPrivateTitle;

  /// The same in a few more words.
  ///
  /// In ru, this message translates to:
  /// **'Слова записываются здесь и никуда не отправляются.'**
  String get speechPrivateText;

  /// What becomes of speech, where a server may hear recordings.
  ///
  /// In ru, this message translates to:
  /// **'Записи может слушать сервер'**
  String get speechServerTitle;

  /// The same in a few more words.
  ///
  /// In ru, this message translates to:
  /// **'Это зависит от выбора ниже.'**
  String get speechServerText;

  /// The switch of writing a recording down while it is made.
  ///
  /// In ru, this message translates to:
  /// **'Текст во время записи'**
  String get speechLiveText;

  /// What liveText does.
  ///
  /// In ru, this message translates to:
  /// **'Слова появляются, пока вы говорите. Их можно отправить вместо записи.'**
  String get speechLiveTextHint;

  /// Over the languages.
  ///
  /// In ru, this message translates to:
  /// **'Языки'**
  String get speechLanguagesTitle;

  /// Under the languages.
  ///
  /// In ru, this message translates to:
  /// **'У некоторых языков общий файл: они загружаются и удаляются вместе.'**
  String get speechLanguagesHint;

  /// The choice of no language: it is told from the sound.
  ///
  /// In ru, this message translates to:
  /// **'Определять автоматически'**
  String get speechDetectLanguage;

  /// What detectLanguage does.
  ///
  /// In ru, this message translates to:
  /// **'Коснитесь языка, чтобы использовать только выбранные.'**
  String get speechDetectLanguageHint;

  /// The model of a language was asked for and nothing of it is here.
  ///
  /// In ru, this message translates to:
  /// **'Ожидание…'**
  String get speechWaiting;

  /// It has arrived and is made ready.
  ///
  /// In ru, this message translates to:
  /// **'Подготовка…'**
  String get speechUnpacking;

  /// It is here.
  ///
  /// In ru, this message translates to:
  /// **'На устройстве'**
  String get speechReady;

  /// Fetches it.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить'**
  String get speechDownload;

  /// Stops fetching it for now.
  ///
  /// In ru, this message translates to:
  /// **'Приостановить'**
  String get speechPause;

  /// Goes on fetching it.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get speechResume;

  /// Fetches the newer one.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get speechUpdate;

  /// Tries again what did not arrive.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get speechRetry;

  /// Opens what else can be done with a language.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get speechMore;

  /// Over the ways a language can be written.
  ///
  /// In ru, this message translates to:
  /// **'Как записывать'**
  String get speechVariants;

  /// There is no list of languages yet.
  ///
  /// In ru, this message translates to:
  /// **'Поиск языков…'**
  String get speechLooking;

  /// The list did not arrive.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить список языков'**
  String get speechListFailed;

  /// Speech cannot be written down here.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство не умеет переводить речь в текст.'**
  String get speechUnavailable;

  /// Deletes a language.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get speechDelete;

  /// Deletes every language.
  ///
  /// In ru, this message translates to:
  /// **'Удалить все языки'**
  String get speechDeleteAll;

  /// Asks whether to.
  ///
  /// In ru, this message translates to:
  /// **'Удалить все языки?'**
  String get speechDeleteAllTitle;

  /// Leaves it as it is.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get speechCancel;

  /// Over the choice between the device and a server.
  ///
  /// In ru, this message translates to:
  /// **'Текст голосовых сообщений'**
  String get speechPlaceTitle;

  /// Recordings are heard on the device.
  ///
  /// In ru, this message translates to:
  /// **'На этом устройстве'**
  String get speechOnDevice;

  /// They are heard by a server.
  ///
  /// In ru, this message translates to:
  /// **'На сервере'**
  String get speechOnServer;

  /// Under that choice.
  ///
  /// In ru, this message translates to:
  /// **'Записи из секретных чатов для этого на сервер не отправляются.'**
  String get speechPlaceHint;

  /// Over the text about privacy, where nothing leaves the device.
  ///
  /// In ru, this message translates to:
  /// **'Ваш голос остаётся у вас'**
  String get speechPrivacyTitle;

  /// The same where a server may hear recordings.
  ///
  /// In ru, this message translates to:
  /// **'Куда попадает ваш голос'**
  String get speechPrivacyServerTitle;

  /// Closes that text.
  ///
  /// In ru, this message translates to:
  /// **'Понятно'**
  String get speechPrivacyDone;

  /// Speech is written down here.
  ///
  /// In ru, this message translates to:
  /// **'Распознаётся на устройстве'**
  String get speechPointDeviceTitle;

  /// The same in full.
  ///
  /// In ru, this message translates to:
  /// **'Устройство само слушает и записывает слова. Ни звук, ни текст для этого никуда не отправляются.'**
  String get speechPointDeviceText;

  /// A server may hear recordings.
  ///
  /// In ru, this message translates to:
  /// **'Записи может слушать сервер'**
  String get speechPointServerTitle;

  /// The same in full.
  ///
  /// In ru, this message translates to:
  /// **'Если выбран сервер или устройство не справляется, голосовое сообщение отправляется на сервер, чтобы получить текст. Секретных чатов это не касается.'**
  String get speechPointServerText;

  /// The models come from Hugging Face.
  ///
  /// In ru, this message translates to:
  /// **'Языки загружаются с Hugging Face'**
  String get speechPointPublicModelsTitle;

  /// The same in full.
  ///
  /// In ru, this message translates to:
  /// **'Язык — это файл из открытой библиотеки этого сайта. Сайт видит ваш сетевой адрес и то, какой файл вы загружаете, но не то, что вы говорите.'**
  String get speechPointPublicModelsText;

  /// The models come from the app's own server.
  ///
  /// In ru, this message translates to:
  /// **'Языки загружаются с нашего сервера'**
  String get speechPointHostModelsTitle;

  /// The same in full.
  ///
  /// In ru, this message translates to:
  /// **'Сервер видит ваш сетевой адрес и то, какой язык вы загружаете, но не то, что вы говорите.'**
  String get speechPointHostModelsText;

  /// The user decides what is kept.
  ///
  /// In ru, this message translates to:
  /// **'Только нужное'**
  String get speechPointChoiceTitle;

  /// The same in full.
  ///
  /// In ru, this message translates to:
  /// **'Языки хранятся, пока вы их не удалите, и любой можно загрузить снова.'**
  String get speechPointChoiceText;

  /// A model being fetched; both sizes are formatted.
  ///
  /// In ru, this message translates to:
  /// **'{received} из {total}'**
  String speechDownloading(String received, String total);

  /// No description provided for @speechPaused.
  ///
  /// In ru, this message translates to:
  /// **'Пауза, {received} из {total}'**
  String speechPaused(String received, String total);

  /// No description provided for @speechOutdated.
  ///
  /// In ru, this message translates to:
  /// **'Есть обновление, {size}'**
  String speechOutdated(String size);

  /// No description provided for @speechFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не загрузилось, {size}'**
  String speechFailed(String size);

  /// Spoken when a model has arrived.
  ///
  /// In ru, this message translates to:
  /// **'Язык готов: {language}'**
  String speechLanguageReady(String language);

  /// No description provided for @speechDeleteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить {language}?'**
  String speechDeleteTitle(String language);

  /// No description provided for @speechDeleteText.
  ///
  /// In ru, this message translates to:
  /// **'Его можно загрузить снова в любое время.'**
  String get speechDeleteText;

  /// What goes along with a deleted language; others is a list already.
  ///
  /// In ru, this message translates to:
  /// **'У нескольких языков один файл. Вместе с этим будут удалены: {others}.'**
  String speechDeleteTextOthers(String others);

  /// No description provided for @speechDeleteAllText.
  ///
  /// In ru, this message translates to:
  /// **'Будут удалены: {languages}.'**
  String speechDeleteAllText(String languages);

  /// A list of languages, and how many more there are.
  ///
  /// In ru, this message translates to:
  /// **'{names} и ещё {more}'**
  String speechNamesMore(String names, int more);

  /// A way to write a language, by its tag with _ for -; empty for one without a name here.
  ///
  /// In ru, this message translates to:
  /// **'{tag, select, no_Bokmal{букмол} no_Nynorsk{нюнорск} sr{кириллица} sr_Latn{латиница} hi_Deva{деванагари} mr_Deva{деванагари} zh_Hans{упрощённое письмо} zh_Hant{традиционное письмо} ja_Hira{хирагана} ja_Kana{катакана} ar{литературный} ar_EG{египетский} ar_Levantine{левантийский} ar_Gulf{диалект Залива} ar_IQ{иракский} ar_MA{марокканский} ar_DZ{алжирский} ar_TN{тунисский} ar_LY{ливийский} ar_SD{суданский} ar_YE{йеменский} ar_MR{мавританский} ku_Kurmanji{курманджи} ku_Sorani{сорани} uz_Latn{латиница} uz_Latin_Russian{латиница, русские слова кириллицей} uz_Cyrl{кириллица} other{}}'**
  String speechVariantName(String tag);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
