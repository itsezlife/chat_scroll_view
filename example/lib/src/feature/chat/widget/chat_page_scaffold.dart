import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The page of a chat, before it is there and once it is: the system's bars
/// clear over it, its wallpaper's gradient lent to [child], and nothing moved
/// for the keyboard, which the composer follows by itself.
class ChatPageScaffold extends StatelessWidget {
  /// The page around [child].
  const ChatPageScaffold({required this.child, super.key});

  /// The whole of the page.
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarContrastEnforced: false,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemStatusBarContrastEnforced: false,
    ),
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      body: ChatSurface(child: child),
    ),
  );
}
