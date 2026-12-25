import 'dart:async';

import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart' show Switch;
import 'package:flutter/widgets.dart';

/// The settings page's notification sections, over [store]:
///
/// - the permission, when the platform's is not given ("Allow
///   notifications": the prompt while it can ask, the system settings
///   once it cannot);
/// - per kind of chat (private chats, groups, channels): a switch, and a
///   tap opens a sheet with "Show notifications" and "Message preview"
///   (the account's, on the server: every device follows);
/// - in-app: sounds, vibrate (where the platform vibrates), preview, the
///   open chat's sounds (where the platform plays them);
/// - the badge: muted chats counted, messages or chats counted;
/// - the system's notification settings, and Reset (asked first).
class NotificationSettingsSections extends StatefulWidget {
  /// The sections over [store]; [access] is the permission (none: no row).
  const NotificationSettingsSections({
    required this.store,
    required this.policy,
    this.access,
    super.key,
  });

  /// The settings.
  final NotificationSettingsStore store;

  /// The platform's rules: which rows apply.
  final NotificationPolicy policy;

  /// The permission, or null where none is asked.
  final NotificationAccessPort? access;

  /// Key of the switch row of [kind].
  static ValueKey<String> kindKey(ChatKind kind) =>
      ValueKey<String>('settings-notify-${kind.name}');

  /// Key of the sheet's "Show notifications" row.
  static const ValueKey<String> showKey = ValueKey<String>(
    'settings-notify-show',
  );

  /// Key of the sheet's "Message preview" row.
  static const ValueKey<String> previewKey = ValueKey<String>(
    'settings-notify-preview',
  );

  /// Key of the in-app sound row.
  static const ValueKey<String> inAppSoundKey = ValueKey<String>(
    'settings-notify-in-app-sound',
  );

  /// Key of the badge's muted chats row.
  static const ValueKey<String> badgeMutedKey = ValueKey<String>(
    'settings-notify-badge-muted',
  );

  /// Key of the permission row.
  static const ValueKey<String> permissionKey = ValueKey<String>(
    'settings-notify-permission',
  );

  /// Key of the reset row.
  static const ValueKey<String> resetKey = ValueKey<String>(
    'settings-notify-reset',
  );

  /// The name of [kind]'s row.
  static String kindTitle(ChatKind kind) => switch (kind) {
    ChatKind.direct => 'Private chats',
    ChatKind.group => 'Groups',
    ChatKind.channel => 'Channels',
  };

  @override
  State<NotificationSettingsSections> createState() =>
      _NotificationSettingsSectionsState();
}

