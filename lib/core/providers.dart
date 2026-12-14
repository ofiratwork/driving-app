import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/progress/progress.dart';
import '../features/scenarios/scenario.dart';
import '../features/theory/question.dart';

/// Overridden in main() with the loaded instance.
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('override in main'));

/// Current time; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final questionBankProvider = FutureProvider<QuestionBank>((ref) async {
  final raw = await rootBundle.loadString('assets/questions/bank_he.json');
  return QuestionBank.fromJson(jsonDecode(raw) as Map<String, dynamic>);
});

final scenariosProvider = FutureProvider<List<Scenario>>((ref) async {
  final ids = (jsonDecode(await rootBundle.loadString('assets/scenarios/index.json')) as List).cast<String>();
  return [
    for (final id in ids)
      Scenario.fromJson(jsonDecode(await rootBundle.loadString('assets/scenarios/$id.json')) as Map<String, dynamic>),
  ];
});

/// Product analytics. Logs to the console until Firebase Analytics is wired in.
abstract class Analytics {
  void log(String event, [Map<String, Object?> params = const {}]);
}

class DebugAnalytics implements Analytics {
  @override
  void log(String event, [Map<String, Object?> params = const {}]) => debugPrint('[analytics] $event $params');
}

final analyticsProvider = Provider<Analytics>((ref) => DebugAnalytics());

class ProgressNotifier extends Notifier<Progress> {
  static const _key = 'progress.v1';

  @override
  Progress build() {
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null) return const Progress();
    try {
      return Progress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Corrupt progress, starting fresh: $e');
      return const Progress();
    }
  }

  DateTime get _today => ref.read(clockProvider)();

  void _set(Progress p) {
    state = p;
    ref.read(sharedPrefsProvider).setString(_key, jsonEncode(p.toJson()));
  }

  void answerQuestion(String id, {required bool correct, int points = 0}) =>
      _set(state.answer(id, correct: correct, today: _today).addPoints(points));

  void finishMock(int correct, int total) {
    final passed = correct >= ExamRules.passMarkFor(total);
    _set(state.addMock(MockResult(correct: correct, total: total, passed: passed, day: dayKey(_today))).markActive(_today));
  }

  void finishScenario(String id, {required int stars, required int points}) =>
      _set(state.setScenarioStars(id, stars).addPoints(points).markActive(_today));

  void viewPracticalPack() => _set(state.copyWith(practicalPackViews: state.practicalPackViews + 1));

  void joinPracticalWaitlist() => _set(state.copyWith(joinedPracticalWaitlist: true));

  void reset() => _set(const Progress());
}

final progressProvider = NotifierProvider<ProgressNotifier, Progress>(ProgressNotifier.new);
