import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'services/sign_classifier.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SignClassifier.selfTest(); // ชั่วคราว: ตรวจว่าโมเดลโหลดได้ ลบทิ้งภายหลัง
  runApp(const ThaiSignTranslatorApp());
}

/// แอปแปลภาษามือไทยเป็นข้อความแบบเรียลไทม์
/// โครงสร้าง 5 หน้าจอ:
/// 1. SplashScreen    - หน้าเปิดแอป
/// 2. HomeScreen      - หน้าแรก สรุปการใช้งาน + ทางเข้าไปแปล
/// 3. TranslateScreen - หน้าแปลภาษามือแบบเรียลไทม์ (ฟีเจอร์หลัก)
/// 4. HistoryScreen   - ประวัติการแปล
/// 5. SettingsScreen  - ตั้งค่าแอป
class ThaiSignTranslatorApp extends StatelessWidget {
  const ThaiSignTranslatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'มือคุย - Thai Sign Translator',
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
