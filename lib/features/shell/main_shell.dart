import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../dashboard/dashboard_screen.dart';
import '../learning/learning_screen.dart';
import '../reminder/reminder_screen.dart';
import '../wallpaper_config/wallpaper_config_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  bool _navVisible = true;
  Timer? _restoreTimer;

  static const List<(String title, String subtitle)> _tabHeaders = [
    ('NihongoPace', 'Belajar Jepang Mandiri • N5–N1'),
    ('Sesi Belajar', 'SRS Flashcard & Kuis Gamifikasi'),
    ('Pengingat Harian', 'Jadwal Belajar Offline 24 Jam'),
    ('Layar Kunci Kanji', 'Borderless Monokrom • Kanji & Kotoba'),
  ];

  @override
  void dispose() {
    _restoreTimer?.cancel();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    // Abaikan scroll horizontal (seperti carousel / chip row)
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      if (delta.abs() > 1.5) {
        _restoreTimer?.cancel();
        if (_navVisible) {
          setState(() => _navVisible = false);
        }
      }
    } else if (notification is ScrollEndNotification) {
      _restoreTimer?.cancel();
      _restoreTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted && !_navVisible) {
          setState(() => _navVisible = true);
        }
      });
    }
    return false;
  }

  void _selectTab(int index) {
    _restoreTimer?.cancel();
    if (!_navVisible) {
      setState(() => _navVisible = true);
    }
    ref.read(activeTabProvider.notifier).state = index;
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = ref.watch(activeTabProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final c = AppColors.of(context);
    final (title, subtitle) = _tabHeaders[activeTab.clamp(0, 3)];

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 19,
                color: c.text,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => ref.read(appThemeModeProvider.notifier).toggle(),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Icon(
                  themeMode == ThemeMode.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  size: 19,
                  color: c.navIconActive,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: IndexedStack(
              index: activeTab,
              children: const [
                DashboardScreen(embedded: true),
                LearningScreen(embedded: true),
                ReminderScreen(embedded: true),
                WallpaperConfigScreen(embedded: true),
              ],
            ),
          ),
          // Instagram-style auto-hide monochrome bottom navigation bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              offset: _navVisible ? Offset.zero : const Offset(0, 1.15),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _navVisible ? 1.0 : 0.0,
                child: IgnorePointer(
                  ignoring: !_navVisible,
                  child: _MonochromeBottomBar(
                    activeIndex: activeTab,
                    onSelect: _selectTab,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonochromeBottomBar extends StatelessWidget {
  final int activeIndex;
  final ValueChanged<int> onSelect;

  const _MonochromeBottomBar({
    required this.activeIndex,
    required this.onSelect,
  });

  static const List<(String label, IconData icon, IconData activeIcon)> _items = [
    ('Beranda', Icons.home_outlined, Icons.home_rounded),
    ('Belajar', Icons.menu_book_outlined, Icons.menu_book_rounded),
    ('Pengingat', Icons.notifications_outlined, Icons.notifications_rounded),
    ('Wallpaper', Icons.wallpaper_outlined, Icons.wallpaper_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: c.navBg,
        border: Border(top: BorderSide(color: c.border, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        height: 64,
        child: Row(
          children: List.generate(_items.length, (i) {
            final (label, icon, activeIcon) = _items[i];
            final selected = i == activeIndex;
            final color = selected ? c.navIconActive : c.navIconInactive;

            return Expanded(
              child: InkWell(
                onTap: () => onSelect(i),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (selected)
                      Positioned(
                        top: 0,
                        child: Container(
                          width: 28,
                          height: 2.5,
                          decoration: BoxDecoration(
                            color: c.navIconActive,
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          selected ? activeIcon : icon,
                          size: 22,
                          color: color,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
