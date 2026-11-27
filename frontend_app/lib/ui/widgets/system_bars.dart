import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Paints the safe areas behind Android's transparent system bars.
/// Keeping the Navigator inside SafeArea also prevents route AppBars from
/// overriding the status bar style at the top edge of the window.
class SystemBars extends StatelessWidget {
  const SystemBars({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final background = isDark ? const Color(0xFF121212) : Colors.white;
    final icons = isDark ? Brightness.light : Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: brightness,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: icons,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(
        color: background,
        child: SafeArea(child: child),
      ),
    );
  }
}
