import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import '../learning/learning_screen.dart';
import '../learning/quiz_generator.dart';

class DashboardScreen extends ConsumerWidget {
  final bool embedded;

  const DashboardScreen({super.key, this.embedded = false});

  static const Map<String, int> _levelKanjiCounts = {
    'N5': 80,
    'N4': 166,
    'N3': 372,
    'N2': 368,
    'N1': 1397,
  };

  static const Map<String, String?> _nextLevelMap = {
    'N5': 'N4',
    'N4': 'N3',
    'N3': 'N2',
    'N2': 'N1',
    'N1': null,
  };

  Future<void> _openLearning(
    BuildContext context,
    WidgetRef ref, {
    required String level,
    required LearningTrack track,
    required LearningMode mode,
  }) async {
    ref.read(selectedLevelProvider.notifier).state = level;
    if (embedded && track == LearningTrack.kanji && mode == LearningMode.flashcard) {
      ref.read(activeTabProvider.notifier).state = 1;
      return;
    }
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
    final c = AppColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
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
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w300,
              color: c.text,
            ),
          ),
          title: Text(
            k.meaning,
            style: TextStyle(fontWeight: FontWeight.w600, color: c.text),
          ),
          subtitle: Text(
            'Kun: ${k.kunyomiHiragana} • On: ${k.onyomiHiragana}',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          trailing: Text(
            k.exampleWord,
            style: TextStyle(fontSize: 12, color: c.accentText),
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
    final c = AppColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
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
            style: TextStyle(fontWeight: FontWeight.w700, color: c.accentText),
          ),
          subtitle: Text(
            '${g.meaning}\n${g.exampleJp}',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          isThreeLine: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final selectedLevel = ref.watch(selectedLevelProvider);
    final statsAsync = ref.watch(userStatsProvider);
    final summaryAsync = ref.watch(levelSummaryProvider(selectedLevel));
    final kanjiAsync = ref.watch(kanjiByLevelProvider(selectedLevel));
    final grammarAsync = ref.watch(grammarByLevelProvider(selectedLevel));
    final nextLevel = _nextLevelMap[selectedLevel];
    final nextKanjiAsync =
        nextLevel != null ? ref.watch(kanjiByLevelProvider(nextLevel)) : null;

    final body = RefreshIndicator(
      onRefresh: () async {
        refreshLearningProviders(ref, selectedLevel);
        ref.invalidate(kanjiByLevelProvider(selectedLevel));
        ref.invalidate(grammarByLevelProvider(selectedLevel));
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, embedded ? 96 : 28),
        children: [
          // 1. Streak & XP Card
          statsAsync.when(
            data: (stats) => _CardBox(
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
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.local_fire_department_rounded,
                                  color: c.accent,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${stats.streakDays} Hari Streak',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: c.accentText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Lv. ${stats.playerLevel}',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: c.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${stats.xp} XP',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: c.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: stats.levelProgress,
                      minHeight: 8,
                      backgroundColor: c.surface2,
                      valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${stats.xpInCurrentLevel} / 100 XP menuju Level ${stats.playerLevel + 1}',
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
            ),
            loading: () => const SizedBox(
              height: 92,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (e, _) => Text('Gagal memuat statistik: $e'),
          ),
          const SizedBox(height: 14),

          // 2. Pilih Kelas JLPT (N5 - N1 terpisah, bebas lompat)
          _CardBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih Kelas JLPT (N5 – N1)',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Materi dipisahkan per kelas — bebas lanjut ke kelas mana saja tanpa harus menamatkan N5 dulu.',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: jlptLevels.map((level) {
                    final isSelected = level == selectedLevel;
                    final count = _levelKanjiCounts[level] ?? 0;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => ref
                              .read(selectedLevelProvider.notifier)
                              .state = level,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected ? c.accent : c.surface2,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: isSelected ? c.accent : c.border,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  level,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected ? Colors.white : c.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$count',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color:
                                        isSelected ? Colors.white70 : c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Ringkasan Kelas Aktif
          summaryAsync.when(
            data: (summary) => _CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kelas JLPT ${summary.level}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: c.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${summary.learnedKanji}/${summary.totalKanji} Kanji • ${summary.learnedGrammar}/${summary.totalGrammar} Bunpou',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: c.successSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Terbuka Bebas',
                          style: TextStyle(
                            fontSize: 11,
                            color: c.success,
                            fontWeight: FontWeight.w700,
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
                            backgroundColor: c.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          onPressed: () => _openLearning(
                            context,
                            ref,
                            level: selectedLevel,
                            track: LearningTrack.kanji,
                            mode: LearningMode.flashcard,
                          ),
                          icon: const Icon(Icons.style_outlined, size: 17),
                          label: Text(
                            'Flashcard $selectedLevel',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.text,
                            side: BorderSide(color: c.borderStrong),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          onPressed: () => _openLearning(
                            context,
                            ref,
                            level: selectedLevel,
                            track: LearningTrack.kanji,
                            mode: LearningMode.quiz,
                          ),
                          icon: const Icon(Icons.quiz_outlined, size: 17),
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
              height: 120,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (e, _) => Text('Gagal memuat ringkasan: $e'),
          ),

          // 4. Preview Lanjut ke Kelas Berikutnya (mis. N5 -> N4 meski N5 belum selesai)
          if (nextLevel != null && nextKanjiAsync != null) ...[
            const SizedBox(height: 14),
            nextKanjiAsync.when(
              data: (nextList) {
                final sample4 = nextList.take(4).toList();
                return _CardBox(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mau langsung lanjut ke $nextLevel?',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Bisa mulai belajar $nextLevel (${nextList.length} Kanji) walau $selectedLevel belum selesai.',
                                  style: TextStyle(fontSize: 11.5, color: c.muted),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              nextLevel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c.accentText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: sample4.map((k) {
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () => ref
                                    .read(selectedLevelProvider.notifier)
                                    .state = nextLevel,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surface2,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: c.border),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        k.character,
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w300,
                                          color: c.text,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        k.meaning,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: c.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.text,
                            side: BorderSide(color: c.borderStrong),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => ref
                              .read(selectedLevelProvider.notifier)
                              .state = nextLevel,
                          child: Text('Buka Kelas $nextLevel Sekarang →'),
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],

          const SizedBox(height: 16),

          // 5. Kanji Preview Grid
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
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            _showAllKanjiSheet(context, selectedLevel, kanjiList),
                        child: Text(
                          'Lihat Semua',
                          style: TextStyle(color: c.accentText),
                        ),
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
                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openLearning(
                          context,
                          ref,
                          level: selectedLevel,
                          track: LearningTrack.kanji,
                          mode: LearningMode.flashcard,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                k.character,
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w300,
                                  color: c.text,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                k.meaning,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                k.kunyomiHiragana != '-'
                                    ? k.kunyomiHiragana
                                    : k.onyomiHiragana,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10.5, color: c.muted),
                              ),
                            ],
                          ),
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
          const SizedBox(height: 18),

          // 6. Grammar Preview
          grammarAsync.when(
            data: (grammarList) {
              final preview = grammarList.take(4).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Pola Kalimat $selectedLevel (${grammarList.length})',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showAllGrammarSheet(
                          context,
                          selectedLevel,
                          grammarList,
                        ),
                        child: Text(
                          'Lihat Semua',
                          style: TextStyle(color: c.accentText),
                        ),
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
                        color: c.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.pattern,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: c.accentText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            g.meaning,
                            style: TextStyle(fontSize: 13, color: c.text),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            g.exampleJp,
                            style: TextStyle(fontSize: 12, color: c.muted),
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
    );

    if (embedded) return body;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: const Text('NihongoPace')),
      body: body,
    );
  }
}

class _CardBox extends StatelessWidget {
  final Widget child;
  const _CardBox({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: child,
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
    final c = AppColors.of(context);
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
              color: c.borderStrong,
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
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                Text(
                  '${filtered.length} hasil',
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: TextField(
              style: TextStyle(color: c.text),
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari karakter, arti, atau bacaan...',
                hintStyle: TextStyle(color: c.muted),
                prefixIcon: Icon(Icons.search, size: 18, color: c.muted),
                filled: true,
                fillColor: c.surface2,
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
              separatorBuilder: (_, __) => Divider(height: 1, color: c.border),
              itemBuilder: (_, index) => widget.itemBuilder(filtered[index]),
            ),
          ),
        ],
      ),
    );
  }
}
