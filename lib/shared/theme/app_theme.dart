/// App Theme Configuration
///
/// Defines the light and dark themes for WinPermit.

import 'package:fluent_ui/fluent_ui.dart';

class AppTheme {
  // Modern brand colors
  static const Color primaryColor = Color(0xFF0066CC);
  static const Color accentColor = Color(0xFF0055AA);
  static const Color successColor = Color(0xFF28A745);
  static const Color warningColor = Color(0xFFFFA500);
  static const Color errorColor = Color(0xFFDC3545);
  static const Color infoColor = Color(0xFF17A2B8);

  // Permission type colors
  static const Color allowColor = Color(0xFF28A745);
  static const Color denyColor = Color(0xFFDC3545);
  static const Color inheritedColor = Color(0xFF6C757D);

  /// Light theme - Clean and modern
  static FluentThemeData light() {
    return FluentThemeData(
      brightness: Brightness.light,
      accentColor: AccentColor.swatch({
        'normal': primaryColor,
        'dark': accentColor,
        'darker': const Color(0xFF004499),
        'darkest': const Color(0xFF003377),
        'light': const Color(0xFF3388DD),
        'lighter': const Color(0xFF66AAEE),
        'lightest': const Color(0xFF99CCFF),
      }),
      scaffoldBackgroundColor: const Color(0xFFF8F9FA),
      cardColor: Colors.white,
      menuColor: Colors.white,
      visualDensity: VisualDensity.comfortable,
      navigationPaneTheme: NavigationPaneThemeData(
        backgroundColor: const Color(0xFFFFFFFF),
        highlightColor: primaryColor.withValues(alpha: 0.08),
      ),
      typography: const Typography.raw(
        caption: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
        body: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
        bodyStrong: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
        subtitle: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        title: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
        titleLarge: TextStyle(fontSize: 40, fontWeight: FontWeight.w600),
        display: TextStyle(fontSize: 68, fontWeight: FontWeight.w600),
      ),
    );
  }

  /// Dark theme - Modern dark mode
  static FluentThemeData dark() {
    return FluentThemeData(
      brightness: Brightness.dark,
      accentColor: AccentColor.swatch({
        'normal': const Color(0xFF4DA6FF),
        'dark': const Color(0xFF66B3FF),
        'darker': const Color(0xFF80C0FF),
        'darkest': const Color(0xFF99CCFF),
        'light': primaryColor,
        'lighter': accentColor,
        'lightest': const Color(0xFF004499),
      }),
      scaffoldBackgroundColor: const Color(0xFF1A1A1A),
      cardColor: const Color(0xFF2D2D2D),
      menuColor: const Color(0xFF2D2D2D),
      visualDensity: VisualDensity.comfortable,
      navigationPaneTheme: NavigationPaneThemeData(
        backgroundColor: const Color(0xFF202020),
        highlightColor: const Color(0xFF4DA6FF).withValues(alpha: 0.15),
      ),
      typography: const Typography.raw(
        caption: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
        body: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
        bodyStrong: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
        subtitle: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        title: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
        titleLarge: TextStyle(fontSize: 40, fontWeight: FontWeight.w600),
        display: TextStyle(fontSize: 68, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Extension methods for theme colors
extension ThemeColorExtensions on BuildContext {
  /// Get permission type color
  Color permissionColor(bool isAllow) {
    return isAllow ? AppTheme.allowColor : AppTheme.denyColor;
  }

  /// Get inherited indicator color
  Color get inheritedColor => AppTheme.inheritedColor;
}
