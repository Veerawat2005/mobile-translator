import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// หน้าที่ 4: History Screen
/// รวมประวัติประโยคที่แปลไว้ก่อนหน้า จัดกลุ่มตามวัน พร้อมค้นหาและลบ
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryEntry {
  final String text;
  final String time;
  final double confidence;
  _HistoryEntry(this.text, this.time, this.confidence);
}

class _HistoryScreenState extends State<HistoryScreen> {
  final Map<String, List<_HistoryEntry>> _history = {
    'วันนี้': [
      _HistoryEntry('สวัสดีครับ วันนี้อากาศดีมาก', '14:32', 0.95),
      _HistoryEntry('ขอบคุณครับที่ช่วยเหลือ', '13:10', 0.91),
      _HistoryEntry('ผมชื่ออะไร ยินดีที่ได้รู้จัก', '10:05', 0.88),
    ],
    'เมื่อวาน': [
      _HistoryEntry('ขอน้ำเปล่าหนึ่งแก้วครับ', '19:45', 0.93),
      _HistoryEntry('พรุ่งนี้เจอกันกี่โมง', '09:20', 0.90),
    ],
  };

  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filteredKeys = _history.keys.where((day) {
      if (_query.isEmpty) return true;
      return _history[day]!
          .any((e) => e.text.toLowerCase().contains(_query.toLowerCase()));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(gradient: AppColors.brandGradient),
        ),
        title: const Text('ประวัติการแปล'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ค้นหาในประวัติ...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.surfaceMuted,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: filteredKeys.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: filteredKeys.length,
                    itemBuilder: (context, dayIndex) {
                      final day = filteredKeys[dayIndex];
                      final entries = _history[day]!
                          .where((e) => _query.isEmpty ||
                              e.text.toLowerCase().contains(_query.toLowerCase()))
                          .toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                            child: Text(
                              day,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          ...entries.map((e) => _buildHistoryCard(day, e)),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(String day, _HistoryEntry entry) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Dismissible(
        key: ValueKey('${day}_${entry.time}_${entry.text}'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
        ),
        onDismissed: (_) {
          setState(() => _history[day]!.remove(entry));
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.surfaceMuted),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.text,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 13, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(entry.time,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                        const SizedBox(width: 12),
                        Icon(Icons.verified_rounded,
                            size: 13, color: AppColors.liveAccent),
                        const SizedBox(width: 4),
                        Text('${(entry.confidence * 100).toStringAsFixed(0)}%',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.liveAccent)),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 18, color: AppColors.textSecondary),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('คัดลอกข้อความแล้ว')),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_outlined, size: 56, color: AppColors.textSecondary.withOpacity(0.5)),
          const SizedBox(height: 12),
          const Text('ไม่พบประวัติที่ค้นหา',
              style: TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
