import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/db_helper.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/wallpaper_service.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/grammar_model.dart';
import '../../data/models/kanji_model.dart';
import 'quiz_generator.dart';

class LearningScreen extends ConsumerStatefulWidget {
  final String? level;
  final LearningTrack initialTrack;
  final LearningMode initialMode;
  final bool embedded;

  const LearningScreen({
    super.key,
    this.level,
    this.initialTrack = LearningTrack.kanji,
    this.initialMode = LearningMode.flashcard,
    this.embedded = false,
  });

  @override
  ConsumerState<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends ConsumerState<LearningScreen> {
  late String _level;
  late LearningTrack _track;
  late LearningMode _mode;

  bool _loading = true;
  String? _error;

  // Flashcard state
  List<KanjiModel> _kanjiDeck = const [];
  List<GrammarModel> _grammarDeck = const [];
  int _cardIndex = 0;
  bool _isFlipped = false;

  // Quiz state
  List<QuizQuestion> _questions = const [];
  int _questionIndex = 0;
  int? _selectedOption;

  // Session gamification metrics
  int _sessionXp = 0;
  int _correctCount = 0;
  int _answeredCount = 0;
  bool _sessionComplete = false;
  String? _lastFeedback;

  @override
  void initState() {
    super.initState();
    _level = widget.level ?? ref.read(selectedLevelProvider);
    _track = widget.initialTrack;
    _mode = widget.initialMode;
    _loadSession(fromInit: true);
  }

  Future<void> _loadSession({bool fromInit = false}) async {
    void resetFields() {
      _loading = true;
      _error = null;
      _cardIndex = 0;
      _isFlipped = false;
      _questionIndex = 0;
      _selectedOption = null;
      _sessionXp = 0;
      _correctCount = 0;
      _answeredCount = 0;
      _sessionComplete = false;
      _lastFeedback = null;
    }

    if (fromInit) {
      resetFields();
    } else {
      setState(resetFields);
    }

    try {
      final db = DbHelper.instance;
      final useKatakana = ref.read(useKatakanaReadingProvider);

      if (_track == LearningTrack.kanji) {
        var due = await db.getDueKanji(level: _level, limit: 10);
        final allLevel = await db.getKanjiByLevel(_level);
        if (due.isEmpty) {
          due = (List<KanjiModel>.from(allLevel)..shuffle()).take(10).toList();
        }
        final pool = allLevel.length >= 4 ? allLevel : await db.getAllKanji();

        _kanjiDeck = due;
        _questions = QuizGenerator.buildKanjiQuestions(
          targets: due,
          pool: pool,
          useKatakana: useKatakana,
          maxQuestions: 10,
        );
      } else {
        var due = await db.getDueGrammar(level: _level, limit: 10);
        final allLevel = await db.getGrammarByLevel(_level);
        if (due.isEmpty) {
          due = (List<GrammarModel>.from(allLevel)..shuffle()).take(10).toList();
        }
        final pool = allLevel.length >= 4 ? allLevel : await db.getAllGrammar();

        _grammarDeck = due;
        _questions = QuizGenerator.buildGrammarQuestions(
          targets: due,
          pool: pool,
          maxQuestions: 10,
        );
      }

      if (!mounted) return;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat materi belajar: $e';
      });
    }
  }

  Future<void> _rateFlashcard(int quality) async {
    final int itemId;
    final String itemType;
    final int deckLength;

    if (_track == LearningTrack.kanji) {
      itemId = _kanjiDeck[_cardIndex].id;
      itemType = 'kanji';
      deckLength = _kanjiDeck.length;
    } else {
      itemId = _grammarDeck[_cardIndex].id;
      itemType = 'grammar';
      deckLength = _grammarDeck.length;
    }

    final xpGain = quality == 5 ? 20 : (quality >= 3 ? 15 : 5);
    final updated = await DbHelper.instance.recordReview(
      itemId: itemId,
      itemType: itemType,
      quality: quality,
      xpReward: xpGain,
    );

    refreshLearningProviders(ref, _level);

    if (!mounted) return;
    setState(() {
      _sessionXp += xpGain;
      _answeredCount++;
      if (quality >= 3) _correctCount++;
      _lastFeedback =
          '+$xpGain XP • Ulas lagi dalam ${updated.intervalDays} hari';

      if (_cardIndex + 1 >= deckLength) {
        _sessionComplete = true;
      } else {
        _cardIndex++;
        _isFlipped = false;
      }
    });
  }

  Future<void> _selectQuizOption(int optionIndex) async {
    if (_selectedOption != null) return;
    final q = _questions[_questionIndex];
    final isCorrect = optionIndex == q.correctIndex;
    final xpGain = isCorrect ? 15 : 5;

    setState(() {
      _selectedOption = optionIndex;
      _sessionXp += xpGain;
      _answeredCount++;
      if (isCorrect) _correctCount++;
    });

    final updated = await DbHelper.instance.recordReview(
      itemId: q.itemId,
      itemType: q.itemType,
      quality: isCorrect ? 4 : 1,
      xpReward: xpGain,
    );

    refreshLearningProviders(ref, _level);

    if (!mounted) return;
    setState(() {
      _lastFeedback = isCorrect
          ? 'Benar! +$xpGain XP • Jadwal SRS: ${updated.intervalDays} hari'
          : 'Kurang tepat (+$xpGain XP) • Diulang lebih cepat (${updated.intervalDays} hari)';
    });
  }

  void _nextQuestion() {
    if (_questionIndex + 1 >= _questions.length) {
      setState(() => _sessionComplete = true);
    } else {
      setState(() {
        _questionIndex++;
        _selectedOption = null;
        _lastFeedback = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    if (widget.embedded) {
      ref.listen<String>(selectedLevelProvider, (prev, next) {
        if (next != _level) {
          _level = next;
          _loadSession();
        }
      });
    }

    final useKatakana = ref.watch(useKatakanaReadingProvider);
    final totalCount = _mode == LearningMode.flashcard
        ? (_track == LearningTrack.kanji ? _kanjiDeck.length : _grammarDeck.length)
        : _questions.length;
    final currentStep = _mode == LearningMode.flashcard ? _cardIndex : _questionIndex;
    final progress = totalCount == 0
        ? 0.0
        : (_sessionComplete ? 1.0 : (currentStep + 1) / totalCount);

    final mainBody = Column(
      children: [
        if (widget.embedded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: jlptLevels.map((lv) {
                        final selected = lv == _level;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(lv),
                            selected: selected,
                            selectedColor: c.accent,
                            backgroundColor: c.surface,
                            side: BorderSide(
                              color: selected ? c.accent : c.border,
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : c.text,
                            ),
                            onSelected: (_) {
                              ref.read(selectedLevelProvider.notifier).state = lv;
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (_track == LearningTrack.kanji)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      ref.read(useKatakanaReadingProvider.notifier).state =
                          !useKatakana;
                      _loadSession();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.border),
                      ),
                      child: Text(
                        useKatakana ? 'カタカナ' : 'ひらがな',
                        style: TextStyle(fontSize: 11, color: c.text),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '+$_sessionXp XP',
                    style: TextStyle(
                      color: c.accentText,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // Track & Mode Controls
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: _SegmentPair(
                  leftLabel: 'Kanji',
                  rightLabel: 'Bunpou',
                  isLeftSelected: _track == LearningTrack.kanji,
                  onChanged: (isLeft) {
                    final next = isLeft ? LearningTrack.kanji : LearningTrack.grammar;
                    if (next == _track) return;
                    _track = next;
                    _loadSession();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SegmentPair(
                  leftLabel: 'Flashcard',
                  rightLabel: 'Kuis',
                  isLeftSelected: _mode == LearningMode.flashcard,
                  onChanged: (isLeft) {
                    final next = isLeft ? LearningMode.flashcard : LearningMode.quiz;
                    if (next == _mode) return;
                    _mode = next;
                    _loadSession();
                  },
                ),
              ),
            ],
          ),
        ),

          // Progress bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: c.surface2,
                      valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  totalCount == 0
                      ? '0/0'
                      : '${_sessionComplete ? totalCount : currentStep + 1}/$totalCount',
                  style: TextStyle(
                    fontSize: 12,
                    color: c.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Main Content
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : totalCount == 0
                        ? const Center(
                            child: Text('Belum ada materi untuk level ini.'),
                          )
                        : _sessionComplete
                            ? _buildSummaryView()
                            : _mode == LearningMode.flashcard
                                ? _buildFlashcardView(useKatakana)
                                : _buildQuizView(),
          ),
          if (widget.embedded) const SizedBox(height: 76),
        ],
      );

    if (widget.embedded) return mainBody;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'Belajar JLPT $_level',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: c.text,
          ),
        ),
        actions: [
          if (_track == LearningTrack.kanji)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                backgroundColor: c.surface,
                side: BorderSide(color: c.border),
                label: Text(
                  useKatakana ? 'カタカナ' : 'ひらがな',
                  style: TextStyle(fontSize: 12, color: c.text),
                ),
                onPressed: () {
                  ref.read(useKatakanaReadingProvider.notifier).state =
                      !useKatakana;
                  _loadSession();
                },
              ),
            ),
          Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '+$_sessionXp XP',
              style: TextStyle(
                color: c.accentText,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
      body: mainBody,
    );
  }

  Widget _buildFlashcardView(bool useKatakana) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Column(
        children: [
          if (_lastFeedback != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.successSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _lastFeedback!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: c.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _isFlipped = !_isFlipped),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: _isFlipped
                        ? c.accent.withValues(alpha: 0.45)
                        : c.border,
                  ),
                ),
                child: _track == LearningTrack.kanji
                    ? _buildKanjiCardContent(_kanjiDeck[_cardIndex], useKatakana)
                    : _buildGrammarCardContent(_grammarDeck[_cardIndex]),
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (!_isFlipped)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE06351),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => setState(() => _isFlipped = true),
                child: const Text(
                  'Tampilkan Jawaban',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            )
          else
            Column(
              children: [
                const Text(
                  'Nilai ingatanmu (SRS SM-2)',
                  style: TextStyle(fontSize: 12, color: Colors.white54),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _SrsButton(
                      label: 'Lupa',
                      sub: '+5 XP',
                      bg: const Color(0x2CE53935),
                      fg: const Color(0xFFEF9A9A),
                      onTap: () => _rateFlashcard(1),
                    ),
                    const SizedBox(width: 6),
                    _SrsButton(
                      label: 'Sulit',
                      sub: '+15 XP',
                      bg: const Color(0x2CF59E0B),
                      fg: const Color(0xFFFCD34D),
                      onTap: () => _rateFlashcard(3),
                    ),
                    const SizedBox(width: 6),
                    _SrsButton(
                      label: 'Baik',
                      sub: '+15 XP',
                      bg: const Color(0x2C38BDF8),
                      fg: const Color(0xFF7DD3FC),
                      onTap: () => _rateFlashcard(4),
                    ),
                    const SizedBox(width: 6),
                    _SrsButton(
                      label: 'Mudah',
                      sub: '+20 XP',
                      bg: const Color(0x2C22C55E),
                      fg: const Color(0xFF86EFAC),
                      onTap: () => _rateFlashcard(5),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildKanjiCardContent(KanjiModel k, bool useKatakana) {
    final c = AppColors.of(context);
    final kun = useKatakana ? k.kunyomiKatakana : k.kunyomiHiragana;
    final on = useKatakana ? k.onyomiKatakana : k.onyomiHiragana;
    final primaryKana = kun != '-' ? kun.split('・').first : on.split('・').first;
    final romaji =
        primaryKana != '-' ? WallpaperService.kanaToRomaji(primaryKana) : '';

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _isFlipped ? 'JLPT ${k.level} • Jawaban' : 'JLPT ${k.level} • Ketuk untuk balik',
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
        const SizedBox(height: 16),
        Text(
          k.character,
          style: TextStyle(
            fontSize: 88,
            fontWeight: FontWeight.w300,
            height: 1.05,
            color: c.text,
          ),
        ),
        if (_isFlipped) ...[
          const SizedBox(height: 12),
          if (romaji.isNotEmpty)
            Text(
              '$romaji ・ $primaryKana',
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
          const SizedBox(height: 6),
          Text(
            k.meaning,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: c.accentText,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _InfoBox(label: "Kun'yomi", value: kun),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _InfoBox(label: "On'yomi", value: on),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF14161B),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  '${k.exampleWord} (${k.exampleReading})',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  k.exampleMeaning,
                  style: const TextStyle(fontSize: 13, color: Colors.white60),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 20),
          const Text(
            'Ingat arti & cara baca Kanji ini',
            style: TextStyle(fontSize: 13, color: Colors.white54),
          ),
        ],
      ],
    );
  }

  Widget _buildGrammarCardContent(GrammarModel g) {
    return SingleChildScrollView(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _isFlipped ? 'Bunpou ${g.level} • Penjelasan' : 'Bunpou ${g.level} • Ketuk untuk balik',
            style: const TextStyle(fontSize: 12, color: Colors.white54),
          ),
          const SizedBox(height: 28),
          Text(
            g.pattern,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              color: Color(0xFFFF9B8C),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF14161B),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              g.structure,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ),
          if (_isFlipped) ...[
            const SizedBox(height: 20),
            Text(
              g.meaning,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF14161B),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Contoh Kalimat',
                    style: TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    g.exampleJp,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    g.exampleReading,
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    g.exampleId,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 24),
            const Text(
              'Pikirkan arti dan contoh penggunaannya',
              style: TextStyle(fontSize: 13, color: Colors.white54),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuizView() {
    final c = AppColors.of(context);
    final q = _questions[_questionIndex];
    final isAnswered = _selectedOption != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.border),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  q.badge,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.accentText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                q.prompt,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: q.type == QuizType.grammarFillBlank ? 20 : 68,
                  fontWeight: q.type == QuizType.grammarFillBlank
                      ? FontWeight.w600
                      : FontWeight.w300,
                  height: 1.25,
                  color: c.text,
                ),
              ),
              if (q.subPrompt != null) ...[
                const SizedBox(height: 12),
                Text(
                  q.subPrompt!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        ...List.generate(q.options.length, (idx) {
          final isCorrectOption = idx == q.correctIndex;
          final isPicked = idx == _selectedOption;

          Color bg = c.surface;
          Color border = c.border;
          if (isAnswered) {
            if (isCorrectOption) {
              bg = const Color(0x2A22C55E);
              border = const Color(0xFF4ADE80);
            } else if (isPicked) {
              bg = const Color(0x2AEF4444);
              border = const Color(0xFFF87171);
            }
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: isAnswered ? null : () => _selectQuizOption(idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        String.fromCharCode(65 + idx),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        q.options[idx],
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (isAnswered && isCorrectOption)
                      const Icon(Icons.check_circle, color: Color(0xFF4ADE80), size: 20),
                    if (isAnswered && isPicked && !isCorrectOption)
                      const Icon(Icons.cancel, color: Color(0xFFF87171), size: 20),
                  ],
                ),
              ),
            ),
          );
        }),

        if (isAnswered) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF14161B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_lastFeedback != null)
                  Text(
                    _lastFeedback!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF9B8C),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  q.explanation,
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE06351),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _nextQuestion,
              child: Text(
                _questionIndex + 1 >= _questions.length
                    ? 'Lihat Ringkasan Sesi'
                    : 'Soal Berikutnya',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryView() {
    final accuracy = _answeredCount == 0
        ? 0
        : ((_correctCount / _answeredCount) * 100).round();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0x2AE06351),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: Color(0xFFE06351),
              size: 40,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Sesi Selesai!',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Jadwal SRS & statistik JLPT $_level telah disimpan ke SQLite.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.white60),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _InfoBox(label: 'Total XP', value: '+$_sessionXp XP'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoBox(label: 'Akurasi', value: '$accuracy%'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoBox(
                  label: 'Selesai',
                  value: '$_correctCount/$_answeredCount',
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE06351),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _loadSession,
              child: const Text(
                'Lanjut Sesi Berikutnya',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: BorderSide(color: AppColors.of(context).borderStrong),
                foregroundColor: AppColors.of(context).text,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: () {
                if (widget.embedded) {
                  ref.read(activeTabProvider.notifier).state = 0;
                } else {
                  Navigator.pop(context);
                }
              },
              child: const Text('Kembali ke Beranda'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentPair extends StatelessWidget {
  final String leftLabel;
  final String rightLabel;
  final bool isLeftSelected;
  final ValueChanged<bool> onChanged;

  const _SegmentPair({
    required this.leftLabel,
    required this.rightLabel,
    required this.isLeftSelected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentBtn(
              label: leftLabel,
              selected: isLeftSelected,
              onTap: () => onChanged(true),
            ),
          ),
          Expanded(
            child: _SegmentBtn(
              label: rightLabel,
              selected: !isLeftSelected,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : c.muted,
          ),
        ),
      ),
    );
  }
}

class _SrsButton extends StatelessWidget {
  final String label;
  final String sub;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _SrsButton({
    required this.label,
    required this.sub,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: TextStyle(fontSize: 10, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String label;
  final String value;

  const _InfoBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: c.muted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: c.text,
            ),
          ),
        ],
      ),
    );
  }
}
