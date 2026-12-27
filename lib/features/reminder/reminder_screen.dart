import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../learning/learning_screen.dart';

class ReminderScreen extends ConsumerStatefulWidget {
  const ReminderScreen({super.key});

  @override
  ConsumerState<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends ConsumerState<ReminderScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _masterEnabled = true;
  List<DailyReminderSlot> _slots = const [];

  static const List<(String, int, int)> _presets = [
    ('Pagi 07:00', 7, 0),
    ('Siang 12:30', 12, 30),
    ('Malam 20:00', 20, 0),
    ('Tidur 21:30', 21, 30),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await NotificationService.loadSettings();
    if (!mounted) return;
    setState(() {
      _masterEnabled = settings.masterEnabled;
      _slots = List<DailyReminderSlot>.from(settings.slots);
      _loading = false;
    });
  }

  Future<void> _persist({String? feedback}) async {
    setState(() => _saving = true);
    final settings = ReminderSettings(
      masterEnabled: _masterEnabled,
      slots: _slots,
    );
    await NotificationService.saveAndApplySettings(settings);
    if (!mounted) return;
    setState(() => _saving = false);

    if (feedback != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(feedback),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _pickTimeForSlot(int index) async {
    final current = _slots[index];
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;

    setState(() {
      _slots[index] = current.copyWith(
        hour: picked.hour,
        minute: picked.minute,
        enabled: true,
      );
      _slots.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    });
    await _persist(
      feedback:
          'Jadwal diperbarui ke ${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}',
    );
  }

  Future<void> _addSlot({int? hour, int? minute}) async {
    int h = hour ?? 8;
    int m = minute ?? 0;

    if (hour == null || minute == null) {
      final picked = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 8, minute: 0),
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child ?? const SizedBox.shrink(),
          );
        },
      );
      if (picked == null) return;
      h = picked.hour;
      m = picked.minute;
    }

    final exists = _slots.any((s) => s.hour == h && s.minute == m);
    if (exists) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam pengingat tersebut sudah ada.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final nextId = _slots.isEmpty
        ? 1001
        : _slots.map((s) => s.id).reduce((a, b) => a > b ? a : b) + 1;

    setState(() {
      _slots.add(DailyReminderSlot(id: nextId, hour: h, minute: m, enabled: true));
      _slots.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    });
    await _persist(
      feedback:
          'Jadwal ${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} ditambahkan',
    );
  }

  Future<void> _removeSlot(int index) async {
    if (_slots.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimal harus ada 1 jadwal pengingat harian.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final removed = _slots[index];
    setState(() => _slots.removeAt(index));
    await _persist(feedback: 'Jadwal ${removed.formatted24h} dihapus');
  }

  Future<void> _sendTestNotification() async {
    await NotificationService.showTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notifikasi tes dikirim! Cek panel notifikasi Android.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedLevel = ref.watch(selectedLevelProvider);
    final statsAsync = ref.watch(userStatsProvider);
    final streakDays = statsAsync.valueOrNull?.streakDays ?? 0;
    final previewTime = _slots.isNotEmpty ? _slots.first.formatted24h : '20:00';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pengingat Harian',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Master Switch Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1E24),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0x2AE06351),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.notifications_active_outlined,
                          color: Color(0xFFE06351),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Aktifkan Pengingat Harian',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tetap berjalan offline meski aplikasi ditutup',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _masterEnabled,
                        activeThumbColor: const Color(0xFFE06351),
                        onChanged: (val) async {
                          setState(() => _masterEnabled = val);
                          await _persist(
                            feedback: val
                                ? 'Pengingat harian diaktifkan'
                                : 'Semua pengingat harian dimatikan',
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Schedule List Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Jadwal Pengingat (24 Jam) • ${_slots.length}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _masterEnabled ? () => _addSlot() : null,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Jam'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Schedule Slot Cards
                ...List.generate(_slots.length, (index) {
                  final slot = _slots[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C1E24),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: (_masterEnabled && slot.enabled)
                            ? const Color(0x44E06351)
                            : Colors.white10,
                      ),
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _masterEnabled
                              ? () => _pickTimeForSlot(index)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  slot.formatted24h,
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w300,
                                    color: (_masterEnabled && slot.enabled)
                                        ? Colors.white
                                        : Colors.white38,
                                  ),
                                ),
                                const Text(
                                  'Setiap hari • Ketuk untuk ubah',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        Switch(
                          value: slot.enabled,
                          activeThumbColor: const Color(0xFFE06351),
                          onChanged: !_masterEnabled
                              ? null
                              : (val) async {
                                  setState(() {
                                    _slots[index] = slot.copyWith(enabled: val);
                                  });
                                  await _persist();
                                },
                        ),
                        if (_slots.length > 1)
                          IconButton(
                            tooltip: 'Hapus jadwal',
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: Colors.white54,
                            ),
                            onPressed: () => _removeSlot(index),
                          ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 10),

                // Quick Presets
                const Text(
                  'Preset Cepat',
                  style: TextStyle(fontSize: 13, color: Colors.white60),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _presets.map((preset) {
                    final (label, h, m) = preset;
                    final alreadyAdded =
                        _slots.any((s) => s.hour == h && s.minute == m);
                    return ActionChip(
                      backgroundColor: alreadyAdded
                          ? const Color(0x2AE06351)
                          : const Color(0xFF1C1E24),
                      side: BorderSide(
                        color: alreadyAdded
                            ? const Color(0xFFE06351)
                            : Colors.white12,
                      ),
                      label: Text(
                        alreadyAdded ? '✓ $label' : '+ $label',
                        style: TextStyle(
                          fontSize: 12,
                          color: alreadyAdded
                              ? const Color(0xFFFF9B8C)
                              : Colors.white70,
                        ),
                      ),
                      onPressed: _masterEnabled
                          ? () => _addSlot(hour: h, minute: m)
                          : null,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),

                // Android Notification Preview Card
                const Text(
                  'Preview Notifikasi Android',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF23262E),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'NihongoPace • Pengingat Belajar',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF9B8C),
                            ),
                          ),
                          Text(
                            previewTime,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white54,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Waktunya 5 menit latihan $selectedLevel!',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Jaga streak $streakDays harimu. Ketuk tombol cepat di bawah untuk langsung buka sesi belajar.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0x2AE06351),
                              foregroundColor: const Color(0xFFFF9B8C),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LearningScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              'Mulai Belajar',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Test Notification Button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _sendTestNotification,
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: const Text(
                      'Kirim Notifikasi Tes Sekarang',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
