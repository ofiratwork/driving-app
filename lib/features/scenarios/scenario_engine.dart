import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'geometry.dart';
import 'scenario.dart';

enum Phase { approach, ask, resolve, wrong, outro, done }

enum FeedbackKind { correct, minor, fail }

class StepFeedback {
  const StepFeedback({required this.kind, required this.title, required this.rule, required this.why, this.points = 0});
  final FeedbackKind kind;
  final String title;
  final String rule;
  final String why;
  final int points;
}

/// Runtime state of one car or pedestrian.
class AgentState {
  AgentState(this.def) : f = def.start == null ? 0 : def.path.fractionNear(def.start!);
  final AgentDef def;

  /// Progress along the path, 0..1.
  double f;
  double a0 = 0, a1 = 0;
  bool go = false;
  double delay = 0;

  bool get visible => f < 1;
  bool get walking => go && delay <= 0;
  Pose get pose => def.path.at(f * def.path.length);
}

class Burst {
  Burst(this.pos);
  final Vec pos;
  double t = 0;
}

/// Plays a [Scenario]: drives the player's car to each decision point, asks,
/// and resolves the answer. Pure logic, no rendering, so it is unit-testable.
class ScenarioEngine extends ChangeNotifier {
  ScenarioEngine(this.scenario, {this.streak = 0, math.Random? random, this.timed = true})
      : _rng = random ?? math.Random(),
        agents = {for (final a in scenario.agents) a.id: AgentState(a)},
        _stops = [for (final s in scenario.steps) scenario.player.nearest(s.stop)] {
    _beginStep();
  }

  static const double approachSpeed = 70;
  static const double wrongDriveSpeed = 70;
  static const double outroSpeed = 80;
  static const double revealDelay = 1.3;

  /// Default seconds to answer, as on the road: hesitation is a mistake too.
  static const double defaultTimeLimit = 12;

  final Scenario scenario;
  final math.Random _rng;

  /// Whether decisions have a time limit (off in tests that think slowly).
  final bool timed;
  final Map<String, AgentState> agents;
  final List<double> _stops;

  int streak;
  int stepIndex = 0;
  double playerS = 0;
  Phase phase = Phase.approach;
  Blink? blinking;
  late final Map<String, LightState> lights = {...scenario.lights};
  int mistakes = 0;
  int fails = 0;
  int score = 0;
  Burst? burst;
  StepFeedback? feedback;

  double _t = 0, _from = 0, _dur = 1;
  double _askT = 0;

  /// Display order of the current step's options (indexes into step.options),
  /// shuffled each time so the right answer is never in a fixed place.
  List<int> _order = const [];
  bool _firstTry = true, _continue = false, _moveWrong = false;
  _Snapshot? _snap;

  ScenarioStep? get step => stepIndex < scenario.steps.length ? scenario.steps[stepIndex] : null;
  Pose get player => scenario.player.at(playerS);
  bool get finished => phase == Phase.done;

  /// 3 stars for a clean drive, 2 for up to two mistakes, otherwise 1.
  int get stars => mistakes == 0 ? 3 : (mistakes <= 2 ? 2 : 1);

  /// Options of the current step, in display order.
  List<ScenarioOption> get options => [for (final i in _order) step!.options[i]];

  double get timeLimit => step?.timeLimit ?? defaultTimeLimit;

  /// 1 → 0 while the question waits for an answer.
  double get timeLeft => timed && phase == Phase.ask ? (1 - _askT / timeLimit).clamp(0, 1) : 1;

  /// The hazard is highlighted only after answering, so spotting it is part
  /// of the challenge.
  AgentState? get focus =>
      (phase == Phase.resolve || phase == Phase.wrong) && step?.focus != null ? agents[step!.focus] : null;

  void _beginStep() {
    final s = scenario.steps[stepIndex];
    phase = Phase.approach;
    _from = playerS;
    _t = 0;
    _firstTry = true;
    burst = null;
    feedback = null;
    _dur = math.max(0.9, (_stops[stepIndex] - playerS) / approachSpeed);
    lights.addAll(s.lights);
    _order = List.generate(s.options.length, (i) => i)..shuffle(_rng);
    for (final m in s.moves) {
      final a = agents[m.agentId]!;
      if (m.from != null && m.to != null) {
        a.f = a.def.path.fractionNear(m.from!);
        a.a0 = a.f;
        a.a1 = a.def.path.fractionNear(m.to!);
      } else {
        a.a0 = a.a1 = a.f;
      }
      a.go = false;
      a.delay = 0;
    }
    notifyListeners();
  }

  void _ask() {
    phase = Phase.ask;
    _askT = 0;
    if (step!.unblink) blinking = null;
    lights.addAll(step!.lightsOnAsk);
    _snap = _Snapshot(playerS, {for (final a in agents.values) a.def.id: (a.f, a.go)}, {...lights});
    notifyListeners();
  }

