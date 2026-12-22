import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sivuv/features/scenarios/scenario.dart';
import 'package:sivuv/features/scenarios/scenario_engine.dart';

Scenario load(String id) =>
    Scenario.fromJson(jsonDecode(File('assets/scenarios/$id.json').readAsStringSync()) as Map<String, dynamic>);

/// Advances the engine until [until] is true (or ~60 simulated seconds pass).
void run(ScenarioEngine e, bool Function() until) {
  for (var i = 0; i < 3600 && !until(); i++) {
    e.tick(1 / 60);
  }
  expect(until(), isTrue, reason: 'engine stuck in ${e.phase} at step ${e.stepIndex}');
}

int correctIndex(ScenarioEngine e) => e.options.indexWhere((o) => o.correct);

void main() {
  final ids = (jsonDecode(File('assets/scenarios/index.json').readAsStringSync()) as List).cast<String>();

  test('every listed scenario parses and validates', () {
    for (final id in ids) {
      final s = load(id);
      expect(s.id, id);
      expect(s.steps, isNotEmpty);
    }
  });

  for (final id in ids) {
    test('$id: a clean drive ends with 3 stars', () {
      final e = ScenarioEngine(load(id));
      for (var i = 0; i < e.scenario.steps.length; i++) {
        run(e, () => e.phase == Phase.ask);
        e.answer(correctIndex(e));
        expect(e.feedback!.kind, FeedbackKind.correct);
        e.proceed();
        run(e, () => e.phase != Phase.resolve);
      }
      run(e, () => e.finished);
      expect(e.stars, 3);
      expect(e.mistakes, 0);
      expect(e.score, greaterThan(0));
    });
  }

  for (final id in ids) {
    test('$id: every wrong answer gives feedback and can be retried or continued', () {
      final s = load(id);
      for (var i = 0; i < s.steps.length; i++) {
        for (var k = 0; k < s.steps[i].options.length; k++) {
          if (s.steps[i].options[k].correct) continue;
          final e = ScenarioEngine(s);
          for (var j = 0; j < i; j++) {
            run(e, () => e.phase == Phase.ask);
            e.answer(correctIndex(e));
            e.proceed();
            run(e, () => e.phase != Phase.resolve);
          }
          run(e, () => e.phase == Phase.ask);
          e.answer(e.options.indexOf(s.steps[i].options[k]));
          run(e, () => e.feedback != null);
          if (e.feedback!.kind == FeedbackKind.fail) {
            e.retry();
            expect(e.phase, Phase.ask);
          } else {
            e.proceed();
            run(e, () => e.phase != Phase.resolve);
          }
        }
      }
    });
  }

  test('driving on past a pedestrian causes a crash, then retry rewinds', () {
    final e = ScenarioEngine(load('roundabout_busy'));
    run(e, () => e.phase == Phase.ask);
    final drive = e.options.indexWhere((o) => o.drive);
    final before = e.playerS;
    e.answer(drive);
    expect(e.phase, Phase.wrong);
    run(e, () => e.feedback != null);
    expect(e.burst, isNotNull, reason: 'the car should hit the pedestrian');
    expect(e.feedback!.kind, FeedbackKind.fail);
    e.retry();
    expect(e.phase, Phase.ask);
    expect(e.playerS, closeTo(before, 0.001));
    expect(e.burst, isNull);
    e.answer(correctIndex(e));
    expect(e.feedback!.points, 40, reason: 'a retry earns fewer points');
  });

  test('a minor mistake continues the drive and costs a star', () {
    final e = ScenarioEngine(load('roundabout_busy'));
    for (var i = 0; i < e.scenario.steps.length; i++) {
      run(e, () => e.phase == Phase.ask);
      final minor = e.options.indexWhere((o) => o.severity == Severity.minor && !o.correct);
      if (i == 2 && minor >= 0) {
        e.answer(minor);
        expect(e.phase, Phase.resolve);
        expect(e.feedback!.kind, FeedbackKind.minor);
      } else {
        e.answer(correctIndex(e));
      }
      e.proceed();
      run(e, () => e.phase != Phase.resolve);
    }
    run(e, () => e.finished);
    expect(e.mistakes, 1);
    expect(e.stars, 2);
  });

  test('options are shuffled, and every step offers at least 3 choices', () {
    for (final id in ids) {
      for (final st in load(id).steps) {
        expect(st.options.length, greaterThanOrEqualTo(3), reason: '$id: ${st.question}');
      }
    }
    final positions = <int>{};
    for (var seed = 0; seed < 20; seed++) {
      final e = ScenarioEngine(load('junction_unmarked'), random: Random(seed));
      run(e, () => e.phase == Phase.ask);
      positions.add(correctIndex(e));
    }
    expect(positions.length, greaterThan(1), reason: 'the right answer must move around');
  });

  test('the hazard is not highlighted until the player answers', () {
    final e = ScenarioEngine(load('roundabout_busy'));
    run(e, () => e.phase == Phase.ask);
    expect(e.focus, isNull);
    e.answer(correctIndex(e));
    expect(e.focus, isNotNull);
  });

  test('not deciding in time is a disqualifying mistake that can be retried', () {
    final e = ScenarioEngine(load('stop_sign'));
    run(e, () => e.phase == Phase.ask);
    run(e, () => e.feedback != null);
    expect(e.phase, Phase.wrong);
    expect(e.feedback!.title, 'לא החלטת בזמן');
    expect(e.fails, 1);
    e.retry();
    expect(e.phase, Phase.ask);
    expect(e.timeLeft, 1);
  });

  test('validation rejects a step without exactly one correct option', () {
    final j = jsonDecode(File('assets/scenarios/junction_unmarked.json').readAsStringSync()) as Map<String, dynamic>;
    ((j['steps'] as List).first as Map<String, dynamic>)['options'] = [
      {'text': 'a'},
      {'text': 'b'},
    ];
    expect(() => Scenario.fromJson(j), throwsFormatException);
  });
}
