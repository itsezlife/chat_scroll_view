import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The button that closes a view-once surface; for a message the user got it
/// says that the message goes with it.
class ViewOnceButton extends StatelessWidget {
  /// The button of the surface around it.
  const ViewOnceButton({super.key});

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.button;
    final strings = ChromeStringsScope.viewOnceOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final height = look.height;
    const corners = BorderRadius.all(Radius.circular(64));
    return Semantics(
      button: true,
      child: ChromeInk(
        color: look.pressed,
        borderRadius: corners,
        scale: look.press,
        onTap: once.controller.close,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.brightness == Brightness.dark
                ? look.darkFill
                : look.lightFill,
            borderRadius: corners,
          ),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: look.padding,
              child: Center(
                widthFactor: 1,
                heightFactor: height == null ? 1 : null,
                child: Text(
                  once.request.isIncoming
                      ? strings.closeAndDelete
                      : strings.close,
                  maxLines: 1,
                  style: ChromeTypography.of(
                    context,
                  ).copyWith(color: look.color).merge(look.textStyle),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
