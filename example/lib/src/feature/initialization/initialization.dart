import 'dart:async';
import 'package:chat_scroll_view_example/src/app/app_services.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/listener_errors.dart';
import 'package:flutter/material.dart';

/// Builds the app's services and runs the app over them, or, when that
/// throws, runs a [BootFailureApp] saying so.
///
/// Without it a failed boot (an unreadable store, a missing asset, a backend
/// that cannot start) leaves the first frame blank with the error only in the
/// log. [createServices] must free what it made when it throws (as
/// `AppServices.create` does); [run] is `runApp` unless a test replaces it.
///
/// Boot also sets the one global policy the packages leave to the host:
/// [reportListenerErrors], before anything that notifies exists.
Future<void> bootApp({
  required Future<AppServices> Function() createServices,
  required Widget Function(AppServices services) appOf,
  void Function(Widget app) run = runApp,
}) async {
  reportListenerErrors();
  final AppServices services;
  try {
    services = await createServices();
  } on Object catch (error, stackTrace) {
    // To the log (`adb logcat -s flutter`), stack and all.
    debugPrint('Boot failed: $error\n$stackTrace');
    run(BootFailureApp(error: error));
    return;
  }
  run(appOf(services));
}

/// The screen a failed boot shows: that the app could not start, and why.
class BootFailureApp extends StatelessWidget {
  /// The failure screen for [error].
  const BootFailureApp({required this.error, super.key});

  /// What stopped the boot.
  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      ),
    ),
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'The app could not start',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text('$error', textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
