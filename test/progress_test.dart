import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sivuv/features/progress/progress.dart';
import 'package:sivuv/features/theory/question.dart';

void main() {
  // Small fixture bank so the logic tests don't depend on the real data.
  final bank = QuestionBank(source: 'test', questions: [
    for (var i = 1; i <= 10; i++)
      Question(
          id: 's${i.toString().padLeft(3, '0')}',
          text: 'q$i',
          options: const ['a', 'b', 'c', 'd'],
          correct: 0,
          explanation: '',
          topic: 't'),
  ]);
  final d1 = DateTime(2026, 12, 14);

  test('bundled official bank (class B) is valid', () {
    final real = QuestionBank.fromJson(
        jsonDecode(File('assets/questions/bank_he.json').readAsStringSync()) as Map<String, dynamic>);
    expect(real.isSample, isFalse);
    expect(real.questions.length, greaterThan(1200));
    final topics = <String>{};
    for (final q in real.questions) {
      expect(q.options.length, 4, reason: q.id);
      expect(q.text, isNotEmpty, reason: q.id);
      expect(q.options.every((o) => o.isNotEmpty), isTrue, reason: q.id);
      topics.add(q.topic);
    }
    expect(topics, containsAll(['חוקי התנועה', 'תמרורים', 'בטיחות', 'הכרת הרכב']));
  });

  test('day streak grows on consecutive days and resets after a gap', () {
    var p = const Progress().markActive(d1);
    expect(p.dayStreak, 1);
    p = p.markActive(d1);
    expect(p.dayStreak, 1, reason: 'same day counts once');
    p = p.markActive(d1.add(const Duration(days: 1)));
    expect(p.dayStreak, 2);
    expect(p.streakOn(d1.add(const Duration(days: 3))), 0, reason: 'broken streak shows 0');
    p = p.markActive(d1.add(const Duration(days: 5)));
    expect(p.dayStreak, 1);
    expect(p.bestDayStreak, 2);
  });

  test('Leitner boxes: correct moves up and pushes due date, wrong resets', () {
    var p = const Progress().answer('s001', correct: true, today: d1);
    expect(p.stats['s001']!.box, 1);
    expect(p.stats['s001']!.due, '2026-12-15');
    p = p.answer('s001', correct: true, today: d1);
    expect(p.stats['s001']!.box, 2);
    p = p.answer('s001', correct: false, today: d1);
    expect(p.stats['s001']!.box, 0);
    expect(p.stats['s001']!.wrong, 1);
    expect(p.weakQuestions(bank).map((q) => q.id), ['s001']);
  });

  test('lesson puts due questions first and skips not-yet-due ones last', () {
    var p = const Progress();
    p = p.answer('s002', correct: false, today: d1); // due today
    p = p.answer('s003', correct: true, today: d1); // due tomorrow
    final lesson = p.pickLesson(bank, bank.questions.length, d1, Random(1));
    expect(lesson.first.id, 's002');
    expect(lesson.last.id, 's003');
  });

  test('readiness: 70% last 3 mocks, 30% topic coverage, capped at 90 until exam-ready', () {
    // Two topics of 10, so 20% coverage = 2 questions answered right per topic.
    final b = QuestionBank(source: 'test', questions: [
      for (var i = 0; i < 20; i++)
        Question(
            id: 'q$i', text: 'q', options: const ['a', 'b'], correct: 0, explanation: '', topic: i < 10 ? 'A' : 'B'),
    ]);
    var p = const Progress();
    expect(p.readiness(b), 0);

    // Full coverage of topic A only: 30% * 1/2.
    p = p.answer('q0', correct: true, today: d1).answer('q1', correct: true, today: d1);
    expect(p.readiness(b), 15);
    // A wrong-only answer does not count; one right answer in B is half of its target.
    p = p.answer('q10', correct: false, today: d1).answer('q11', correct: true, today: d1);
    expect(p.readiness(b), inInclusiveRange(22, 23)); // 30 * (1 + 0.5) / 2 = 22.5
    p = p.answer('q12', correct: true, today: d1);
    expect(p.readiness(b), 30);
    expect(p.coverageCounts(b), (counted: 4, needed: 4));
    expect(p.lastMocks, isEmpty);

    // One mock at 27/30 counts as a third of the mock part.
    p = p.addMock(const MockResult(correct: 27, total: 30, passed: true, day: '2026-12-14'));
    expect(p.readiness(b), 53); // 30 + 70/3
    // Three passing mocks below 90%: capped at 90 and not exam-ready.
    p = p
        .addMock(const MockResult(correct: 26, total: 30, passed: true, day: '2026-12-15'))
        .addMock(const MockResult(correct: 27, total: 30, passed: true, day: '2026-12-16'))
        .addMock(const MockResult(correct: 27, total: 30, passed: true, day: '2026-12-17'));
    expect(p.examReady, isFalse);
    expect(p.readiness(b), 90);
    // Only the last 3 mocks count; three at 90%+ = exam-ready and 100.
    p = p.addMock(const MockResult(correct: 28, total: 30, passed: true, day: '2026-12-18'));
    expect(p.examReady, isTrue);
    expect(p.readiness(b), 100);
  });

  test('full topic coverage on the real bank needs fewer than 300 right answers', () {
    final real = QuestionBank.fromJson(
        jsonDecode(File('assets/questions/bank_he.json').readAsStringSync()) as Map<String, dynamic>);
    var target = 0;
    final sizes = <String, int>{};
    for (final q in real.questions) {
      sizes[q.topic] = (sizes[q.topic] ?? 0) + 1;
    }
    for (final n in sizes.values) {
      target += (n * Progress.topicCoverageTarget).ceil();
    }
    expect(target, lessThan(300));
    expect(const Progress().coverageCounts(real), (counted: 0, needed: target));
  });

  test('JSON round trip keeps everything', () {
    final p = const Progress()
        .answer('s001', correct: true, today: d1)
        .addPoints(50)
        .setScenarioStars('roundabout_busy', 2)
        .addMock(const MockResult(correct: 27, total: 30, passed: true, day: '2026-12-14'))
        .copyWith(joinedPracticalWaitlist: true, practicalPackViews: 3);
    final q = Progress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
    expect(q.toJson(), p.toJson());
  });

  test('exam pass mark', () {
    expect(ExamRules.passMarkFor(30), 26);
    expect(ExamRules.passMarkFor(10), 9);
  });
}
