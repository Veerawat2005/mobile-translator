import 'package:flutter/material.dart';
import '../screens/home_screen.dart';
import '../screens/translate_screen.dart';
import '../screens/history_screen.dart';
import '../screens/settings_screen.dart';

/// โครงหลักของแอปหลัง Splash: ควบคุมแท็บล่าง 4 แท็บ
/// ใช้ IndexedStack เพื่อคงสถานะของแต่ละหน้าไว้ (เช่น กล้องไม่ต้อง reinit ทุกครั้งที่สลับแท็บ)
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 1; // เปิดมาที่หน้า "แปลภาษามือ" เป็นค่าเริ่มต้น เพราะเป็นฟีเจอร์หลัก

  final _pages = const [
    HomeScreen(),
    TranslateScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

  void _onTabTapped(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TabNavigator(
        goToTab: _onTabTapped,
        child: IndexedStack(index: _currentIndex, children: _pages),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'หน้าแรก',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.sign_language_outlined),
            activeIcon: Icon(Icons.sign_language),
            label: 'แปลภาษามือ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_outlined),
            activeIcon: Icon(Icons.history),
            label: 'ประวัติ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            activeIcon: Icon(Icons.settings),
            label: 'ตั้งค่า',
          ),
        ],
      ),
    );
  }
}

/// helper สำหรับให้หน้าอื่น (เช่น Home) สั่งสลับแท็บของ AppShell ได้
/// โดยส่งผ่าน InheritedWidget อย่างง่าย
class TabNavigator extends InheritedWidget {
  final void Function(int index) goToTab;

  const TabNavigator({super.key, required this.goToTab, required super.child});

  static TabNavigator? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<TabNavigator>();
  }

  @override
  bool updateShouldNotify(TabNavigator oldWidget) => false;
}
