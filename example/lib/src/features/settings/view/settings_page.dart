import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatEmojiPolicy,
        ChatEmojiPolicy$Desktop,
        ChatScrollTheme,
        ChatMessageThemeData,
        MessageRunLayout;
import 'package:chat_scroll_view_example/src/app/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/widgets/glass_header.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/large_emoji_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/message_corner_setting.dart';
import 'package:chat_scroll_view_example/src/features/chat/view/chat_page_route.dart';
import 'package:chat_scroll_view_example/src/features/chat/wallpaper/demo_wallpaper.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/notes_dialog.dart';
import 'package:chat_scroll_view_example/src/features/logs/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/features/logs/view/journal_page.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notification_access.dart';
import 'package:chat_scroll_view_example/src/features/notifications/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/features/presence/last_seen_privacy.dart';
import 'package:chat_scroll_view_example/src/features/settings/widgets/notification_settings_section.dart';
import 'package:chat_scroll_view_example/src/features/settings/widgets/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show NotificationPolicy, RichClipboard;
import 'package:flutter/material.dart' show Icons, Material, MaterialType;
import 'package:flutter/widgets.dart';

/// The demo's settings: how messages look, the demos that have no place in
/// a chat, and the app's data and diagnostics.
///
/// Every value is the app's store's ([LargeEmojiSetting],
/// [MessageCornerSetting]): a change shows at once, here and in every chat,
/// and is kept across launches.
class SettingsPage extends StatefulWidget {
  /// The settings over the stores.
  const SettingsPage({
    required this.largeEmoji,
    required this.messageCorners,
    required this.clipboard,
    this.journal,
    this.clearMessageCache,
    this.lastSeen,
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

  /// Key of the "Last seen & online" choice of [privacy].
  static ValueKey<String> lastSeenKey(LastSeenPrivacy privacy) =>
      SettingsChoiceRow.chipKey(privacy);

  /// Who sees the user's last seen time and online status; no row when
  /// null.
  final LastSeenPrivacySetting? lastSeen;

  /// The page's title, in its header.
  static const String title = 'Settings';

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
  final LargeEmojiSetting largeEmoji;

  /// How round the bubbles' corners are.
  final MessageCornerSetting messageCorners;

  /// The clipboard of the notes field.
  final RichClipboard clipboard;

  /// The diagnostics journal the logs row opens; no row when null.
  final DiagnosticsJournal? journal;

  /// Drops the device's copy of the chats' messages; no row when null.
  final Future<void> Function()? clearMessageCache;

  /// The page as a route that slides in, as a chat does.
  static Route<void> route({
    required LargeEmojiSetting largeEmoji,
    required MessageCornerSetting messageCorners,
    required RichClipboard clipboard,
    DiagnosticsJournal? journal,
    Future<void> Function()? clearMessageCache,
    LastSeenPrivacySetting? lastSeen,
    NotificationSettingsStore? notificationSettings,
    NotificationAccessPort? notificationAccess,
  }) => ChatPageRoute<void>(
    settings: const RouteSettings(name: 'settings'),
    builder: (context) => SettingsPage(
      largeEmoji: largeEmoji,
      messageCorners: messageCorners,
      clipboard: clipboard,
      journal: journal,
      clearMessageCache: clearMessageCache,
      lastSeen: lastSeen,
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
  final HeaderTapGuard _guard = HeaderTapGuard();
  _CacheClear _cacheClear = _CacheClear.idle;

  // One open or clear at a time: a burst of taps opens one page.
  void _open<T>(Future<T> Function() action) => _guard.run(action);

  Future<void> _clearCache(Future<void> Function() clear) async {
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
                    onPressed: () => _guard.run(
                      () => Navigator.of(context).maybePop(),
                      leaves: true,
                    ),
                  ),
                  title: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      SettingsPage.title,
                      style: ChromeTypography.of(context).copyWith(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w600,
                        color: palette.onSurface,
                      ),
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
    title: 'Messages',
    footer:
        'A message of only emoji shows large and without a bubble while '
        'large emoji is on.',
    rows: [
      ValueListenableBuilder<double>(
        valueListenable: widget.messageCorners.radius,
        builder: (context, radius, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CornersPreview(key: SettingsPage.previewKey, radius: radius),
            const SettingsRow(title: 'Message corners'),
            SettingsSliderRow(
              key: SettingsPage.cornersKey,
              value: radius,
              min: MessageCornerSetting.min,
              max: MessageCornerSetting.max,
              semanticLabel: 'Message corners',
              onChanged: (value) => unawaited(widget.messageCorners.set(value)),
            ),
          ],
        ),
      ),
      ValueListenableBuilder<bool>(
        valueListenable: widget.largeEmoji.enabled,
        builder: (context, enabled, _) => SettingsSwitchRow(
          key: SettingsPage.largeEmojiKey,
          title: 'Large emoji',
          value: enabled,
          onChanged: (value) =>
              unawaited(widget.largeEmoji.set(enabled: value)),
        ),
      ),
      // Only the desktop family (and the web) caps how many regular emoji
      // are enlarged; elsewhere a cap would be a control that does nothing.
      if (ChatEmojiPolicy.forPlatform() case ChatEmojiPolicy$Desktop())
        ValueListenableBuilder<int>(
          valueListenable: widget.largeEmoji.desktopLimit,
          builder: (context, limit, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SettingsRow(
                title: 'Enlarge up to',
                detail: 'Regular emoji in a message that still shows large',
              ),
              SettingsChoiceRow<int>(
                choices: LargeEmojiSetting.desktopLimitChoices,
                selected: limit,
                labelOf: (choice) => '$choice',
                onSelected: (choice) =>
                    unawaited(widget.largeEmoji.setDesktopLimit(choice)),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _privacySection(LastSeenPrivacySetting setting) => SettingsSection(
    title: 'Privacy',
    footer:
        'Hidden, others see an approximate last seen (recently, within a '
        'week, within a month) instead of the time and whether you are '
        'online.',
    rows: [
      ValueListenableBuilder<LastSeenPrivacy>(
        valueListenable: setting.value,
        builder: (context, privacy, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SettingsRow(
              title: 'Last seen & online',
              detail: 'Who can see when you were last online',
            ),
            SettingsChoiceRow<LastSeenPrivacy>(
              choices: LastSeenPrivacy.values,
              selected: privacy,
              labelOf: (choice) => switch (choice) {
                LastSeenPrivacy.everybody => 'Everybody',
                LastSeenPrivacy.nobody => 'Nobody',
              },
              onSelected: (choice) => unawaited(setting.set(choice)),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _demosSection() => SettingsSection(
    title: 'Demos',
    rows: [
      SettingsRow(
        key: SettingsPage.notesKey,
        icon: Icons.checklist_rounded,
        title: 'Notes',
        detail: 'A field with bullet and numbered lists',
        onTap: () =>
            _open(() => showNotesDialog(context, clipboard: widget.clipboard)),
      ),
    ],
  );

  Widget _dataSection() => SettingsSection(
    title: 'Data and diagnostics',
    rows: [
      if (widget.journal case final journal?)
        SettingsRow(
          key: SettingsPage.logsKey,
          icon: Icons.receipt_long_outlined,
          title: 'Logs',
          detail: "The app's diagnostics journal",
          onTap: () => _open(
            () =>
                Navigator.of(context).push(JournalPage.route(journal: journal)),
          ),
        ),
      if (widget.clearMessageCache case final clear?)
        SettingsRow(
          key: SettingsPage.clearMessageCacheKey,
          icon: Icons.cleaning_services_outlined,
          title: 'Clear message cache',
          detail: switch (_cacheClear) {
            _CacheClear.idle => 'Every chat is read from the server again',
            _CacheClear.clearing => 'Clearing…',
            _CacheClear.cleared => 'Cleared',
          },
          onTap: () => _open(() => _clearCache(clear)),
        ),
    ],
  );
}

/// Two messages on the chat's wallpaper with the bubbles' corners at
/// [radius]: what the slider changes, as a chat draws it.
class _CornersPreview extends StatelessWidget {
  const _CornersPreview({required this.radius, super.key});

  static final DateTime _at = DateTime.utc(2026, 1, 1, 9, 41);

  static final UserChatMessage _incoming = UserChatMessage(
    id: -1,
    sender: 'Ada',
    createdAt: _at,
    updatedAt: _at,
    content: 'How round should the bubbles be?',
  );

  static final UserChatMessage _outgoing = UserChatMessage(
    id: -2,
    sender: 'Hixie',
    createdAt: _at,
    updatedAt: _at,
    content: 'Move the slider and see.',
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
                      DemoMessageBubble(message: _incoming),
                      // The user's own message: no name above it.
                      DemoMessageBubble(
                        message: _outgoing,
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
