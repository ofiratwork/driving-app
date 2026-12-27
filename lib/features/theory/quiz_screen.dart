import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../progress/progress.dart';
import 'question.dart';

enum QuizMode { lesson, weak, mock }

class QuizScreen extends ConsumerWidget {
  const QuizScreen({super.key, required this.mode});
  final QuizMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bank = ref.watch(questionBankProvider);
    return bank.when(
      data: (b) => _QuizBody(mode: mode, bank: b),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('שגיאה: $e'))),
    );
  }
}

class _QuizBody extends ConsumerStatefulWidget {
  const _QuizBody({required this.mode, required this.bank});
  final QuizMode mode;
  final QuestionBank bank;

  @override
  ConsumerState<_QuizBody> createState() => _QuizBodyState();
}

class _QuizBodyState extends ConsumerState<_QuizBody> {
  static const lessonSize = 10;
  static const weakSize = 15;

  late List<Question> questions;

  /// Display order of each question's options. The official wording stays,
  /// but the position of the right answer changes every time.
  late List<List<int>> orders;
  final Map<int, int> chosen = {};
  int index = 0;
  int sessionPoints = 0;
  int answerStreak = 0;
  bool finished = false;
  Timer? timer;
  late DateTime deadline;

  bool get isMock => widget.mode == QuizMode.mock;
  int get correctCount => chosen.entries.where((e) => questions[e.key].correct == e.value).length;

