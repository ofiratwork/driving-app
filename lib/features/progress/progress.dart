import 'dart:math' as math;

import '../theory/question.dart';

/// Spaced repetition (Leitner boxes): days until a question is due again
/// after being answered correctly while in box i.
const List<int> leitnerIntervals = [0, 1, 2, 4, 7, 14];
const int maxBox = 5;

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _parseDay(String k) => DateTime.parse(k);

class QuestionStat {
  const QuestionStat({this.box = 0, this.seen = 0, this.wrong = 0, this.due});
  final int box;
  final int seen;
  final int wrong;
  final String? due;

  Map<String, dynamic> toJson() => {'b': box, 's': seen, 'w': wrong, if (due != null) 'd': due};
  factory QuestionStat.fromJson(Map<String, dynamic> j) =>
      QuestionStat(box: j['b'] as int? ?? 0, seen: j['s'] as int? ?? 0, wrong: j['w'] as int? ?? 0, due: j['d'] as String?);
}

class MockResult {
  const MockResult({required this.correct, required this.total, required this.passed, required this.day});
  final int correct;
  final int total;
  final bool passed;
  final String day;

  Map<String, dynamic> toJson() => {'c': correct, 't': total, 'p': passed, 'd': day};
  factory MockResult.fromJson(Map<String, dynamic> j) =>
      MockResult(correct: j['c'] as int, total: j['t'] as int, passed: j['p'] as bool, day: j['d'] as String);
}

/// Everything the learner has done. Immutable; every change returns a copy.
class Progress {
  const Progress({
    this.points = 0,
    this.dayStreak = 0,
    this.bestDayStreak = 0,
    this.lastActiveDay,
    this.stats = const {},
    this.mocks = const [],
    this.scenarioStars = const {},
    this.joinedPracticalWaitlist = false,
    this.practicalPackViews = 0,
  });

  final int points;
  final int dayStreak;
  final int bestDayStreak;
  final String? lastActiveDay;
  final Map<String, QuestionStat> stats;
  final List<MockResult> mocks;
  final Map<String, int> scenarioStars;
  final bool joinedPracticalWaitlist;
  final int practicalPackViews;

  Progress copyWith({
    int? points,
    int? dayStreak,
    int? bestDayStreak,
    String? lastActiveDay,
    Map<String, QuestionStat>? stats,
    List<MockResult>? mocks,
    Map<String, int>? scenarioStars,
    bool? joinedPracticalWaitlist,
    int? practicalPackViews,
  }) =>
      Progress(
        points: points ?? this.points,
        dayStreak: dayStreak ?? this.dayStreak,
        bestDayStreak: bestDayStreak ?? this.bestDayStreak,
        lastActiveDay: lastActiveDay ?? this.lastActiveDay,
        stats: stats ?? this.stats,
        mocks: mocks ?? this.mocks,
        scenarioStars: scenarioStars ?? this.scenarioStars,
        joinedPracticalWaitlist: joinedPracticalWaitlist ?? this.joinedPracticalWaitlist,
        practicalPackViews: practicalPackViews ?? this.practicalPackViews,
      );

  /// Day streak as the user should see it today: a streak whose last day was
  /// before yesterday is already broken.
  int streakOn(DateTime today) {
    if (lastActiveDay == null) return 0;
    final gap = _dayDiff(_parseDay(lastActiveDay!), today);
    return gap <= 1 ? dayStreak : 0;
  }

  /// Marks [today] as an active day and updates the streak.
  Progress markActive(DateTime today) {
    final k = dayKey(today);
    if (lastActiveDay == k) return this;
    final gap = lastActiveDay == null ? 99 : _dayDiff(_parseDay(lastActiveDay!), today);
    final s = gap == 1 ? dayStreak + 1 : 1;
    return copyWith(dayStreak: s, bestDayStreak: math.max(bestDayStreak, s), lastActiveDay: k);
  }

  /// Records one theory answer and reschedules the question.
  Progress answer(String questionId, {required bool correct, required DateTime today}) {
    final old = stats[questionId] ?? const QuestionStat();
    final box = correct ? math.min(maxBox, old.box + 1) : 0;
    final due = dayKey(today.add(Duration(days: correct ? leitnerIntervals[box] : 0)));
    final next = QuestionStat(box: box, seen: old.seen + 1, wrong: old.wrong + (correct ? 0 : 1), due: due);
    return copyWith(stats: {...stats, questionId: next}).markActive(today);
  }

  Progress addPoints(int n) => copyWith(points: points + n);

  Progress addMock(MockResult r) {
    final list = [...mocks, r];
    return copyWith(mocks: list.length > 20 ? list.sublist(list.length - 20) : list);
  }

  Progress setScenarioStars(String id, int stars) =>
      copyWith(scenarioStars: {...scenarioStars, id: math.max(stars, scenarioStars[id] ?? 0)});

  /// Readiness weights and targets (approved by Ofir, 2026-12-29).
  static const mockWeight = 0.7;
  static const coverageWeight = 0.3;

  /// Average mock score (share of correct answers) that counts as full: 27 of 30.
  static const mockTarget = 0.9;

  /// Share of a topic's questions answered correctly at least once that counts as full coverage.
  static const topicCoverageTarget = 0.2;

  /// Readiness stays at or below this until [examReady].
  static const capUntilExamReady = 90;

  /// 0..1: average of the last 3 mock exams, a missing exam counting as 0.
  /// [mockTarget] or better is full.
  double mockPart() {
    var sum = 0.0;
    for (final m in lastMocks) {
      if (m.total > 0) sum += m.correct / m.total;
    }
    return math.min(1.0, sum / 3 / mockTarget);
  }

