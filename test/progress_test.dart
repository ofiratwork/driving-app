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

  test('readiness and exam-ready', () {
    var p = const Progress();
    expect(p.readiness(bank), 0);
    for (final q in bank.questions) {
      for (var i = 0; i < 3; i++) {
        p = p.answer(q.id, correct: true, today: d1);
      }
    }
    expect(p.readiness(bank), 100);
    expect(p.examReady, isFalse);
    for (var i = 0; i < 3; i++) {
      p = p.addMock(const MockResult(correct: 28, total: 30, passed: true, day: '2026-12-14'));
    }
    expect(p.examReady, isTrue);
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
