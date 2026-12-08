import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// หน้าที่ 5: Settings Screen
/// ตั้งค่าการแปล (ความไว, ภาษาที่แปลออก, การอ่านออกเสียง), บัญชีผู้ใช้, และข้อมูลแอป
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _speakAloud = true;
  bool _vibrateOnDetect = false;
  bool _saveHistory = true;
  double _sensitivity = 0.7;
  String _outputLanguage = 'ไทย';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(gradient: AppColors.brandGradient),
        ),
        title: const Text('ตั้งค่า'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          _buildProfileCard(),
          _sectionLabel('การแปล'),
          _buildSensitivityTile(),
          _buildDropdownTile(),
          _switchTile(
            icon: Icons.volume_up_rounded,
            title: 'อ่านข้อความออกเสียง',
            subtitle: 'พูดคำแปลออกลำโพงอัตโนมัติ',
            value: _speakAloud,
            onChanged: (v) => setState(() => _speakAloud = v),
          ),
          _switchTile(
            icon: Icons.vibration_rounded,
            title: 'สั่นเมื่อจับท่ามือได้',
            subtitle: 'สั่นเบาๆ ทุกครั้งที่ตรวจพบคำใหม่',
            value: _vibrateOnDetect,
            onChanged: (v) => setState(() => _vibrateOnDetect = v),
          ),
          _sectionLabel('ข้อมูลและความเป็นส่วนตัว'),
          _switchTile(
            icon: Icons.save_outlined,
            title: 'บันทึกประวัติการแปลอัตโนมัติ',
            subtitle: 'เก็บบทสนทนาไว้ในแท็บประวัติ',
            value: _saveHistory,
            onChanged: (v) => setState(() => _saveHistory = v),
          ),
          _navTile(
            icon: Icons.delete_sweep_outlined,
            title: 'ล้างประวัติทั้งหมด',
            color: AppColors.danger,
            onTap: () => _confirmClearHistory(context),
          ),
          _sectionLabel('เกี่ยวกับแอป'),
          _navTile(icon: Icons.info_outline_rounded, title: 'เกี่ยวกับ มือคุย', onTap: () {}),
          _navTile(icon: Icons.description_outlined, title: 'นโยบายความเป็นส่วนตัว', onTap: () {}),
          _navTile(icon: Icons.star_outline_rounded, title: 'ให้คะแนนแอป', onTap: () {}),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text('เวอร์ชัน 0.1.0 (MVP)',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.primaryDark,
              child: Icon(Icons.person, color: Colors.white),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ผู้ใช้งาน', style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 2),
                  Text('แก้ไขโปรไฟล์ของคุณ',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSensitivityTile() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, size: 20, color: AppColors.primaryDark),
              const SizedBox(width: 12),
              const Expanded(child: Text('ความไวในการตรวจจับท่ามือ')),
              Text('${(_sensitivity * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ],
          ),
          Slider(
            value: _sensitivity,
            activeColor: AppColors.primaryDark,
            onChanged: (v) => setState(() => _sensitivity = v),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownTile() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.translate_rounded, size: 20, color: AppColors.primaryDark),
          const SizedBox(width: 12),
          const Expanded(child: Text('ภาษาที่แสดงผล')),
          DropdownButton<String>(
            value: _outputLanguage,
            underline: const SizedBox(),
            items: ['ไทย', 'English']
                .map((lang) => DropdownMenuItem(value: lang, child: Text(lang)))
                .toList(),
            onChanged: (v) => setState(() => _outputLanguage = v ?? _outputLanguage),
          ),
        ],
      ),
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      activeColor: AppColors.primaryDark,
      secondary: Icon(icon, color: AppColors.primaryDark),
      title: Text(title, style: const TextStyle(fontSize: 14.5)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _navTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? color,
  }) {
    return ListTile(
      leading: Icon(icon, color: color ?? AppColors.primaryDark),
      title: Text(title, style: TextStyle(fontSize: 14.5, color: color)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      onTap: onTap,
    );
  }

  void _confirmClearHistory(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ล้างประวัติทั้งหมด?'),
        content: const Text('การลบนี้ไม่สามารถย้อนกลับได้'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('ยกเลิก')),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ลบ', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
  }
}
