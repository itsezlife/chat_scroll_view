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
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/cue_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/once_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/diagnostics_page.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/message_settings.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notification_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/controller/cache_clear_controller.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/notes_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/pictures_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page_frame.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_scroll_view_example/src/feature/speech/widget/speech_settings_link.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:chat_ui/chat_ui.dart' show ChatListSwipePreview;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show Reaction, Reaction$Custom, Reaction$Emoji;
import 'package:control/control.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

/// The demo's settings: how messages look, the demos that have no place in
/// a chat, and the app's data and diagnostics.
///
/// Every value is one of the app's [StoredSetting]s: a change shows at once,
/// here and in every chat, and is kept across launches. The groups are the
/// features' ([SettingsGroups]).
///
/// The chat list's swipe action is picked from a menu under a row held
/// aside over the action's fill, glyph and words; "Change folder" is listed
/// only when the account has folders. On desktop the swipe is a quick action that is off
/// until switched on; where rows do not swipe (the web without touch or at
/// a wide width) the section is not shown.
class SettingsPage extends StatelessWidget {
  /// The settings of [groups].
  const SettingsPage({required this.groups, super.key});

  /// What the page shows.
  final SettingsGroups groups;

  /// Key of the folders row.
  static const ValueKey<String> foldersKey = ValueKey<String>(
    'settings-folders',
  );

  /// Key of the contacts row.
  static const ValueKey<String> contactsKey = ValueKey<String>(
    'settings-contacts',
  );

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

  /// Key of the language choice of [language].
  static ValueKey<String> languageKey(AppLanguage language) =>
      SettingsChoiceRow.chipKey(language);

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

  /// Key of the switch of the pointer's quick reaction control.
  static const ValueKey<String> quickReactionControlKey = ValueKey<String>(
    'settings-quick-reaction-control',
  );

  /// Key of the notes row.
  static const ValueKey<String> notesKey = ValueKey<String>('settings-notes');

  /// Key of the logs row.
  static const ValueKey<String> logsKey = ValueKey<String>('settings-logs');

  /// Key of the clear message cache row.
  static const ValueKey<String> clearMessageCacheKey = ValueKey<String>(
    'settings-clear-message-cache',
  );

  /// The settings of [groups] as a route that slides in, as a chat does.
  static Route<void> routeOf(SettingsGroups groups) => AppPageRoute<void>(
    settings: const RouteSettings(name: 'settings'),
    builder: (context) => SettingsPage(groups: groups),
  );

  @override
  Widget build(BuildContext context) => switch (groups.data) {
    // Over the frame, not in its list: the clear outlives its row scrolled
    // away.
    DataSettingsGroup(:final clearMessageCache?) => ControllerScope(
      () => CacheClearController(clear: clearMessageCache),
      child: _page(context),
    ),
    _ => _page(context),
  };

  Widget _page(BuildContext context) => SettingsPageFrame(
    title: context.l10n.pageSettings,
    backKey: backKey,
    children: (context) => [
      if (groups.pictures case final pictures?)
        PicturesSettingsSections(
          pictures: pictures.pictures,
          name: pictures.name,
        ),
      _messagesSection(context, groups.messages),
      _doublePressSection(
        context,
        groups.messages.quickReaction,
        groups.messages.availableReactions,
      ),
      if (groups.chatList case final chatList?) ...[
        ?_chatListSection(context, chatList),
        ?_foldersSection(context, chatList),
      ],
      if (groups.lastSeen case final lastSeen?)
        _privacySection(context, lastSeen),
      if (groups.notifications case final notifications?)
        NotificationSettingsSections(
          store: notifications.store,
          policy: AppPlatformPolicy.current().notificationPolicy,
          access: notifications.access,
          sounds: notifications.sounds,
        ),
      if (groups.audio case final audio?) CueSettingsSection(audio: audio),
      if (groups.speech case final speech?) SpeechSettingsLink(speech: speech),
      if (groups.once case final once?) OnceSettingsSection(settings: once),
      if (groups.language case final language?)
        _languageSection(context, language),
      _demosSection(context),
      if (!groups.data.isEmpty) _dataSection(context, groups.data),
    ],
  );

