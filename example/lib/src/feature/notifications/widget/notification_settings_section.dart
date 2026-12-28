import 'dart:async';

import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notice_sound_pickers.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_controller.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/notification_access_port.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/model/notification_access.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/widget/notice_sound_row.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_rows.dart';
import 'package:chat_ui/chat_ui.dart' show SoundPickerScope;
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
///   (the account's, on the server: every device follows) and its sound
///   (this device's, whose tones it is chosen from);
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
    this.sounds,
    super.key,
  });

  /// The settings.
  final NotificationSettingsStore store;

  /// The platform's rules: which rows apply.
  final NotificationPolicy policy;

  /// The permission, or null where none is asked.
  final NotificationAccessPort? access;

  /// Opens the choice of a kind's sound; no such row when null.
  final NoticeSoundPickers? sounds;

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

  /// Key of the sheet's sound row.
  static const ValueKey<String> soundKey = ValueKey<String>(
    'settings-notify-sound',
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

  /// The name of [kind]'s row in [l10n]'s language.
  static String kindTitle(ChatKind kind, AppLocalizations l10n) =>
      l10n.notifyKind(kind.name);

  @override
  State<NotificationSettingsSections> createState() =>
      _NotificationSettingsSectionsState();
}

class _NotificationSettingsSectionsState
    extends State<NotificationSettingsSections> {
  late final NotificationAccessController? _access;

  NotificationSettingsStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    _access = switch (widget.access) {
      final port? => NotificationAccessController(port),
      null => null,
    };
  }

  @override
  void dispose() {
    _access?.dispose();
    super.dispose();
  }

  Future<void> _openKind(ChatKind kind) => AppSheet.show<void>(
    context,
    builder: (context) =>
        _KindSheet(store: _store, kind: kind, sounds: widget.sounds),
  );

  Future<void> _reset() async {
    final l10n = context.l10n;
    final confirmed = await AppNavigator.open(
      context,
      () => ChromeAlert.show(
        context,
        title: l10n.notifyResetTitle,
        message: l10n.notifyResetQuestion,
        confirm: l10n.actionReset,
        cancel: l10n.actionCancel,
        destructive: true,
      ),
    );
    if (confirmed ?? false) await _store.reset();
  }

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
      title: context.l10n.notifyChatsSection,
      footer: context.l10n.notifyChatsHint,
      rows: [
        if (_access case final access?) _permission(access),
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

  // The permission's row, while the platform does not give it.
  Widget _permission(NotificationAccessController access) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: access.select((state) => state.data.access),
      builder: (context, state, _) => switch (state) {
        final state? when !state.shows => SettingsRow(
          key: NotificationSettingsSections.permissionKey,
          title: l10n.notifyAllow,
          detail: state == NotificationAccess.askable
              ? l10n.notifyNotAllowedYet
              : l10n.notifyTurnedOff,
          onTap: () => unawaited(access.allow()),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _inApp(NotificationSettings settings) {
    final l10n = context.l10n;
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
      title: l10n.notifyInAppSection,
      rows: [
        SettingsSwitchRow(
          key: NotificationSettingsSections.inAppSoundKey,
          title: l10n.notifyInAppSounds,
          value: inApp.sound,
          onChanged: (on) => set(sound: on),
        ),
        if (mobile)
          SettingsSwitchRow(
            title: l10n.notifyInAppVibrate,
            value: inApp.vibrate,
            onChanged: (on) => set(vibrate: on),
          ),
        SettingsSwitchRow(
          title: l10n.notifyInAppPreview,
          value: inApp.preview,
          onChanged: (on) => set(preview: on),
        ),
        if (mobile)
          SettingsSwitchRow(
            title: l10n.notifyInChatSounds,
            detail: l10n.notifyInChatSoundsDetail,
            value: settings.inChatSound,
            onChanged: (on) => unawaited(_store.setInChatSound(on: on)),
          ),
      ],
    );
  }

  Widget _badge(NotificationSettings settings) {
    final l10n = context.l10n;
    final badge = settings.badge;
    return SettingsSection(
      title: l10n.notifyBadgeSection,
      rows: [
        SettingsSwitchRow(
          key: NotificationSettingsSections.badgeMutedKey,
          title: l10n.notifyBadgeMuted,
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
          title: l10n.notifyBadgeMessages,
          detail: l10n.notifyBadgeMessagesDetail,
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

  Widget _other() {
    final l10n = context.l10n;
    return SettingsSection(
      title: l10n.notifyOtherSection,
      rows: [
        if (_access case final access?)
          SettingsRow(
            title: l10n.notifySystemSettings,
            detail: l10n.notifySystemSettingsDetail,
            onTap: () => unawaited(access.openSettings()),
          ),
        SettingsRow(
          key: NotificationSettingsSections.resetKey,
          title: l10n.notifyResetAll,
          onTap: () => unawaited(_reset()),
        ),
      ],
    );
  }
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
    final l10n = context.l10n;
    final palette = ChromeThemeScope.paletteOf(context);
    final on = settings.enabledAt(now);
    return MergeSemantics(
      child: SettingsRow(
        title: NotificationSettingsSections.kindTitle(kind, l10n),
        detail: switch ((on, settings.preview)) {
          (false, _) => l10n.notifyState('off'),
          (true, true) => l10n.notifyState('withPreview'),
          (true, false) => l10n.notifyState('withoutPreview'),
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

/// A kind of chat's sheet: "Show notifications", "Message preview" and the
/// sound.
class _KindSheet extends StatelessWidget {
  const _KindSheet({
    required this.store,
    required this.kind,
    required this.sounds,
  });

  final NotificationSettingsStore store;
  final ChatKind kind;
  final NoticeSoundPickers? sounds;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
                NotificationSettingsSections.kindTitle(kind, l10n),
                style: base.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.onSurface,
                ),
              ),
            ),
            SettingsSwitchRow(
              key: NotificationSettingsSections.showKey,
              title: l10n.notifyShow,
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
              title: l10n.notifyPreview,
              detail: l10n.notifyPreviewDetail,
              value: kindSettings.preview,
              onChanged: (value) => unawaited(
                store.setKind(
                  kind,
                  KindNotifySettings(mute: kindSettings.mute, preview: value),
                ),
              ),
            ),
            if (sounds case final sounds?)
              NoticeSoundRow(
                key: NotificationSettingsSections.soundKey,
                pickers: sounds,
                scope: SoundPickerScope.kind(kind),
                name: NotificationSettingsSections.kindTitle(kind, l10n),
              ),
          ],
        );
      },
    );
  }
}
