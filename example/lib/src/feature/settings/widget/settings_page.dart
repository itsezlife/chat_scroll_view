import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatEmojiPolicy,
        ChatEmojiPolicy$Desktop,
        ChatScrollTheme,
        ChatListSwipePolicy,
        ChatMessageThemeData,
        ChatSwipeAction,
        ChatSwipeCommit,
        ChatSwipeForm,
        ChatSwipeOffer,
        MessageRunLayout;
import 'package:chat_scroll_view_example/src/common/l10n/app_language.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/common/widget/glass_header.dart';
import 'package:chat_scroll_view_example/src/feature/account/data/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/diagnostics_page.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/notes_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/demo_wallpaper.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListSwipePreview;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show NotificationPolicy, RichClipboard;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' show Icons, Material, MaterialType;
import 'package:flutter/widgets.dart';

/// The demo's settings: how messages look, the demos that have no place in
/// a chat, and the app's data and diagnostics.
///
/// Every value is one of the app's [StoredSetting]s: a change shows at once,
/// here and in every chat, and is kept across launches.
///
/// The chat list's swipe action is picked from a menu under a row held
/// aside over the action's fill, glyph and words; "Change folder" is listed
/// only with [folders]. On desktop the swipe is a quick action that is off
/// until switched on; where rows do not swipe (the web without touch or at
/// a wide width) the section is not shown.
class SettingsPage extends StatefulWidget {
  /// The settings over the stores.
  const SettingsPage({
    required this.largeEmoji,
    required this.largeEmojiDesktopLimit,
    required this.messageCorners,
    required this.clipboard,
    this.journal,
    this.clearMessageCache,
    this.lastSeen,
    this.swipeAction,
    this.language,
    this.folders = false,
    this.foldersPage,
    this.contactsPage,
    this.notificationSettings,
    this.notificationAccess,
    this.notificationPolicy,
    super.key,
  });

  /// The notification settings; no notification sections when null.
  final NotificationSettingsStore? notificationSettings;

  /// The notification permission, for its row; none when null.
  final NotificationAccessPort? notificationAccess;

  /// Which notification rows apply; the platform's when null.
  final NotificationPolicy? notificationPolicy;

  /// Makes the folders' page; no row when null.
  final Route<void> Function()? foldersPage;

  /// Makes the contacts' page; no row when null.
  final Route<void> Function()? contactsPage;

  /// Key of the folders row.
  static const ValueKey<String> foldersKey = ValueKey<String>(
    'settings-folders',
  );

  /// Key of the contacts row.
  static const ValueKey<String> contactsKey = ValueKey<String>(
    'settings-contacts',
  );

  /// The chat list's swipe action; no section when null.
  final StoredSetting<ChatSwipeAction?>? swipeAction;

  /// Whether the account has folders: "Change folder" is offered, and is
  /// the default.
  final bool folders;

  /// Key of the chat list swipe action's row, which opens its menu.
  static const ValueKey<String> swipeActionKey = ValueKey<String>(
    'settings-swipe-action',
  );

  /// Key of the desktop quick action's switch row.
  static const ValueKey<String> quickActionKey = ValueKey<String>(
    'settings-quick-action',
  );

  /// Key of the swipe action's preview.
  static const ValueKey<String> swipePreviewKey = ValueKey<String>(
    'settings-swipe-preview',
  );

  /// Key of the "Last seen & online" choice of [privacy].
  static ValueKey<String> lastSeenKey(LastSeenPrivacy privacy) =>
      SettingsChoiceRow.chipKey(privacy);

  /// The app's language; no section when null.
  final StoredSetting<AppLanguage>? language;

  /// Key of the language choice of [language].
  static ValueKey<String> languageKey(AppLanguage language) =>
      SettingsChoiceRow.chipKey(language);

  /// Who sees the user's last seen time and online status; no row when
  /// null.
  final StoredSetting<LastSeenPrivacy>? lastSeen;

  /// Key of the back button.
  static const ValueKey<String> backKey = ValueKey<String>('settings-back');

  /// Key of the message corners slider.
  static const ValueKey<String> cornersKey = ValueKey<String>(
    'settings-message-corners',
  );

  /// Key of the corners preview.
  static const ValueKey<String> previewKey = ValueKey<String>(
    'settings-corners-preview',
  );

  /// Key of the large emoji switch row.
  static const ValueKey<String> largeEmojiKey = ValueKey<String>(
    'settings-large-emoji',
  );

  /// Key of the notes row.
  static const ValueKey<String> notesKey = ValueKey<String>('settings-notes');