  /// 0..1: for each topic, questions answered correctly at least once out of
  /// [topicCoverageTarget] of the topic; topics weigh the same.
  double coveragePart(QuestionBank bank) {
    final size = <String, int>{};
    final known = <String, int>{};
    for (final q in bank.questions) {
      size[q.topic] = (size[q.topic] ?? 0) + 1;
      final s = stats[q.id];
      if (s != null && s.seen > s.wrong) known[q.topic] = (known[q.topic] ?? 0) + 1;
    }
    if (size.isEmpty) return 0;
    var sum = 0.0;
    for (final e in size.entries) {
      final target = math.max(1, (e.value * topicCoverageTarget).ceil());
      sum += math.min(1.0, (known[e.key] ?? 0) / target);
    }
    return sum / size.length;
  }

  /// For the home card: right answers that count toward coverage (capped per
  /// topic at its target) and the total needed for full coverage.
  ({int counted, int needed}) coverageCounts(QuestionBank bank) {
    final size = <String, int>{};
    final known = <String, int>{};
    for (final q in bank.questions) {
      size[q.topic] = (size[q.topic] ?? 0) + 1;
      final s = stats[q.id];
      if (s != null && s.seen > s.wrong) known[q.topic] = (known[q.topic] ?? 0) + 1;
    }
    var counted = 0, needed = 0;
    for (final e in size.entries) {
      final target = math.max(1, (e.value * topicCoverageTarget).ceil());
      needed += target;
      counted += math.min(known[e.key] ?? 0, target);
    }
    return (counted: counted, needed: needed);
  }

  /// The last (up to) 3 mock exams, which the readiness meter uses.
  List<MockResult> get lastMocks => mocks.length > 3 ? mocks.sublist(mocks.length - 3) : mocks;

  /// 0..100: mostly mock exams, partly topic coverage, capped at
  /// [capUntilExamReady] until the last three mocks are passed with 90%+.
  int readiness(QuestionBank bank) {
    if (bank.questions.isEmpty) return 0;
    final r = (100 * (mockWeight * mockPart() + coverageWeight * coveragePart(bank))).round();
    return examReady ? r : math.min(r, capUntilExamReady);
  }

  /// Ready for the real test: the last three mock exams passed with 90%+.
  bool get examReady =>
      mocks.length >= 3 && mocks.sublist(mocks.length - 3).every((m) => m.passed && m.correct >= 0.9 * m.total);

  /// Picks [n] questions for a lesson: due or weak questions first, then new
  /// ones, then the rest, shuffled within each group.
  List<Question> pickLesson(QuestionBank bank, int n, DateTime today, [math.Random? rng]) {
    rng ??= math.Random();
    final t = dayKey(today);
    final due = <Question>[], fresh = <Question>[], rest = <Question>[];
    for (final q in bank.questions) {
      final s = stats[q.id];
      if (s == null) {
        fresh.add(q);
      } else if (s.due == null || s.due!.compareTo(t) <= 0) {
        due.add(q);
      } else {
        rest.add(q);
      }
    }
    due.shuffle(rng);
    due.sort((a, b) => (stats[a.id]!.box).compareTo(stats[b.id]!.box));
    fresh.shuffle(rng);
    rest.shuffle(rng);
    return [...due, ...fresh, ...rest].take(n).toList();
  }

  /// Questions the learner got wrong at least once and has not yet mastered.
  List<Question> weakQuestions(QuestionBank bank) => [
        for (final q in bank.questions)
          if ((stats[q.id]?.wrong ?? 0) > 0 && (stats[q.id]?.box ?? 0) < 3) q,
      ];

  Map<String, dynamic> toJson() => {
        'v': 1,
        'points': points,
        'dayStreak': dayStreak,
        'bestDayStreak': bestDayStreak,
        'lastActiveDay': lastActiveDay,
        'stats': {for (final e in stats.entries) e.key: e.value.toJson()},
        'mocks': [for (final m in mocks) m.toJson()],
        'scenarioStars': scenarioStars,
        'waitlist': joinedPracticalWaitlist,
        'packViews': practicalPackViews,
      };

  factory Progress.fromJson(Map<String, dynamic> j) => Progress(
        points: j['points'] as int? ?? 0,
        dayStreak: j['dayStreak'] as int? ?? 0,
        bestDayStreak: j['bestDayStreak'] as int? ?? 0,
        lastActiveDay: j['lastActiveDay'] as String?,
        stats: {
          for (final e in (j['stats'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: QuestionStat.fromJson(e.value as Map<String, dynamic>),
        },
        mocks: [for (final m in j['mocks'] as List? ?? const []) MockResult.fromJson(m as Map<String, dynamic>)],
        scenarioStars: (j['scenarioStars'] as Map<String, dynamic>? ?? const {}).map((k, v) => MapEntry(k, v as int)),
        joinedPracticalWaitlist: j['waitlist'] as bool? ?? false,
        practicalPackViews: j['packViews'] as int? ?? 0,
      );
}

int _dayDiff(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Official theory-test rules: 30 questions, 40 minutes, pass with 26 correct.
class ExamRules {
  static const int questions = 30;
  static const int minutes = 40;
  static const int passCorrect = 26;

  /// Pass mark scaled to a smaller bank (only while the sample bank is in use).
  static int passMarkFor(int total) => total >= questions ? passCorrect : (total * passCorrect / questions).ceil();
}