  Widget _messagesSection(BuildContext context, MessageSettingsGroup messages) {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.settingsMessagesSection,
      footer: l10n.settingsMessagesHint,
      rows: [
        ValueListenableBuilder<int>(
          valueListenable: messages.corners.value,
          builder: (context, corners, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CornersPreview(key: previewKey, radius: corners.toDouble()),
              SettingsRow(title: l10n.settingsCorners),
              SettingsSliderRow(
                key: cornersKey,
                value: corners.toDouble(),
                min: MessageSettings.minCorners.toDouble(),
                max: MessageSettings.maxCorners.toDouble(),
                semanticLabel: l10n.settingsCorners,
                onChanged: (value) =>
                    unawaited(messages.corners.set(value.round())),
              ),
            ],
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: messages.largeEmoji.value,
          builder: (context, enabled, _) => SettingsSwitchRow(
            key: largeEmojiKey,
            title: l10n.settingsLargeEmoji,
            value: enabled,
            onChanged: (value) => unawaited(messages.largeEmoji.set(value)),
          ),
        ),
        // Only the desktop family (and the web) caps how many regular emoji
        // are enlarged; elsewhere a cap would be a control that does nothing.
        if (ChatEmojiPolicy.forPlatform() case ChatEmojiPolicy$Desktop())
          ValueListenableBuilder<int>(
            valueListenable: messages.largeEmojiDesktopLimit.value,
            builder: (context, limit, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsRow(
                  title: l10n.settingsEnlargeUpTo,
                  detail: l10n.settingsEnlargeUpToDetail,
                ),
                SettingsChoiceRow<int>(
                  choices: MessageSettings.largeEmojiDesktopLimitChoices,
                  selected: limit,
                  labelOf: (choice) => '$choice',
                  onSelected: (choice) =>
                      unawaited(messages.largeEmojiDesktopLimit.set(choice)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // How many of the set's reactions the quick one is chosen from.
  static const int _quickChoices = 10;

  // The set's first reactions, and the one chosen wherever the set has it.
  static List<Reaction> _choicesOf(
    AvailableReactions available,
    Reaction? chosen,
  ) => {
    ...available.order.take(_quickChoices),
    if (chosen != null && available.contains(chosen)) chosen,
  }.toList();

  Widget _doublePressSection(
    BuildContext context,
    QuickReactionSetting setting,
    ValueListenable<AvailableReactions> available,
  ) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([
        setting.action.value,
        setting.reaction.value,
        setting.control.value,
        available,
      ]),
      builder: (context, _) => SettingsSection(
        title: l10n.settingsDoublePressSection,
        footer: setting.action.value.value == DoublePressAction.react
            ? l10n.settingsDoublePressHint
            : null,
        rows: [
          SettingsChoiceRow<DoublePressAction>(
            choices: DoublePressAction.values,
            selected: setting.action.value.value,
            labelOf: (action) => l10n.settingsDoublePress(action.name),
            onSelected: (action) => unawaited(setting.action.set(action)),
          ),
          // Nothing to choose from before the server has named any.
          if (_choicesOf(available.value, setting.chosenOf(available.value))
              case final choices when choices.isNotEmpty) ...[
            SettingsRow(title: l10n.settingsQuickReaction),
            SettingsChoiceRow<Reaction>(
              choices: choices,
              selected: setting.chosenOf(available.value) ?? choices.first,
              labelOf: (reaction) => switch (reaction) {
                Reaction$Emoji(:final emoji) => emoji,
                Reaction$Custom() => '',
              },
              onSelected: (reaction) =>
                  unawaited(setting.reaction.set(reaction)),
            ),
          ],
          if (!ChromeInputClass.of(context).isTouch)
            SettingsSwitchRow(
              key: quickReactionControlKey,
              title: l10n.settingsReactionButton,
              value: setting.control.value.value,
              onChanged: (shown) => unawaited(setting.control.set(shown)),
            ),
        ],
      ),
    );
  }

  // The chat list's one swipe action, with a preview; none where rows do
  // not swipe.
  Widget? _chatListSection(BuildContext context, ChatListSettingsGroup group) {
    final l10n = context.l10n;
    final setting = group.swipeAction;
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
        final action = chosen ?? policy.defaultAction(filters: group.folders);
        final on = action != ChatSwipeAction.none;
        return SettingsSection(
          title: l10n.settingsChatListSection,
          footer: policy.offByDefault ? l10n.settingsQuickActionHint : null,
          rows: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                key: swipePreviewKey,
                height: 72,
                child: ExcludeSemantics(
                  child: ChatListSwipePreview(
                    offer: _offerOf(action, folders: group.folders),
                    policy: policy,
                    child: const _PreviewRow(),
                  ),
                ),
              ),
            ),
            if (policy.offByDefault)
              SettingsSwitchRow(
                key: quickActionKey,
                title: l10n.settingsQuickAction,
                value: on,
                onChanged: (value) => unawaited(
                  setting.set(
                    value ? ChatSwipeAction.archive : ChatSwipeAction.none,
                  ),
                ),
              ),
            if (on || !policy.offByDefault)
              _swipeActionRow(context, group, action, policy),
          ],
        );
      },
    );
  }

  // The row naming the action, opening the menu of the actions to choose.
  Widget _swipeActionRow(
    BuildContext context,
    ChatListSettingsGroup group,
    ChatSwipeAction action,
    ChatListSwipePolicy policy,
  ) {
    final choices = [
      ChatSwipeAction.pin,
      ChatSwipeAction.read,
      ChatSwipeAction.archive,
      ChatSwipeAction.mute,
      ChatSwipeAction.delete,
      if (group.folders) ChatSwipeAction.changeFolder,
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
            onSelected: () => unawaited(group.swipeAction.set(choice)),
          ),
      ],
      child: ChromeMenuTrigger(
        child: Builder(
          builder: (context) => SettingsRow(
            key: swipeActionKey,
            title: policy.offByDefault
                ? context.l10n.settingsQuickActionOnSwipe
                : context.l10n.settingsSwipeLeft,
            // Its words wrap rather than squeeze the title out, at a large
            // text size.
            trailing: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.45,
              ),
              child: Text(
                _labelOf(context, action),
                textAlign: TextAlign.end,
                style: ChromeTypography.of(
                  context,
                ).copyWith(fontSize: 15, color: palette.accent),
              ),
            ),
            onTap: () => unawaited(ChromeMenuAnchor.of(context).open()),
          ),
        ),
      ),
    );
  }

  // What a row offers for [action], as the preview draws it: change folder
  // without folders reads as archive; with them the row pages, not swipes.
  static ChatSwipeOffer? _offerOf(
    ChatSwipeAction action, {
    required bool folders,
  }) => switch (action.resolvedFor(filters: folders)) {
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
  Widget? _foldersSection(BuildContext context, ChatListSettingsGroup group) {
    final l10n = context.l10n;
    final folders = group.foldersPage;
    final contacts = group.contactsPage;
    if (folders == null && contacts == null) return null;
    return SettingsSection(
      title: l10n.pageFolders,
      footer: l10n.settingsFoldersHint,
      rows: [
        if (folders != null)
          SettingsRow(
            key: foldersKey,
            title: l10n.settingsChatFolders,
            onTap: () => unawaited(AppNavigator.push(context, folders())),
          ),
        if (contacts != null)
          SettingsRow(
            key: contactsKey,
            title: l10n.pageContacts,
            onTap: () => unawaited(AppNavigator.push(context, contacts())),
          ),
      ],
    );
  }

  Widget _privacySection(
    BuildContext context,
    StoredSetting<LastSeenPrivacy> setting,
  ) {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.settingsPrivacySection,
      footer: l10n.settingsPrivacyHint,
      rows: [
        ValueListenableBuilder<LastSeenPrivacy>(
          valueListenable: setting.value,
          builder: (context, privacy, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsRow(
                title: l10n.presenceLastSeenPrivacyTitle,
                detail: l10n.settingsLastSeenDetail,
              ),
              SettingsChoiceRow<LastSeenPrivacy>(
                choices: LastSeenPrivacy.values,
                selected: privacy,
                labelOf: (choice) => l10n.presenceLastSeenAudience(choice.name),
                onSelected: (choice) => unawaited(setting.set(choice)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _languageSection(
    BuildContext context,
    StoredSetting<AppLanguage> setting,
  ) => SettingsSection(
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

  Widget _demosSection(BuildContext context) {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.settingsDemosSection,
      rows: [
        SettingsRow(
          key: notesKey,
          icon: Icons.checklist_rounded,
          title: l10n.pageNotes,
          detail: l10n.settingsNotesDetail,
          onTap: () => unawaited(
            AppNavigator.open(
              context,
              () => NotesDialog.show(context, clipboard: groups.clipboard),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dataSection(BuildContext context, DataSettingsGroup data) {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.settingsDataSection,
      rows: [
        if (data.journal case final journal?)
          SettingsRow(
            key: logsKey,
            icon: Icons.receipt_long_outlined,
            title: l10n.pageLogs,
            detail: l10n.settingsLogsDetail,
            onTap: () => unawaited(
              AppNavigator.push(
                context,
                DiagnosticsPage.route(journal: journal),
              ),
            ),
          ),
        if (data.clearMessageCache != null) _clearCacheRow(context),
      ],
    );
  }

  Widget _clearCacheRow(BuildContext context) {
    final controller = context.controllerOf<CacheClearController>();
    return ValueListenableBuilder(
      valueListenable: controller.select(
        (state) => state.map(
          idle: (_) => 'idle',
          processing: (_) => 'clearing',
          succeeded: (_) => 'cleared',
          failed: (_) => 'failed',
        ),
      ),
      builder: (context, stands, _) => SettingsRow(
        key: clearMessageCacheKey,
        icon: Icons.cleaning_services_outlined,
        title: context.l10n.settingsClearCache,
        detail: context.l10n.settingsCacheState(stands),
        onTap: () => unawaited(controller.clear()),
      ),
    );
  }
}

/// Two messages on the chat's wallpaper with the bubbles' corners at
/// [radius]: what the slider changes, as a chat draws it.
class _CornersPreview extends StatelessWidget {
  const _CornersPreview({required this.radius, super.key});

  static final DateTime _at = DateTime.utc(2026, 1, 1, 9, 41);

  static ChatMessage$User _incomingOf(AppLocalizations l10n) =>
      ChatMessage$User(
        id: -1,
        sender: 'Ada',
        createdAt: _at,
        updatedAt: _at,
        content: l10n.settingsCornersQuestion,
      );

  static ChatMessage$User _outgoingOf(AppLocalizations l10n) =>
      ChatMessage$User(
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
              child: ChatWallpaperLayer(child: SizedBox.expand()),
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
                      MessageBubble(
                        message: _incomingOf(context.l10n),
                        isOutgoing: false,
                      ),
                      // The user's own message: no name above it.
                      MessageBubble(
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
