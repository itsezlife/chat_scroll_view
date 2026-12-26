import 'dart:async';

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_scroll_view_example/src/common/model/chat_bulletins.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/common/router/app_page_route.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/notice_previews.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/data/notification_settings_store.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// Opens the choice of the sound of notices: a chat's, or a kind of chats'.
///
/// One is up in the app at a time, from whichever row it was opened.
final class NoticeSoundPickers {
  /// Chooses from [tones] into [settings], heard through [previews], as
  /// [platform] does it. [pickFile] lets the user add a tone.
  NoticeSoundPickers({
    required this.settings,
    required this.tones,
    required NoticePreviews previews,
    required SoundPlatform platform,
    ToneFilePicker? pickFile,
  }) : _previews = previews,
       _policy = SoundPickerPolicy.of(platform),
       _presenter = SoundPickerPresenter(
         style: SoundPickerStyle.of(platform),
         pickFile: pickFile,
         // The picker is the topmost surface: it says so itself.
         onNotice: (context, notice, words) => BulletinSurfaces.maybeOf(
           context,
         )?.show(ChatBulletins.error(words)),
         pageRoute: (builder) => AppPageRoute(
           settings: const RouteSettings(name: 'notice sound'),
           builder: builder,
         ),
       );

  final NoticePreviews _previews;
  final SoundPickerPolicy _policy;
  final SoundPickerPresenter _presenter;

  /// Where the choice is kept.
  final NotificationSettingsStore settings;

  /// What there is to choose from.
  final ToneCatalog tones;

  /// Opens the choice for [scope] over [context]; completes as it is left.
  /// [name] says whose sound it is.
  Future<void> open(
    BuildContext context,
    SoundPickerScope scope, {
    required String name,
  }) => AppNavigator.open(
    context,
    () => _presenter.open(
      context,
      subtitle: name,
      create: () => SoundPickerController(
        scope: scope,
        policy: _policy,
        catalog: tones,
        sounds: () => settings.settings.value.sounds,
        onSave: (sounds) => unawaited(settings.setSounds(sounds)),
        onPreview: _previews.take,
      ),
    ),
  );
}
