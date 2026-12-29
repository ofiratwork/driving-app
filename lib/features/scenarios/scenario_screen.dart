import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/flags.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../practical/practical_pack_screen.dart';
import 'scenario.dart';
import 'scenario_engine.dart';
import 'scenario_game.dart';

/// Free scenarios are open to everyone; the rest need the practical-test pack.
bool canPlay(Scenario s) => s.free || kUnlockAll;

class ScenarioScreen extends ConsumerWidget {
  const ScenarioScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(scenariosProvider);
    return all.when(
      data: (list) {
        final s = list.where((x) => x.id == id).firstOrNull;
        if (s == null) return const Scaffold(body: Center(child: Text('התרחיש לא נמצא')));
        // Paid scenarios are only playable in the unlocked preview build. Any other
        // way in (home, "next scenario", a direct link) lands on the payment page.
        if (!canPlay(s)) return const PracticalPackScreen();
        return _ScenarioPlayer(key: ValueKey(s.id), scenario: s, all: list);
      },
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('שגיאה: $e'))),
    );
  }
}

class _ScenarioPlayer extends ConsumerStatefulWidget {
  const _ScenarioPlayer({super.key, required this.scenario, required this.all});
  final Scenario scenario;
  final List<Scenario> all;

  @override
  ConsumerState<_ScenarioPlayer> createState() => _ScenarioPlayerState();
}

class _ScenarioPlayerState extends ConsumerState<_ScenarioPlayer> {
  late ScenarioEngine engine;
  late ScenarioGame game;
  bool recorded = false;

  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _start();
    // Redraw the countdown bar while a question is open.
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted && engine.phase == Phase.ask) setState(() {});
    });
  }

  void _start() {
    engine = ScenarioEngine(widget.scenario)..addListener(_onEngine);
    game = ScenarioGame(engine);
    recorded = false;
    ref.read(analyticsProvider).log('scenario_start', {'id': widget.scenario.id});
  }

  void _restart() {
    engine.removeListener(_onEngine);
    setState(_start);
  }

  void _onEngine() {
    if (engine.finished && !recorded) {
      recorded = true;
      ref.read(progressProvider.notifier).finishScenario(widget.scenario.id, stars: engine.stars, points: engine.score);
      ref.read(analyticsProvider).log('scenario_finish', {
        'id': widget.scenario.id,
        'stars': engine.stars,
        'mistakes': engine.mistakes,
      });
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    engine.removeListener(_onEngine);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scenario;
    final h = MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: AppBar(title: Text(s.title)),
      body: Column(children: [
        SizedBox(
          height: (h * .48).clamp(260.0, 560.0),
          child: Stack(children: [
            Positioned.fill(child: ClipRect(child: GameWidget(game: game))),
            PositionedDirectional(
              top: 10,
              start: 10,
              child: _Hud(engine.finished
                  ? 'הושלם'
                  : 'החלטה ${(engine.stepIndex + 1).clamp(1, s.steps.length)} מתוך ${s.steps.length}'),
            ),
          ]),
        ),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: _panel(context))),
      ]),
    );
  }

  Widget _panel(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final step = engine.step;
    switch (engine.phase) {
      case Phase.approach:
      case Phase.outro:
        return const _Waiting('נוסעים… שימו לב לסביבה');
      case Phase.ask:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(step!.question, style: t.titleLarge),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: engine.timeLeft,
              minHeight: 6,
              backgroundColor: AppColors.line,
              valueColor: AlwaysStoppedAnimation(engine.timeLeft < .3 ? AppColors.red : AppColors.blue),
            ),
          ),
          const SizedBox(height: 12),
          // The engine shuffles the options, so their position is never a hint.
          for (var k = 0; k < engine.options.length; k++) ...[
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                alignment: AlignmentDirectional.centerStart,
                backgroundColor: AppColors.card,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                textStyle: const TextStyle(fontFamily: 'Heebo', fontSize: 16, fontWeight: FontWeight.w500),
              ),
              onPressed: () => engine.answer(k),
              child: Text(engine.options[k].text),
            ),
            const SizedBox(height: 10),
          ],
        ]);
      case Phase.resolve:
      case Phase.wrong:
        final fb = engine.feedback;
        if (fb == null) return const _Waiting('רגע…');
        final good = fb.kind != FeedbackKind.fail;
        return FeedbackCard(
          good: fb.kind == FeedbackKind.correct,
          title: fb.title,
          rule: fb.rule,
          body: fb.why,
          action: good
              ? FilledButton(onPressed: engine.proceed, child: const Text('ממשיכים'))
              : FilledButton(onPressed: engine.retry, child: const Text('ננסה שוב את הרגע הזה')),
        );
      case Phase.done:
        return _result(context);
    }
  }

  Widget _result(BuildContext context) {
    final idx = widget.all.indexWhere((x) => x.id == widget.scenario.id);
    final next = idx >= 0 && idx < widget.all.length - 1 ? widget.all[idx + 1] : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(child: Stars(engine.stars, size: 48)),
      const SizedBox(height: 8),
      Center(
        child: Text(engine.mistakes == 0 ? 'נסיעה נקייה' : 'סיימת את התרחיש',
            style: Theme.of(context).textTheme.headlineSmall),
      ),
      Center(
        child: Text(
          '${engine.score} נקודות · ${engine.mistakes == 0 ? 'בלי טעויות' : '${engine.mistakes} טעויות בדרך'}',
          style: const TextStyle(color: AppColors.mute),
        ),
      ),
      if (engine.fails > 0)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('בטסט אמיתי, טעות פוסלת אחת מספיקה כדי להיכשל. שחק שוב עד שתעבור נקי.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w700)),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _restart, child: const Text('לשחק שוב')),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => next == null
            ? context.pushReplacement('/pack')
            : context.pushReplacement(canPlay(next) ? '/scenario/${next.id}' : '/pack'),
        child: Text(next == null || !canPlay(next) ? 'עוד תרחישים בחבילת הטסט המעשי' : 'לתרחיש הבא: ${next.title}'),
      ),
    ]);
  }
}

class _Hud extends StatelessWidget {
  const _Hud(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xc70a1423), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
      );
}

class _Waiting extends StatelessWidget {
  const _Waiting(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 120,
        child: Center(child: Text(text, style: const TextStyle(color: AppColors.mute, fontSize: 16))),
      );
}