  @override
  void initState() {
    super.initState();
    final progress = ref.read(progressProvider);
    final today = ref.read(clockProvider)();
    final rng = math.Random();
    switch (widget.mode) {
      case QuizMode.lesson:
        questions = progress.pickLesson(widget.bank, lessonSize, today, rng);
      case QuizMode.weak:
        questions = (progress.weakQuestions(widget.bank)..shuffle(rng)).take(weakSize).toList();
      case QuizMode.mock:
        questions = ([...widget.bank.questions]..shuffle(rng)).take(ExamRules.questions).toList();
        deadline = DateTime.now().add(const Duration(minutes: ExamRules.minutes));
        timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (DateTime.now().isAfter(deadline)) {
            _finish();
          } else {
            setState(() {});
          }
        });
    }
    orders = [for (final q in questions) List.generate(q.options.length, (i) => i)..shuffle(rng)];
    ref.read(analyticsProvider).log('quiz_start', {'mode': widget.mode.name, 'count': questions.length});
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _choose(int k) {
    if (chosen.containsKey(index)) return;
    final q = questions[index];
    final right = k == q.correct;
    setState(() {
      chosen[index] = k;
      if (!isMock) {
        if (right) {
          answerStreak++;
          final gain = 10 + math.min(answerStreak - 1, 5) * 5;
          sessionPoints += gain;
          ref.read(progressProvider.notifier).answerQuestion(q.id, correct: true, points: gain);
        } else {
          answerStreak = 0;
          ref.read(progressProvider.notifier).answerQuestion(q.id, correct: false);
        }
      }
    });
    if (isMock) _next();
  }

  void _next() {
    if (index < questions.length - 1) {
      setState(() => index++);
    } else {
      _finish();
    }
  }

  void _finish() {
    if (finished) return;
    timer?.cancel();
    final notifier = ref.read(progressProvider.notifier);
    if (isMock) {
      for (final e in chosen.entries) {
        final q = questions[e.key];
        final right = q.correct == e.value;
        notifier.answerQuestion(q.id, correct: right, points: right ? 5 : 0);
        if (right) sessionPoints += 5;
      }
      notifier.finishMock(correctCount, questions.length);
    }
    ref.read(analyticsProvider).log('quiz_finish', {
      'mode': widget.mode.name,
      'correct': correctCount,
      'total': questions.length,
    });
    setState(() => finished = true);
  }

  String get _title => switch (widget.mode) {
        QuizMode.lesson => 'שיעור יומי',
        QuizMode.weak => 'תרגול טעויות',
        QuizMode.mock => 'מבחן דמה',
      };

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider);
    final today = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [AppBarStats(points: progress.points, streak: progress.streakOn(today))],
      ),
      body: SafeArea(
        child: questions.isEmpty
            ? const Center(child: Text('אין כרגע שאלות לתרגול כאן.'))
            : finished
                ? _summary(context)
                : _question(context),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final q = questions[index];
    final answered = chosen[index];
    final t = Theme.of(context).textTheme;
    String? clock;
    if (isMock) {
      final left = deadline.difference(DateTime.now());
      final s = left.isNegative ? Duration.zero : left;
      clock = '${s.inMinutes.toString().padLeft(2, '0')}:${(s.inSeconds % 60).toString().padLeft(2, '0')}';
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Row(children: [
          Text('שאלה ${index + 1} מתוך ${questions.length}',
              style: const TextStyle(color: AppColors.mute, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(clock ?? '$sessionPoints נק׳', style: const TextStyle(color: AppColors.mute, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: index / questions.length, minHeight: 8, backgroundColor: AppColors.line),
        ),
        const SizedBox(height: 16),
        Text(q.text, style: t.headlineSmall),
        if (q.image != null) ...[
          const SizedBox(height: 12),
          QuestionImage(url: q.image!),
        ],
        const SizedBox(height: 16),
        for (final k in orders[index]) ...[
          _OptionButton(
            text: q.options[k],
            state: answered == null || isMock
                ? _Opt.idle
                : (k == q.correct ? _Opt.good : (k == answered ? _Opt.bad : _Opt.idle)),
            onTap: answered == null ? () => _choose(k) : null,
          ),
          const SizedBox(height: 10),
        ],
        if (answered != null && !isMock) ...[
          const SizedBox(height: 4),
          FeedbackCard(
            good: answered == q.correct,
            title: answered == q.correct ? (answerStreak > 1 ? 'נכון! רצף $answerStreak' : 'נכון!') : 'לא הפעם',
            body: q.explanation.isNotEmpty
                ? q.explanation
                : (answered == q.correct ? '' : 'התשובה הנכונה: ${q.options[q.correct]}'),
            action: FilledButton(
              onPressed: _next,
              child: Text(index < questions.length - 1 ? 'לשאלה הבאה' : 'לתוצאות'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final total = questions.length;
    final ok = correctCount;
    final passMark = ExamRules.passMarkFor(total);
    final passed = ok >= passMark;
    final t = Theme.of(context).textTheme;
    final wrong = [
      for (var i = 0; i < total; i++)
        if (chosen[i] != questions[i].correct) i,
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 12),
        Center(
          child: Text('$ok/$total',
              style: const TextStyle(fontFamily: 'Rubik', fontSize: 56, fontWeight: FontWeight.w800, color: AppColors.blue)),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            isMock ? (passed ? 'עברת את מבחן הדמה' : 'לא עברת הפעם (צריך $passMark)') : (ok == total ? 'מושלם' : 'סיימת את השיעור'),
            style: t.headlineSmall,
          ),
        ),
        Center(child: Text('$sessionPoints נקודות', style: const TextStyle(color: AppColors.mute))),
        if (isMock && total < ExamRules.questions)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('במאגר הדוגמה יש פחות מ-30 שאלות, לכן ציון המעבר הותאם יחסית.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.mute, fontSize: 12)),
          ),
        const SizedBox(height: 20),
        if (wrong.isNotEmpty) ...[
          Text('הטעויות שלך', style: t.titleLarge),
          const SizedBox(height: 8),
          for (final i in wrong)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FeedbackCard(
                good: false,
                title: questions[i].text,
                rule: 'התשובה הנכונה: ${questions[i].options[questions[i].correct]}',
                body: questions[i].explanation,
                image: questions[i].image,
              ),
            ),
        ],
        const SizedBox(height: 8),
        FilledButton(onPressed: () => context.pushReplacement('/quiz/${widget.mode.name}'), child: const Text('שוב')),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => context.pop(), child: const Text('למסך הבית')),
      ],
    );
  }
}

/// Sign/situation picture of a question. Loaded from the Ministry's site
/// for now; bundling the pictures is planned once their licence is confirmed.
class QuestionImage extends StatelessWidget {
  const QuestionImage({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: Image.network(
          url,
          fit: BoxFit.contain,
          // gov.il sends no CORS headers, so on the web fall back to an <img> element.
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          loadingBuilder: (c, child, p) =>
              p == null ? child : const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
          errorBuilder: (c, e, st) => Container(
            height: 60,
            color: AppColors.card,
            alignment: Alignment.center,
            child: const Text('התמונה לא נטענה. בדוק את החיבור לאינטרנט.', style: TextStyle(color: AppColors.mute)),
          ),
        ),
      ),
    );
  }
}

enum _Opt { idle, good, bad }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, this.onTap});
  final String text;
  final _Opt state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      _Opt.good => AppColors.ok,
      _Opt.bad => AppColors.red,
      _Opt.idle => AppColors.line,
    };
    final fill = switch (state) {
      _Opt.good => AppColors.ok.withValues(alpha: .12),
      _Opt.bad => AppColors.red.withValues(alpha: .1),
      _Opt.idle => AppColors.card,
    };
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: border, width: 2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Align(alignment: AlignmentDirectional.centerStart, child: Text(text, style: const TextStyle(fontSize: 16))),
          ),
        ),
      ),
    );
  }
}
