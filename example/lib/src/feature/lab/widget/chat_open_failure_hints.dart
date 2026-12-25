import 'package:flutter/material.dart';

/// What a developer needs of a chat that did not open: the error as it is,
/// and, over a Supabase project, its address and how to start one locally.
class ChatOpenFailureHints extends StatelessWidget {
  /// The hints for [error]; [supabaseUrl] is null over another server.
  const ChatOpenFailureHints({
    required this.error,
    required this.supabaseUrl,
    super.key,
  });

  /// What kept the chat from being read.
  final Object error;

  /// The address the app tried.
  final String? supabaseUrl;

  static const String _startLocally =
      'Start locally:\n'
      '  ./scripts/dev.sh\n'
      '  or:\n'
      '  supabase start\n'
      '  supabase db reset\n'
      '  supabase functions serve';

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (supabaseUrl case final url?) ...[
          Text(
            'Configured Supabase: $url',
            style: style,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(_startLocally, style: style, textAlign: TextAlign.center),
          const SizedBox(height: 8),
        ],
        Text('$error', style: style, textAlign: TextAlign.center),
      ],
    );
  }
}