  /// Key of the logs row.
  static const ValueKey<String> logsKey = ValueKey<String>('settings-logs');

  /// Key of the clear message cache row.
  static const ValueKey<String> clearMessageCacheKey = ValueKey<String>(
    'settings-clear-message-cache',
  );

  /// Whether an emoji-only message is enlarged.
  final StoredSetting<bool> largeEmoji;

  /// How many regular emoji a message may hold and still be enlarged on
  /// desktop.
  final StoredSetting<int> largeEmojiDesktopLimit;

  /// How round the bubbles' corners are.
  final StoredSetting<int> messageCorners;

  /// The clipboard of the notes field.
  final RichClipboard clipboard;

  /// The diagnostics journal the logs row opens; no row when null.
  final DiagnosticsJournal? journal;

  /// Drops the device's copy of the chats' messages; no row when null.
  final Future<void> Function()? clearMessageCache;

  /// The page as a route that slides in, as a chat does.
  static Route<void> route({
    required StoredSetting<bool> largeEmoji,
    required StoredSetting<int> largeEmojiDesktopLimit,
    required StoredSetting<int> messageCorners,
    required RichClipboard clipboard,
    DiagnosticsJournal? journal,
    Future<void> Function()? clearMessageCache,
    StoredSetting<LastSeenPrivacy>? lastSeen,
    StoredSetting<ChatSwipeAction?>? swipeAction,
    StoredSetting<AppLanguage>? language,
    bool folders = false,
    Route<void> Function()? foldersPage,
    Route<void> Function()? contactsPage,
    NotificationSettingsStore? notificationSettings,
    NotificationAccessPort? notificationAccess,
  }) => AppPageRoute<void>(
    settings: const RouteSettings(name: 'settings'),
    builder: (context) => SettingsPage(
      largeEmoji: largeEmoji,
      largeEmojiDesktopLimit: largeEmojiDesktopLimit,
      messageCorners: messageCorners,
      clipboard: clipboard,
      journal: journal,
      clearMessageCache: clearMessageCache,
      lastSeen: lastSeen,
      swipeAction: swipeAction,
      language: language,
      folders: folders,
      foldersPage: foldersPage,
      contactsPage: contactsPage,
      notificationSettings: notificationSettings,
      notificationAccess: notificationAccess,
    ),
  );

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

/// Where the cache's clear stands, for its row's second line.
enum _CacheClear { idle, clearing, cleared }

class _SettingsPageState extends State<SettingsPage> {
  _CacheClear _cacheClear = _CacheClear.idle;

