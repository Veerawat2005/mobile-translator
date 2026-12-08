import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// รวม Token ด้านสีและฟอนต์ของแอปไว้ที่เดียว
/// เพื่อให้ทุกหน้าจอเรียกใช้ค่าเดียวกัน ดูเป็นแบรนด์เดียวกันทั้งแอป
class AppColors {
  AppColors._();

  // สีหลักของแบรนด์ (โทนชมพู)
  static const Color primaryDark = Color(0xFFE91E63); // ชมพูเข้ม
  static const Color primaryLight = Color(0xFFFF80AB); // ชมพูอ่อน

  // สีเน้นสถานะ "กำลังแปลแบบเรียลไทม์" (จุด live กระพริบ)
  static const Color liveAccent = Color(0xFF00BFA5); // เขียวมิ้นต์

  // สีพื้นหลังและพื้นผิว
  static const Color background = Color(0xFFFFF8FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFFCE9EF);

  // สีตัวอักษร
  static const Color textPrimary = Color(0xFF241723);
  static const Color textSecondary = Color(0xFF8A7A85);

  // สีแจ้งเตือน/สถานะ
  static const Color warning = Color(0xFFFFA000);
  static const Color danger = Color(0xFFD32F2F);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [primaryLight, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryDark,
        primary: AppColors.primaryDark,
        secondary: AppColors.liveAccent,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.background,
    );

    // Kanit สำหรับหัวข้อ (ตัวหนา บุคลิกชัด) / Sarabun สำหรับเนื้อหา (อ่านง่าย)
    final textTheme = TextTheme(
      displaySmall: GoogleFonts.kanit(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      headlineSmall: GoogleFonts.kanit(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      titleMedium: GoogleFonts.kanit(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimary,
      ),
      bodyLarge: GoogleFonts.sarabun(
        fontSize: 16,
        color: AppColors.textPrimary,
      ),
      bodyMedium: GoogleFonts.sarabun(
        fontSize: 14,
        color: AppColors.textSecondary,
      ),
      labelLarge: GoogleFonts.sarabun(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        titleTextStyle: GoogleFonts.kanit(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: GoogleFonts.kanit(fontWeight: FontWeight.w500, fontSize: 16),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.surfaceMuted, width: 1),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primaryDark,
        unselectedItemColor: AppColors.textSecondary,
        selectedLabelStyle: GoogleFonts.sarabun(fontWeight: FontWeight.w600, fontSize: 12),
        unselectedLabelStyle: GoogleFonts.sarabun(fontSize: 12),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
    );
  }
}