class _NotificationSettingsSectionsState
    extends State<NotificationSettingsSections>
    with WidgetsBindingObserver {
  NotificationAccess? _access;

  // One sheet or alert at a time: a burst of taps opens one.
  bool _busy = false;

  NotificationSettingsStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_readAccess());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system settings: the permission may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_readAccess());
  }

  Future<void> _readAccess() async {
    final access = await widget.access?.access();
    if (mounted) setState(() => _access = access);
  }

  Future<void> _guarded(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _allow(NotificationAccessPort access) => _guarded(() async {
    switch (_access) {
      case NotificationAccess.askable:
        await access.request();
      case _:
        await access.openSettings();
    }
    await _readAccess();
  });

  Future<void> _openKind(ChatKind kind) => _guarded(
    () => ExampleSheet.show<void>(
      context,
      builder: (context) => _KindSheet(store: _store, kind: kind),
    ),
  );

  Future<void> _reset() => _guarded(() async {
    final confirmed = await ChromeAlert.show(
      context,
      title: 'Reset notifications',
      message:
          'Every notification setting goes back to its default, on this '
          'device and for your account.',
      confirm: 'Reset',
      cancel: 'Cancel',
      destructive: true,
    );
    if (confirmed ?? false) await _store.reset();
  });

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<NotificationSettings>(
        valueListenable: _store.settings,
        builder: (context, settings, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _kinds(settings),
            _inApp(settings),
            _badge(settings),
            _other(),
          ],
        ),
      );

  Widget _kinds(NotificationSettings settings) {
    final now = DateTime.now();
    return SettingsSection(
      title: 'Notifications for chats',
      footer:
          'Kept for your account: every device you are signed in on '
          'follows them.',
      rows: [
        if ((widget.access, _access) case (
          final access?,
          final state?,
        ) when !state.shows)
          SettingsRow(
            key: NotificationSettingsSections.permissionKey,
            title: 'Allow notifications',
            detail: switch (state) {
              NotificationAccess.askable => 'Notifications are not allowed yet',
              _ => 'Turned off in the system settings',
            },
            onTap: () => unawaited(_allow(access)),
          ),
        for (final kind in ChatKind.values)
          _KindRow(
            key: NotificationSettingsSections.kindKey(kind),
            kind: kind,
            settings: settings.forKind(kind),
            now: now,
            onChanged: (on) => unawaited(
              _store.setKind(
                kind,
                KindNotifySettings(
                  mute: on ? const ChatMute.off() : ChatMute.forever,
                  preview: settings.forKind(kind).preview,
                ),
              ),
            ),
            onTap: () => unawaited(_openKind(kind)),
          ),
      ],
    );
  }

  Widget _inApp(NotificationSettings settings) {
    final inApp = settings.inApp;
    final mobile = widget.policy.openChatSound;
    void set({bool? sound, bool? vibrate, bool? preview}) => unawaited(
      _store.setInApp(
        InAppNotifySettings(
          sound: sound ?? inApp.sound,
          vibrate: vibrate ?? inApp.vibrate,
          preview: preview ?? inApp.preview,
        ),
      ),
    );
    return SettingsSection(
      title: 'In-app notifications',
      rows: [
        SettingsSwitchRow(
          key: NotificationSettingsSections.inAppSoundKey,
          title: 'In-app sounds',
          value: inApp.sound,
          onChanged: (on) => set(sound: on),
        ),
        if (mobile)
          SettingsSwitchRow(
            title: 'In-app vibrate',
            value: inApp.vibrate,
            onChanged: (on) => set(vibrate: on),
          ),
        SettingsSwitchRow(
          title: 'In-app preview',
          value: inApp.preview,
          onChanged: (on) => set(preview: on),
        ),
        if (mobile)
          SettingsSwitchRow(
            title: 'In-chat sounds',
            detail: 'A message in the chat you are reading',
            value: settings.inChatSound,
            onChanged: (on) => unawaited(_store.setInChatSound(on: on)),
          ),
      ],
    );
  }

  Widget _badge(NotificationSettings settings) {
    final badge = settings.badge;
    return SettingsSection(
      title: 'Badge counter',
      rows: [
        SettingsSwitchRow(
          key: NotificationSettingsSections.badgeMutedKey,
          title: 'Include muted chats',
          value: badge.includeMuted,
          onChanged: (on) => unawaited(
            _store.setBadge(
              BadgeSettings(
                includeMuted: on,
                countMessages: badge.countMessages,
              ),
            ),
          ),
        ),
        SettingsSwitchRow(
          title: 'Count unread messages',
          detail: 'Off, it counts chats with unread messages',
          value: badge.countMessages,
          onChanged: (on) => unawaited(
            _store.setBadge(
              BadgeSettings(
                includeMuted: badge.includeMuted,
                countMessages: on,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _other() => SettingsSection(
    title: 'Other',
    rows: [
      if (widget.access case final access?)
        SettingsRow(
          title: 'System settings',
          detail: "The app's notifications in the system",
          onTap: () => unawaited(_guarded(access.openSettings)),
        ),
      SettingsRow(
        key: NotificationSettingsSections.resetKey,
        title: 'Reset all notifications',
        onTap: () => unawaited(_reset()),
      ),
    ],
  );
}

/// A kind of chat's row: its name, whether it notifies and shows the
/// words, and a switch; a tap opens its sheet.
class _KindRow extends StatelessWidget {
  const _KindRow({
    required this.kind,
    required this.settings,
    required this.now,
    required this.onChanged,
    required this.onTap,
    super.key,
  });

  final ChatKind kind;
  final KindNotifySettings settings;
  final DateTime now;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final on = settings.enabledAt(now);
    return MergeSemantics(
      child: SettingsRow(
        title: NotificationSettingsSections.kindTitle(kind),
        detail: switch ((on, settings.preview)) {
          (false, _) => 'Off',
          (true, true) => 'On, with preview',
          (true, false) => 'On, without preview',
        },
        onTap: onTap,
        trailing: Switch(
          value: on,
          onChanged: onChanged,
          activeTrackColor: palette.accent,
          activeThumbColor: palette.onAccent,
        ),
      ),
    );
  }
}

/// A kind of chat's sheet: "Show notifications" and "Message preview".
class _KindSheet extends StatelessWidget {
  const _KindSheet({required this.store, required this.kind});

  final NotificationSettingsStore store;
  final ChatKind kind;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final base = ChromeTypography.of(context);
    return ValueListenableBuilder<NotificationSettings>(
      valueListenable: store.settings,
      builder: (context, settings, _) {
        final kindSettings = settings.forKind(kind);
        final on = kindSettings.enabledAt(DateTime.now());
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                NotificationSettingsSections.kindTitle(kind),
                style: base.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.onSurface,
                ),
              ),
            ),
            SettingsSwitchRow(
              key: NotificationSettingsSections.showKey,
              title: 'Show notifications',
              value: on,
              onChanged: (value) => unawaited(
                store.setKind(
                  kind,
                  KindNotifySettings(
                    mute: value ? const ChatMute.off() : ChatMute.forever,
                    preview: kindSettings.preview,
                  ),
                ),
              ),
            ),
            SettingsSwitchRow(
              key: NotificationSettingsSections.previewKey,
              title: 'Message preview',
              detail: 'The message in the notification',
              value: kindSettings.preview,
              onChanged: (value) => unawaited(
                store.setKind(
                  kind,
                  KindNotifySettings(mute: kindSettings.mute, preview: value),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