  // One clear at a time.
  Future<void> _clearCache(Future<void> Function() clear) async {
    if (_cacheClear == _CacheClear.clearing) return;
    setState(() => _cacheClear = _CacheClear.clearing);
    try {
      await clear();
    } finally {
      if (mounted) setState(() => _cacheClear = _CacheClear.cleared);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final top =
        MediaQuery.viewPaddingOf(context).top + GlassHeaderMetrics.barHeight;
    // The switches and the slider are Material's, which ink on a Material:
    // a transparent one, under the chrome text root.
    return Material(
      type: MaterialType.transparency,
      child: ChromeTextRoot(
        child: ColoredBox(
          color: palette.surfaceDim,
          child: Stack(
            children: [
              Positioned.fill(
                child: ListView(
                  padding: EdgeInsets.only(
                    top: top + 8,
                    bottom: MediaQuery.viewPaddingOf(context).bottom + 16,
                  ),
                  children: [
                    _messagesSection(),
                    if (widget.swipeAction case final setting?)
                      ?_chatListSection(context, setting),
                    ?_foldersSection(),
                    if (widget.lastSeen case final lastSeen?)
                      _privacySection(lastSeen),
                    if (widget.notificationSettings case final store?)
                      NotificationSettingsSections(
                        store: store,
                        policy:
                            widget.notificationPolicy ??
                            AppPlatformPolicy.current().notificationPolicy,
                        access: widget.notificationAccess,
                      ),
                    if (widget.language case final language?)
                      _languageSection(language),
                    _demosSection(),
                    if (widget.journal != null ||
                        widget.clearMessageCache != null)
                      _dataSection(),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: GlassHeaderBar(
                  leading: GlassHeaderButton.back(
                    key: SettingsPage.backKey,
                    onPressed: () => unawaited(AppNavigator.back(context)),
                  ),
                  title: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      context.l10n.pageSettings,
                      style: SettingsTokens.titleOf(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messagesSection() => SettingsSection(
    title: context.l10n.settingsMessagesSection,
    footer: context.l10n.settingsMessagesHint,
    rows: [
      ValueListenableBuilder<int>(
        valueListenable: widget.messageCorners.value,
        builder: (context, corners, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CornersPreview(
              key: SettingsPage.previewKey,
              radius: corners.toDouble(),
            ),
            SettingsRow(title: context.l10n.settingsCorners),
            SettingsSliderRow(
              key: SettingsPage.cornersKey,
              value: corners.toDouble(),
              min: MessageSettings.minCorners.toDouble(),
              max: MessageSettings.maxCorners.toDouble(),
              semanticLabel: context.l10n.settingsCorners,
              onChanged: (value) =>
                  unawaited(widget.messageCorners.set(value.round())),
            ),
          ],
        ),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: widget.largeEmoji.value,
        builder: (context, enabled, _) => SettingsSwitchRow(
          key: SettingsPage.largeEmojiKey,
          title: context.l10n.settingsLargeEmoji,
          value: enabled,
          onChanged: (value) => unawaited(widget.largeEmoji.set(value)),
        ),
      ),
      // Only the desktop family (and the web) caps how many regular emoji
      // are enlarged; elsewhere a cap would be a control that does nothing.
      if (ChatEmojiPolicy.forPlatform() case ChatEmojiPolicy$Desktop())
        ValueListenableBuilder<int>(
          valueListenable: widget.largeEmojiDesktopLimit.value,
          builder: (context, limit, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsRow(
                title: context.l10n.settingsEnlargeUpTo,
                detail: context.l10n.settingsEnlargeUpToDetail,
              ),
              SettingsChoiceRow<int>(
                choices: MessageSettings.largeEmojiDesktopLimitChoices,
                selected: limit,
                labelOf: (choice) => '$choice',
                onSelected: (choice) =>
                    unawaited(widget.largeEmojiDesktopLimit.set(choice)),
              ),
            ],
          ),
        ),
    ],
  );

  // The chat list's one swipe action, with a preview; none where rows do
  // not swipe.
  Widget? _chatListSection(
    BuildContext context,
    StoredSetting<ChatSwipeAction?> setting,
  ) {
    final policy = ChatListSwipePolicy.forPlatform(
      defaultTargetPlatform,
      web: kIsWeb,
      compact: ChromeWidthClass.of(context).isCompact,
      touch: ChromeInputClass.of(context).isTouch,
    );
    if (!policy.swipes) return null;
    return ValueListenableBuilder<ChatSwipeAction?>(
      valueListenable: setting.value,
      builder: (context, chosen, _) {
        final action = chosen ?? policy.defaultAction(filters: widget.folders);
        final on = action != ChatSwipeAction.none;
        return SettingsSection(
          title: context.l10n.settingsChatListSection,
          footer: policy.offByDefault
              ? context.l10n.settingsQuickActionHint
              : null,
          rows: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                key: SettingsPage.swipePreviewKey,
                height: 72,
                child: ExcludeSemantics(
                  child: ChatListSwipePreview(
                    offer: _offerOf(action),
                    policy: policy,
                    child: const _PreviewRow(),
                  ),
                ),
              ),
            ),
            if (policy.offByDefault)
              SettingsSwitchRow(
                key: SettingsPage.quickActionKey,
                title: context.l10n.settingsQuickAction,
                value: on,
                onChanged: (value) => unawaited(
                  setting.set(
                    value ? ChatSwipeAction.archive : ChatSwipeAction.none,
                  ),
                ),
              ),
            if (on || !policy.offByDefault)
              _swipeActionRow(context, setting, action, policy),
          ],
        );
      },
    );
  }

  // The row naming the action, opening the menu of the actions to choose.
  Widget _swipeActionRow(
    BuildContext context,
    StoredSetting<ChatSwipeAction?> setting,
    ChatSwipeAction action,
    ChatListSwipePolicy policy,
  ) {
    final choices = [
      ChatSwipeAction.pin,
      ChatSwipeAction.read,
      ChatSwipeAction.archive,
      ChatSwipeAction.mute,
      ChatSwipeAction.delete,
      if (widget.folders) ChatSwipeAction.changeFolder,
    ];
    final palette = ChromeThemeScope.paletteOf(context);
    return ChromeMenuAnchor(
      look: const GlassMenuLook(),
      entries: () => [
        for (final choice in choices)
          ChromeMenuEntry.action(
            id: choice.name,
            icon: ChromeIcon(_glyphOf(choice)),
            label: _labelOf(context, choice),
            checked: choice == action,
            onSelected: () => unawaited(setting.set(choice)),
          ),
      ],
      child: ChromeMenuTrigger(
        child: Builder(
          builder: (context) => SettingsRow(
            key: SettingsPage.swipeActionKey,
            title: policy.offByDefault
                ? context.l10n.settingsQuickActionOnSwipe
                : context.l10n.settingsSwipeLeft,
            trailing: Text(
              _labelOf(context, action),
              style: ChromeTypography.of(
                context,
              ).copyWith(fontSize: 15, color: palette.accent),
            ),
            onTap: () => unawaited(ChromeMenuAnchor.of(context).open()),
          ),
        ),
      ),
    );
  }

  // What a row offers for [action], as the preview draws it: change folder
  // without folders reads as archive; with them the row pages, not swipes.
  ChatSwipeOffer? _offerOf(ChatSwipeAction action) =>
      switch (action.resolvedFor(filters: widget.folders)) {
        ChatSwipeAction.none || ChatSwipeAction.changeFolder => null,
        ChatSwipeAction.archive => const ChatSwipeOffer(
          ChatSwipeForm.archive,
          ChatSwipeCommit.flyOut,
        ),
        ChatSwipeAction.pin => const ChatSwipeOffer(
          ChatSwipeForm.pin,
          ChatSwipeCommit.springBack,
        ),
        ChatSwipeAction.read => const ChatSwipeOffer(
          ChatSwipeForm.read,
          ChatSwipeCommit.springBack,
        ),
        ChatSwipeAction.mute => const ChatSwipeOffer(
          ChatSwipeForm.mute,
          ChatSwipeCommit.springBack,
        ),
        ChatSwipeAction.delete => const ChatSwipeOffer(
          ChatSwipeForm.delete,
          ChatSwipeCommit.springBack,
        ),
      };

  static ChromeIconId _glyphOf(ChatSwipeAction action) => switch (action) {
    ChatSwipeAction.archive => ChromeIconId.archive,
    ChatSwipeAction.pin => ChromeIconId.pin,
    ChatSwipeAction.read => ChromeIconId.markRead,
    ChatSwipeAction.mute => ChromeIconId.mute,
    ChatSwipeAction.delete => ChromeIconId.delete,
    ChatSwipeAction.changeFolder => ChromeIconId.folder,
    ChatSwipeAction.none => ChromeIconId.close,
  };

  static String _labelOf(BuildContext context, ChatSwipeAction action) {
    final strings = ChromeStringsScope.chatListOf(context).swipe;
    return switch (action) {
      ChatSwipeAction.archive => strings.archive,
      ChatSwipeAction.pin => strings.pin,
      ChatSwipeAction.read => strings.read,
      ChatSwipeAction.mute => strings.mute,
      ChatSwipeAction.delete => strings.delete,
      ChatSwipeAction.changeFolder => context.l10n.settingsSwipeChangeFolder,
      ChatSwipeAction.none => context.l10n.settingsSwipeOff,
    };
  }

  // The chat list's folders and the contacts their kinds read; none
  // without either page.
  Widget? _foldersSection() {
    final folders = widget.foldersPage;
    final contacts = widget.contactsPage;
    if (folders == null && contacts == null) return null;
    return SettingsSection(
      title: context.l10n.pageFolders,
      footer: context.l10n.settingsFoldersHint,
      rows: [
        if (folders != null)
          SettingsRow(
            key: SettingsPage.foldersKey,
            title: context.l10n.settingsChatFolders,
            onTap: () => unawaited(AppNavigator.push(context, folders())),
          ),
        if (contacts != null)
          SettingsRow(
            key: SettingsPage.contactsKey,
            title: context.l10n.pageContacts,
            onTap: () => unawaited(AppNavigator.push(context, contacts())),
          ),
      ],
    );
  }

  Widget _privacySection(StoredSetting<LastSeenPrivacy> setting) =>
      SettingsSection(
        title: context.l10n.settingsPrivacySection,
        footer: context.l10n.settingsPrivacyHint,
        rows: [
          ValueListenableBuilder<LastSeenPrivacy>(
            valueListenable: setting.value,
            builder: (context, privacy, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsRow(
                  title: context.l10n.presenceLastSeenPrivacyTitle,
                  detail: context.l10n.settingsLastSeenDetail,
                ),
                SettingsChoiceRow<LastSeenPrivacy>(
                  choices: LastSeenPrivacy.values,
                  selected: privacy,
                  labelOf: (choice) => switch (choice) {
                    LastSeenPrivacy.everybody =>
                      context.l10n.presenceLastSeenEverybody,
                    LastSeenPrivacy.nobody =>
                      context.l10n.presenceLastSeenNobody,
                  },
                  onSelected: (choice) => unawaited(setting.set(choice)),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _languageSection(StoredSetting<AppLanguage> setting) =>
      SettingsSection(
        title: context.l10n.settingsLanguageSection,
        rows: [
          ValueListenableBuilder<AppLanguage>(
            valueListenable: setting.value,
            builder: (context, language, _) => SettingsChoiceRow<AppLanguage>(
              choices: AppLanguage.values,
              selected: language,
              labelOf: (choice) => choice.label(context.l10n),
              onSelected: (choice) => unawaited(setting.set(choice)),
            ),
          ),
        ],
      );

  Widget _demosSection() => SettingsSection(
    title: context.l10n.settingsDemosSection,
    rows: [
      SettingsRow(
        key: SettingsPage.notesKey,
        icon: Icons.checklist_rounded,
        title: context.l10n.pageNotes,
        detail: context.l10n.settingsNotesDetail,
        onTap: () => unawaited(
          AppNavigator.open(
            context,
            () => showNotesDialog(context, clipboard: widget.clipboard),
          ),
        ),
      ),
    ],
  );

  Widget _dataSection() => SettingsSection(
    title: context.l10n.settingsDataSection,
    rows: [
      if (widget.journal case final journal?)
        SettingsRow(
          key: SettingsPage.logsKey,
          icon: Icons.receipt_long_outlined,
          title: context.l10n.pageLogs,
          detail: context.l10n.settingsLogsDetail,
          onTap: () => unawaited(
            AppNavigator.push(context, JournalPage.route(journal: journal)),
          ),
        ),
      if (widget.clearMessageCache case final clear?)
        SettingsRow(
          key: SettingsPage.clearMessageCacheKey,
          icon: Icons.cleaning_services_outlined,
          title: context.l10n.settingsClearCache,
          detail: context.l10n.settingsCacheState(_cacheClear.name),
          onTap: () => unawaited(_clearCache(clear)),
        ),
    ],
  );
}

/// Two messages on the chat's wallpaper with the bubbles' corners at
/// [radius]: what the slider changes, as a chat draws it.
class _CornersPreview extends StatelessWidget {
  const _CornersPreview({required this.radius, super.key});

  static final DateTime _at = DateTime.utc(2026, 1, 1, 9, 41);

  static UserChatMessage _incomingOf(AppLocalizations l10n) => UserChatMessage(
    id: -1,
    sender: 'Ada',
    createdAt: _at,
    updatedAt: _at,
    content: l10n.settingsCornersQuestion,
  );

  static UserChatMessage _outgoingOf(AppLocalizations l10n) => UserChatMessage(
    id: -2,
    sender: 'Hixie',
    createdAt: _at,
    updatedAt: _at,
    content: l10n.settingsCornersAnswer,
  );

  final double radius;

  @override
  Widget build(BuildContext context) {
    final scroll = ChatScrollTheme.of(context);
    final message = scroll.message ?? ChatMessageThemeData.fallback;
    return ExcludeSemantics(
      child: ClipRect(
        child: Stack(
          children: [
            const Positioned.fill(
              child: DemoChatWallpaper(child: SizedBox.expand()),
            ),
            ChatScrollTheme(
              data: scroll.copyWith(
                message: message.copyWith(bubbleRadius: radius),
              ),
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DemoMessageBubble(
                        message: _incomingOf(context.l10n),
                        isOutgoing: false,
                      ),
                      // The user's own message: no name above it.
                      DemoMessageBubble(
                        message: _outgoingOf(context.l10n),
                        isOutgoing: true,
                        runLayout: const MessageRunLayout(
                          isFirstInSenderRun: false,
                          isLastInSenderRun: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A chat list row drawn as shapes (an avatar, a title, a line), for the
/// swipe action's preview to hold aside.
class _PreviewRow extends StatelessWidget {
  const _PreviewRow();

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final shape = palette.onSurface.withAlpha(0x1F);
    Widget bar(double width) => Container(
      width: width,
      height: 10,
      decoration: BoxDecoration(
        color: shape,
        borderRadius: const BorderRadius.all(Radius.circular(5)),
      ),
    );
    return ColoredBox(
      color: palette.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: shape, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(120), const SizedBox(height: 10), bar(180)],
            ),
          ],
        ),
      ),
    );
  }
}
