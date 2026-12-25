import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One Supabase project the app talks to. A test hands in an in-memory
/// server's [transport] instead.
final class SupabaseProject {
  /// The project at [url], called through [transport].
  const SupabaseProject({required this.url, required this.transport});

  /// Opens the project at [url] with its [publishableKey]: the client, and
  /// the session it kept on the device.
  static Future<SupabaseProject> open({
    required String url,
    required String publishableKey,
  }) async {
    await Supabase.initialize(url: url, publishableKey: publishableKey);
    return SupabaseProject(
      url: url,
      transport: BackendTransport$Supabase.ofProject(
        Supabase.instance.client,
        url: url,
        publishableKey: publishableKey,
      ),
    );
  }

  /// The project's address.
  final String url;

  /// The calls made as the signed-in user.
  final BackendTransport transport;
}
