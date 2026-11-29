import 'package:flutter/material.dart';

/// What the app shows when it could not start: that it could not, and why,
/// selectable, so the error can be copied into a report.
class AppError extends StatelessWidget {
  /// The failure screen for [error], thrown at [stackTrace].
  const AppError({required this.error, this.stackTrace, super.key});

  /// What stopped the start.
  final Object error;

  /// Where [error] was thrown, when known.
  final StackTrace? stackTrace;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      ),
    ),
    home: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;
        final trace = stackTrace?.toString().trim() ?? '';
        return Scaffold(
          body: SafeArea(
            child: Center(
              // A long platform error must stay readable on a small screen.
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'The app could not start',
                      style: textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    SelectableText('$error', textAlign: TextAlign.center),
                    if (trace.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SelectableText(trace, style: textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
