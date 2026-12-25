import 'package:chat_scroll_view_example/src/backend/supabase/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/supabase_backend_transport.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One Supabase project the app talks to: its [client], and the two ways
/// the calls go out. A test hands in an in-memory server's [transport] and
/// [invoke] instead.
final class SupabaseProject {
  /// The project at [url], called through [client].
  const SupabaseProject({
    required this.url,
    required this.client,
    required this.transport,
    required this.invoke,
  });

  /// Opens the project at [url] with its [publishableKey]: the client, and
  /// the session it kept on the device.
  static Future<SupabaseProject> open({
    required String url,
    required String publishableKey,
  }) async {
    await Supabase.initialize(url: url, publishableKey: publishableKey);
    final client = Supabase.instance.client;
    return SupabaseProject(
      url: url,
      client: client,
      transport: SupabaseBackendTransport.ofProject(
        client,
        url: url,
        publishableKey: publishableKey,
      ),
      invoke: (name, body) => BackendChatDataSource.invokeFunction(
        client,
        name,
        body,
        timeout: const Duration(seconds: 10),
      ),
    );
  }

  /// The project's address.
  final String url;

  /// The client, for the chats' own message calls.
  final SupabaseClient client;

  /// The calls made as the signed-in user, their outcomes sorted into
  /// refused and unreachable.
  final BackendTransport transport;

  /// An Edge Function called as the message calls do: their failures are
  /// [BackendConnectionException]s.
  final EdgeFunctionInvoker invoke;
}
