/// The notification settings over Supabase: which failures are worth asking
/// again after.
///
/// **Seam:** `NotifySettingsServer$Supabase` over `BackendServer$Fake`.
library;

import 'package:chat_scroll_view_example/src/backend/notify_settings_server.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/notify_settings_server_supabase.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/backend_payloads.dart';
import '../../support/backend_server_fake.dart';

void main() {
  for (final MapEntry(key: function, value: call)
      in <String, Future<AccountNotifySettings> Function(NotifySettingsServer)>{
        'get_notify_settings': (server) => server.get(),
        'set_notify_settings': (server) =>
            server.set(ChatKind.group, KindNotifySettings.standard),
        'reset_notify_settings': (server) => server.reset(),
      }.entries) {
    test(
      '$function answers the settings; a server not reached, or '
      'something else answering, is unreachable, and a refusal is not',
      () async {
        final backend = BackendServer$Fake();
        await backend.signInAnonymously();
        await backend.rpc('join_demo', {'p_as_user': 1});
        final server = NotifySettingsServer$Supabase(BackendClient(backend));

        backend.answers[function] = BackendPayloads.notifySettings();
        expect(await call(server), isA<AccountNotifySettings>());

        backend.answers[function] = {'group': 'a portal\'s page'};
        await expectLater(
          call(server),
          throwsA(isA<NotifySettingsUnreachable>()),
        );

        backend.reachable = false;
        await expectLater(
          call(server),
          throwsA(isA<NotifySettingsUnreachable>()),
        );

        backend
          ..reachable = true
          ..refuse[function] = 'forbidden';
        await expectLater(call(server), throwsA(isA<BackendFailure$Refused>()));
      },
    );
  }
}
