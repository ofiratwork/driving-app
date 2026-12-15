import 'geometry.dart';

/// How bad a wrong answer is, following the real test:
/// [fail] ends the attempt (examiner would disqualify), [minor] is a remark
/// that costs points but the drive continues.
enum Severity { fail, minor }

class ScenarioOption {
  const ScenarioOption({
    required this.text,
    this.correct = false,
    this.drive = false,
    this.severity = Severity.fail,
  });

  final String text;
  final bool correct;

  /// For a wrong answer: the player's car keeps driving (and may crash).
  final bool drive;
  final Severity severity;

  factory ScenarioOption.fromJson(Map<String, dynamic> j) => ScenarioOption(
        text: j['text'] as String,
        correct: j['correct'] as bool? ?? false,
        drive: j['drive'] as bool? ?? false,
        severity: j['severity'] == 'minor' ? Severity.minor : Severity.fail,
      );
}

/// Moves an agent while the player approaches a decision point.
/// When [from]/[to] are null the agent stays where it is.
class AgentMove {
  const AgentMove(this.agentId, this.from, this.to);
  final String agentId;
  final Vec? from;
  final Vec? to;

  factory AgentMove.fromJson(Map<String, dynamic> j) => AgentMove(
        j['agent'] as String,
        j['from'] == null ? null : Vec.fromJson(j['from']),
        j['to'] == null ? null : Vec.fromJson(j['to']),
      );
}

class ScenarioStep {
  const ScenarioStep({
    required this.stop,
    required this.question,
    required this.options,
    required this.rule,
    required this.why,
    this.focus,
    this.moves = const [],
    this.hold = 0,
    this.only,
    this.blink = false,
    this.unblink = false,
    this.delay = 0,
  });

  final Vec stop;
  final String question;
  final List<ScenarioOption> options;
  final String rule;
  final String why;
  final String? focus;
  final List<AgentMove> moves;

  /// Seconds to let traffic play out after a correct answer.
  final double hold;

  /// After a correct answer only these agents move (null = all in [moves]).
  final List<String>? only;
  final bool blink;
  final bool unblink;
  final double delay;

  factory ScenarioStep.fromJson(Map<String, dynamic> j) => ScenarioStep(
        stop: Vec.fromJson(j['stop']),
        question: j['question'] as String,
        options: [for (final o in j['options'] as List) ScenarioOption.fromJson(o as Map<String, dynamic>)],
        rule: j['rule'] as String,
        why: j['why'] as String,
        focus: j['focus'] as String?,
        moves: [for (final m in (j['moves'] as List? ?? const [])) AgentMove.fromJson(m as Map<String, dynamic>)],
        hold: (j['hold'] as num? ?? 0).toDouble(),
        only: (j['only'] as List?)?.cast<String>(),
        blink: j['blink'] as bool? ?? false,
        unblink: j['unblink'] as bool? ?? false,
        delay: (j['delay'] as num? ?? 0).toDouble(),
      );
}

enum AgentKind { car, ped }

class AgentDef {
  const AgentDef({
    required this.id,
    required this.kind,
    required this.color,
    required this.speed,
    required this.path,
    this.start,
  });

  final String id;
  final AgentKind kind;
  final int color;
  final double speed;
  final PathGeom path;
  final Vec? start;

  factory AgentDef.fromJson(Map<String, dynamic> j) => AgentDef(
        id: j['id'] as String,
        kind: j['kind'] == 'ped' ? AgentKind.ped : AgentKind.car,
        color: parseColor(j['color'] as String),
        speed: (j['speed'] as num).toDouble(),
        path: PathGeom.fromJson(j['path'] as List),
        start: j['start'] == null ? null : Vec.fromJson(j['start']),
      );
}

/// One drawing primitive of the static map (roads, buildings, markings).
class MapShape {
  const MapShape(this.type, this.props);
  final String type;
  final Map<String, dynamic> props;

  double n(String k, [double d = 0]) => (props[k] as num? ?? d).toDouble();
  int? color(String k) => props[k] == null ? null : parseColor(props[k] as String);
  bool flag(String k) => props[k] as bool? ?? false;
}

/// A practical-test scenario, fully described by data so new scenarios
/// need no code.
class Scenario {
  const Scenario({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.topic,
    required this.free,
    required this.reviewed,
    required this.minY,
    required this.maxY,
    required this.map,
    required this.player,
    required this.agents,
    required this.steps,
  });

  final String id;
  final String title;
  final String subtitle;
  final String topic;

  /// Free scenarios are playable without the practical-test pack.
  final bool free;

  /// True once a licensed driving instructor has approved the content.
  final bool reviewed;
  final double minY;
  final double maxY;
  final List<MapShape> map;
  final PathGeom player;
  final List<AgentDef> agents;
  final List<ScenarioStep> steps;

  factory Scenario.fromJson(Map<String, dynamic> j) {
    final view = j['view'] as Map<String, dynamic>? ?? const {};
    final s = Scenario(
      id: j['id'] as String,
      title: j['title'] as String,
      subtitle: j['subtitle'] as String? ?? '',
      topic: j['topic'] as String? ?? '',
      free: j['free'] as bool? ?? false,
      reviewed: j['reviewed'] as bool? ?? false,
      minY: (view['minY'] as num? ?? 0).toDouble(),
      maxY: (view['maxY'] as num? ?? 800).toDouble(),
      map: [
        for (final m in j['map'] as List)
          MapShape((m as Map<String, dynamic>)['t'] as String, m),
      ],
      player: PathGeom.fromJson(j['player'] as List),
      agents: [for (final a in j['agents'] as List) AgentDef.fromJson(a as Map<String, dynamic>)],
      steps: [for (final st in j['steps'] as List) ScenarioStep.fromJson(st as Map<String, dynamic>)],
    );
    s.validate();
    return s;
  }

  /// Throws [FormatException] for content mistakes that would break play.
  void validate() {
    final ids = {for (final a in agents) a.id};
    for (final (i, st) in steps.indexed) {
      final correct = st.options.where((o) => o.correct).length;
      if (correct != 1) {
        throw FormatException('$id step ${i + 1}: expected exactly 1 correct option, found $correct');
      }
      if (st.focus != null && !ids.contains(st.focus)) {
        throw FormatException('$id step ${i + 1}: unknown focus agent ${st.focus}');
      }
      for (final m in st.moves) {
        if (!ids.contains(m.agentId)) {
          throw FormatException('$id step ${i + 1}: unknown agent ${m.agentId}');
        }
      }
    }
  }
}

int parseColor(String hex) {
  var h = hex.replaceFirst('#', '');
  if (h.length == 6) h = 'ff$h';
  return int.parse(h, radix: 16);
}
