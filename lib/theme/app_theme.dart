import 'package:material_ui/material_ui.dart';

class AppColors {
  static const brand = Color(0xFFF7921F);
  static const brandDeep = Color(0xFFE1710E);
  static const brandSoft = Color(0xFFFFF3E2);
  static const brandTint = Color(0xFFFFF9F2);
  static const ink = Color(0xFF0D1526);
  static const inkSoft = Color(0xFF344054);
  static const muted = Color(0xFF667085);
  static const faint = Color(0xFF98A2B3);
  static const line = Color(0xFFE9ECF2);
  static const bg = Color(0xFFF6F7FA);
  static const surface = Color(0xFFFFFFFF);
  static const success = Color(0xFF0E9F6E);
  static const successSoft = Color(0xFFE6F7F0);
  static const warning = Color(0xFFF79009);
  static const warningSoft = Color(0xFFFFF5E6);
  static const yellow = Color(0xFFEAB308);
  static const danger = Color(0xFFEF4444);
  static const dangerSoft = Color(0xFFFEEBEB);
  static const info = Color(0xFF2E90FA);
  static const infoSoft = Color(0xFFEAF4FF);
  static const violet = Color(0xFF7A5AF8);
  static const violetSoft = Color(0xFFF2EEFF);
  static const teal = Color(0xFF0E9384);
  static const tealSoft = Color(0xFFE4F7F4);
  static const rose = Color(0xFFF63D68);
  static const roseSoft = Color(0xFFFFE9EF);
  static const sky = Color(0xFF0BA5EC);
  static const skySoft = Color(0xFFE7F5FE);
  static const sidebar = Color(0xFF0C1322);
  static const sidebarSoft = Color(0xFF19233C);
  static const sidebarTop = Color(0xFF0A1424);
  static const sidebarBottom = Color(0xFF11203A);
}

class AppRadius {
  static const card = 20.0;
  static const field = 12.0;
  static const button = 12.0;
  static const pill = 999.0;
}

class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0A101828), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x08101828), blurRadius: 18, offset: Offset(0, 8)),
  ];
  static const lifted = [
    BoxShadow(color: Color(0x14101828), blurRadius: 28, offset: Offset(0, 14)),
  ];
  static const brand = [
    BoxShadow(color: Color(0x40F7921F), blurRadius: 18, offset: Offset(0, 8)),
  ];
}

/// App type scale. Micro labels are uppercase + bold, headings tight.
class T {
  static const font = 'Plus Jakarta Sans';

  static const display = TextStyle(
    fontFamily: font,
    fontSize: 32,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
    color: AppColors.ink,
  );
  static const hero = TextStyle(
    fontFamily: font,
    fontSize: 40,
    height: 1.1,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.4,
    color: AppColors.ink,
  );
  static const h1 = TextStyle(
    fontFamily: font,
    fontSize: 22,
    height: 1.25,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: AppColors.ink,
  );
  static const h2 = TextStyle(
    fontFamily: font,
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.ink,
  );
  static const h3 = TextStyle(
    fontFamily: font,
    fontSize: 14.5,
    height: 1.35,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: AppColors.ink,
  );
  static const body = TextStyle(
    fontFamily: font,
    fontSize: 13.5,
    height: 1.55,
    fontWeight: FontWeight.w400,
    color: AppColors.inkSoft,
  );
  static const bodySm = TextStyle(
    fontFamily: font,
    fontSize: 12.5,
    height: 1.5,
    fontWeight: FontWeight.w400,
    color: AppColors.muted,
  );
  static const label = TextStyle(
    fontFamily: font,
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w600,
    color: AppColors.inkSoft,
  );
  static const micro = TextStyle(
    fontFamily: font,
    fontSize: 10.5,
    height: 1.35,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.3,
    color: AppColors.faint,
  );
  static const number = TextStyle(
    fontFamily: font,
    fontSize: 25,
    height: 1.1,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    color: AppColors.ink,
  );
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.brand,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.brand,
        onPrimary: Colors.white,
        secondary: AppColors.ink,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        error: AppColors.danger,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: T.font,
    scaffoldBackgroundColor: AppColors.bg,
    visualDensity: VisualDensity.standard,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: T.font,
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    splashFactory: InkRipple.splashFactory,
    dividerTheme: const DividerThemeData(
      color: AppColors.line,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      hintStyle: T.bodySm.copyWith(color: AppColors.faint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: const BorderSide(color: AppColors.brand, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
      ),
      errorStyle: T.bodySm.copyWith(color: AppColors.danger, fontSize: 11.5),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 350),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: T.bodySm.copyWith(color: Colors.white, fontSize: 11.5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(8),
      thumbColor: WidgetStatePropertyAll(
        AppColors.faint.withValues(alpha: 0.5),
      ),
    ),
  );
}
