import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import '../learning/learning_screen.dart';
import '../learning/quiz_generator.dart';
import '../reminder/reminder_screen.dart';
import '../wallpaper_config/wallpaper_config_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  Future<void> _openLearning(
    BuildContext context,
    WidgetRef ref, {
    required String level,
    required LearningTrack track,
    required LearningMode mode,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LearningScreen(
          level: level,
          initialTrack: track,
          initialMode: mode,
        ),
      ),
    );
    refreshLearningProviders(ref, level);
  }

  void _showAllKanjiSheet(
    BuildContext context,
    String level,
    List<KanjiModel> list,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16181D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SearchableCatalogSheet<KanjiModel>(
        title: 'Semua Kanji $level (${list.length})',
        items: list,
        matcher: (k, q) =>
            k.character.contains(q) ||
            k.meaning.toLowerCase().contains(q) ||
            k.kunyomiHiragana.contains(q) ||
            k.onyomiHiragana.contains(q),
        itemBuilder: (k) => ListTile(
          leading: Text(
            k.character,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w300,
              color: Colors.white,
            ),
          ),
          title: Text(k.meaning, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            'Kun: ${k.kunyomiHiragana} • On: ${k.onyomiHiragana}',
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
          trailing: Text(
            k.exampleWord,
            style: const TextStyle(fontSize: 12, color: Color(0xFFFF9B8C)),
          ),
        ),
      ),
    );
  }

  void _showAllGrammarSheet(
    BuildContext context,
    String level,
    List<GrammarModel> list,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16181D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SearchableCatalogSheet<GrammarModel>(
        title: 'Semua Bunpou $level (${list.length})',
        items: list,
        matcher: (g, q) =>
            g.pattern.toLowerCase().contains(q) ||
            g.meaning.toLowerCase().contains(q) ||
            g.structure.toLowerCase().contains(q),
        itemBuilder: (g) => ListTile(
          title: Text(
            g.pattern,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFFFF9B8C),
            ),
          ),
          subtitle: Text(
            '${g.meaning}\n${g.exampleJp}',
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
          isThreeLine: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedLevel = ref.watch(selectedLevelProvider);
    final statsAsync = ref.watch(userStatsProvider);
    final summaryAsync = ref.watch(levelSummaryProvider(selectedLevel));
    final kanjiAsync = ref.watch(kanjiByLevelProvider(selectedLevel));
    final grammarAsync = ref.watch(grammarByLevelProvider(selectedLevel));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'NihongoPace',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
            ),
            Text(
              'Belajar Jepang Mandiri • Offline-First',
              style: TextStyle(fontSize: 12, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Ganti Mode Terang / Gelap',
            icon: Icon(
              ref.watch(appThemeModeProvider) == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () {
              final current = ref.read(appThemeModeProvider);
              ref.read(appThemeModeProvider.notifier).state =
                  current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
            },
          ),
          IconButton(
            tooltip: 'Pengingat Harian',
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ReminderScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Layar Kunci Kanji',
            icon: const Icon(Icons.wallpaper_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WallpaperConfigScreen()),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          refreshLearningProviders(ref, selectedLevel);
          ref.invalidate(kanjiByLevelProvider(selectedLevel));
          ref.invalidate(grammarByLevelProvider(selectedLevel));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // Streak & XP Card
            statsAsync.when(
              data: (stats) => Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1E24),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x2AE06351),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.local_fire_department,
                                    color: Color(0xFFE06351),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${stats.streakDays} Hari',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFFF9B8C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Level ${stats.playerLevel}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${stats.xp} XP',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: Color(0xFFE06351),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: stats.levelProgress,
                        minHeight: 8,
                        backgroundColor: Colors.white12,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFE06351),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${stats.xpInCurrentLevel} / 100 XP menuju Level ${stats.playerLevel + 1}',
                      style: const TextStyle(fontSize: 12, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              loading: () => const SizedBox(
                height: 100,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('Gagal memuat statistik: $e'),
            ),
            const SizedBox(height: 20),

            // Level Selector N5 - N1 (dipisah per kelas, bebas lompat tanpa syarat)
            const Text(
              'Pilih Kelas JLPT (N5 – N1)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            const Text(
              'Dataset dipisah per kelas — bebas lanjut ke N4–N1 meski kelas sebelumnya belum selesai',
              style: TextStyle(fontSize: 11.5, color: Colors.white60),
            ),
            const SizedBox(height: 10),
            Row(
              children: jlptLevels.map((level) {
                final isSelected = level == selectedLevel;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          ref.read(selectedLevelProvider.notifier).state = level,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFE06351)
                              : const Color(0xFF1C1E24),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFE06351)
                                : Colors.white10,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            level,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isSelected ? Colors.white : Colors.white70,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),

            // Summary & Mode Entry Card
            summaryAsync.when(
              data: (summary) => Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1E24),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Materi JLPT ${summary.level}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x224CAF50),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${summary.dueCount} siap diulas',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF81C784),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: 'Kanji',
                            value: '${summary.learnedKanji}/${summary.totalKanji}',
                            icon: Icons.translate,
                            onTap: () => _openLearning(
                              context,
                              ref,
                              level: selectedLevel,
                              track: LearningTrack.kanji,
                              mode: LearningMode.flashcard,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: 'Bunpou',
                            value:
                                '${summary.learnedGrammar}/${summary.totalGrammar}',
                            icon: Icons.menu_book_outlined,
                            onTap: () => _openLearning(
                              context,
                              ref,
                              level: selectedLevel,
                              track: LearningTrack.grammar,
                              mode: LearningMode.flashcard,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFE06351),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => _openLearning(
                              context,
                              ref,
                              level: selectedLevel,
                              track: LearningTrack.kanji,
                              mode: LearningMode.flashcard,
                            ),
                            icon: const Icon(Icons.style_outlined, size: 18),
                            label: const Text(
                              'Flashcard SRS',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: () => _openLearning(
                              context,
                              ref,
                              level: selectedLevel,
                              track: LearningTrack.kanji,
                              mode: LearningMode.quiz,
                            ),
                            icon: const Icon(Icons.quiz_outlined, size: 18),
                            label: const Text(
                              'Kuis',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              loading: () => const SizedBox(
                height: 140,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => Text('Gagal memuat ringkasan: $e'),
            ),
            const SizedBox(height: 22),

            // Kanji Preview (12 items + View All modal for smooth N1 performance)
            kanjiAsync.when(
              data: (kanjiList) {
                final preview = kanjiList.take(12).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Kanji $selectedLevel (${kanjiList.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              _showAllKanjiSheet(context, selectedLevel, kanjiList),
                          child: const Text('Lihat Semua'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: preview.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 1.0,
                      ),
                      itemBuilder: (_, i) {
                        final k = preview[i];
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1C1E24),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white10),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                k.character,
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w300,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                k.meaning,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                k.kunyomiHiragana != '-'
                                    ? k.kunyomiHiragana
                                    : k.onyomiHiragana,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error memuat Kanji: $e'),
            ),
            const SizedBox(height: 20),

            // Grammar Preview (5 items + View All modal)
            grammarAsync.when(
              data: (grammarList) {
                final preview = grammarList.take(5).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pola Kalimat $selectedLevel (${grammarList.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _showAllGrammarSheet(
                            context,
                            selectedLevel,
                            grammarList,
                          ),
                          child: const Text('Lihat Semua'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...preview.map((g) {
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C1E24),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.pattern,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFFF9B8C),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              g.meaning,
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              g.exampleJp,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error memuat Bunpou: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF14161B),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFFE06351)),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchableCatalogSheet<T> extends StatefulWidget {
  final String title;
  final List<T> items;
  final bool Function(T item, String query) matcher;
  final Widget Function(T item) itemBuilder;

  const _SearchableCatalogSheet({
    required this.title,
    required this.items,
    required this.matcher,
    required this.itemBuilder,
  });

  @override
  State<_SearchableCatalogSheet<T>> createState() =>
      _SearchableCatalogSheetState<T>();
}

class _SearchableCatalogSheetState<T> extends State<_SearchableCatalogSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.items
        : widget.items.where((item) => widget.matcher(item, q)).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (_, scrollController) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${filtered.length} hasil',
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari karakter, arti, atau bacaan...',
                prefixIcon: const Icon(Icons.search, size: 18),
                filled: true,
                fillColor: const Color(0xFF1C1E24),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              controller: scrollController,
              itemCount: filtered.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 1, color: Colors.white10),
              itemBuilder: (_, index) => widget.itemBuilder(filtered[index]),
            ),
          ),
        ],
      ),
    );
  }
}
