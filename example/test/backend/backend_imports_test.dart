/// Which files of the features still import one server's own code.
///
/// A feature reads the seams of `backend/backend.dart` and never the server
/// behind them; only the initialization, which builds one, and the lab,
/// which drives the in-process one, may import `backend/fake/` or
/// `backend/supabase/`.
///
/// **Seam:** the import lines of `lib/src/feature/`.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The imports still owed, each with the ticket that takes it out. The list
/// may only shrink: a new import fails the test, and so does an entry whose
/// import is gone.
const Map<(String file, String import), String> _owed = {
  ('account/controller/account_sync.dart', 'fake/sync_source_fake.dart'): '12',
  ('app/widget/app.dart', 'fake/fixtures/demo_chat_rights.dart'): '17',
  (
    'capabilities/controller/chat_capabilities_binding.dart',
    'fake/fixtures/demo_chat_rights.dart',
  ): '17',
  ('chat/widget/chat_screen.dart', 'fake/fixtures/comments_data_source.dart'):
      '12',
  ('chat/widget/chat_screen.dart', 'fake/fixtures/demo_chat_rights.dart'): '17',
  ('chat/widget/chat_screen.dart', 'fake/fixtures/demo_documents.dart'): '12',
  ('chat/widget/chat_screen.dart', 'fake/fixtures/demo_media_messages.dart'):
      '12',
  ('chat/widget/chat_screen.dart', 'fake/presence_source_fake.dart'): '12',
  ('chat/widget/chat_screen.dart', 'supabase/backend_chat_data_source.dart'):
      '12',
  (
    'message/model/message_body_context.dart',
    'fake/fixtures/demo_documents.dart',
  ): '12',
  ('outbox/controller/app_outbox.dart', 'fake/chat_server_fake.dart'): '11',
  ('outbox/controller/app_outbox.dart', 'fake/history_changes.dart'): '12',
  (
    'outbox/controller/app_outbox.dart',
    'supabase/backend_chat_data_source.dart',
  ): '11',
  ('outbox/data/outbox_composition.dart', 'fake/chat_server_fake.dart'): '11',
  ('outbox/data/sent_documents.dart', 'fake/fixtures/demo_documents.dart'):
      '12',
  ('packs/data/bundled_packs.dart', 'fake/fixtures/demo_documents.dart'): '12',
  ('packs/data/bundled_packs.dart', 'fake/fixtures/demo_photos.dart'): '12',
};

void main() {
  test('no feature imports a server but the ones still owed', () {
    final features = Directory('lib/src/feature');
    expect(features.existsSync(), isTrue, reason: 'run from the package root');
    final server = RegExp(
      r'''^(?:import|export)\s+'[^']*backend/((?:fake|supabase)/[^']+)''',
      multiLine: true,
    );
    final found = <(String, String)>{};
    for (final entry in features.listSync(recursive: true)) {
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      final file = entry.uri.pathSegments
          .skipWhile((segment) => segment != 'feature')
          .skip(1)
          .join('/');
      if (file.startsWith('initialization/') || file.startsWith('lab/')) {
        continue;
      }
      for (final match in server.allMatches(entry.readAsStringSync())) {
        found.add((file, match.group(1)!));
      }
    }

    expect(
      found.difference(_owed.keys.toSet()),
      isEmpty,
      reason:
          'a feature takes the member of AccountBackend it needs, not the '
          'server behind it',
    );
    expect(
      _owed.keys.toSet().difference(found),
      isEmpty,
      reason: 'gone from the code: take the entry off the list',
    );
  });

  test('the initialization builds no fixture and imports no screen', () {
    final steps = File(
      'lib/src/feature/initialization/data/initialize_dependencies.dart',
    ).readAsStringSync();
    expect(
      RegExp(
        r'''^import\s+'[^']*(?:/widget/|backend/fake/fixtures/).*$''',
        multiLine: true,
      ).allMatches(steps).map((match) => match.group(0)),
      isEmpty,
      reason: 'a feature composes itself in its own data/',
    );
  });
}