  /// Answers with option [k] in display order (see [options]).
  void answer(int k) {
    if (phase != Phase.ask) return;
    final s = step!;
    final o = s.options[_order[k]];
    if (o.correct || o.severity == Severity.minor) {
      final int gain;
      if (o.correct) {
        gain = _firstTry ? 100 + streak * 20 : 40;
        if (_firstTry) streak++;
      } else {
        gain = 20;
        streak = 0;
        mistakes++;
      }
      score += gain;
      phase = Phase.resolve;
      _t = 0;
      _continue = false;
      for (final m in s.moves) {
        if (s.only == null || s.only!.contains(m.agentId)) {
          agents[m.agentId]!
            ..go = true
            ..delay = s.delay;
        }
      }
      if (s.blink != null) blinking = s.blink;
      lights.addAll(s.lightsAfter);
      feedback = StepFeedback(
        kind: o.correct ? FeedbackKind.correct : FeedbackKind.minor,
        title: o.correct ? 'נכון! +$gain' : 'הערת בוחן: לא פוסל, אבל מוריד נקודות',
        rule: s.rule,
        why: s.why,
        points: gain,
      );
    } else {
      streak = 0;
      mistakes++;
      fails++;
      _firstTry = false;
      phase = Phase.wrong;
      _t = 0;
      _moveWrong = o.drive;
      lights.addAll(s.lightsOnWrong);
      for (final m in s.moves) {
        agents[m.agentId]!
          ..go = true
          ..delay = 0;
      }
      feedback = null;
    }
    notifyListeners();
  }

  /// After a correct (or minor) answer: drive on once traffic has played out.
  void proceed() {
    if (phase == Phase.resolve) _continue = true;
  }

  /// After a disqualifying answer: rewind to the decision moment.
  void retry() {
    if (phase != Phase.wrong || _snap == null) return;
    playerS = _snap!.playerS;
    for (final e in _snap!.agents.entries) {
      agents[e.key]!
        ..f = e.value.$1
        ..go = e.value.$2;
    }
    for (final m in step!.moves) {
      agents[m.agentId]!.go = false;
    }
    lights
      ..clear()
      ..addAll(_snap!.lights);
    burst = null;
    feedback = null;
    phase = Phase.ask;
    _askT = 0;
    _order.shuffle(_rng);
    notifyListeners();
  }

  void _timeout() {
    final s = step!;
    streak = 0;
    mistakes++;
    fails++;
    _firstTry = false;
    phase = Phase.wrong;
    _t = revealDelay;
    _moveWrong = false;
    feedback = StepFeedback(
      kind: FeedbackKind.fail,
      title: 'לא החלטת בזמן',
      rule: s.rule,
      why: 'על הכביש אין זמן להתלבט. ${s.why}',
    );
    notifyListeners();
  }

  void tick(double dt) {
    for (final a in agents.values) {
      if (!a.go || a.def.speed == 0) continue;
      if (a.delay > 0) {
        a.delay -= dt;
      } else {
        a.f = math.min(1, a.f + a.def.speed * dt / a.def.path.length);
      }
    }
    switch (phase) {
      case Phase.approach:
        _t += dt;
        final k = math.min(1.0, _t / _dur);
        playerS = _from + (_stops[stepIndex] - _from) * k;
        for (final m in step!.moves) {
          final a = agents[m.agentId]!;
          if (!a.go) a.f = a.a0 + (a.a1 - a.a0) * k;
        }
        if (k >= 1) _ask();
      case Phase.resolve:
        _t += dt;
        if (_t >= step!.hold && _continue) {
          stepIndex++;
          if (stepIndex < scenario.steps.length) {
            _beginStep();
          } else {
            phase = Phase.outro;
            feedback = null;
            _t = 0;
            notifyListeners();
          }
        }
      case Phase.wrong:
        _t += dt;
        if (_moveWrong && burst == null) {
          playerS += wrongDriveSpeed * dt;
          final p = player.pos;
          for (final a in agents.values) {
            if (!a.visible) continue;
            final q = a.pose.pos;
            if (p.distanceTo(q) < a.def.radius) {
              burst = Burst(Vec((p.x + q.x) / 2, (p.y + q.y) / 2));
              for (final b in agents.values) {
                b.go = false;
              }
              break;
            }
          }
        }
        burst?.t += dt;
        if (_t > revealDelay && feedback == null) {
          final s = step!;
          feedback = StepFeedback(
            kind: FeedbackKind.fail,
            title: burst != null ? 'בום. זו הייתה תאונה' : (_moveWrong ? 'כמעט… זה לא היה בטוח' : 'לא נכון. בטסט זו פסילה'),
            rule: s.rule,
            why: s.why,
          );
          notifyListeners();
        }
      case Phase.outro:
        _t += dt;
        playerS += outroSpeed * dt;
        if (playerS > scenario.player.length - 5 || _t > 4) {
          phase = Phase.done;
          notifyListeners();
        }
      case Phase.done:
        playerS = math.min(scenario.player.length, playerS + outroSpeed * dt);
      case Phase.ask:
        if (timed) {
          _askT += dt;
          if (_askT >= timeLimit) _timeout();
        }
    }
  }
}

class _Snapshot {
  _Snapshot(this.playerS, this.agents, this.lights);
  final double playerS;
  final Map<String, (double, bool)> agents;
  final Map<String, LightState> lights;
}
