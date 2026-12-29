import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../core/flags.dart';
import '../progress/progress.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final today = ref.watch(clockProvider)();
    final bank = ref.watch(questionBankProvider);
    final scenarios = ref.watch(scenariosProvider);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('סיבוב'),
        actions: [AppBarStats(points: progress.points, streak: progress.streakOn(today))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          bank.when(
            data: (b) {
              final readiness = progress.readiness(b);
              return _ReadinessCard(
                readiness: readiness,
                lastMocks: progress.lastMocks,
                coverage: progress.coverageCounts(b),
                ready: progress.examReady,
                sample: b.isSample,
              );
            },
            loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('שגיאה בטעינת השאלות: $e'),
          ),
          const SizedBox(height: 20),
          Text('תיאוריה · חינם, בלי פרסומות', style: t.titleLarge),
          const SizedBox(height: 10),
          ActionTile(
            icon: Icons.bolt,
            iconColor: AppColors.blue,
            title: 'שיעור יומי',
            subtitle: '10 שאלות עם משוב מיידי',
            badge: '5 דק׳',
            onTap: () => context.push('/quiz/lesson'),
          ),
          const SizedBox(height: 10),
          if (bank.hasValue && progress.weakQuestions(bank.requireValue).isNotEmpty) ...[
            ActionTile(
              icon: Icons.replay,
              iconColor: AppColors.red,
              title: 'תרגול טעויות',
              subtitle: '${progress.weakQuestions(bank.requireValue).length} שאלות שעוד לא נסגרו',
              onTap: () => context.push('/quiz/weak'),
            ),
            const SizedBox(height: 10),
          ],
          ActionTile(
            icon: Icons.timer_outlined,
            iconColor: AppColors.ink,
            title: 'מבחן דמה',
            subtitle: '${ExamRules.questions} שאלות, ${ExamRules.minutes} דקות, עוברים עם ${ExamRules.passCorrect}',
            onTap: () => context.push('/quiz/mock'),
          ),
          const SizedBox(height: 24),
          Text('הכנה לטסט המעשי', style: t.titleLarge),
          const SizedBox(height: 4),
          const Text('מחליטים בצומת, בכיכר ומול הולכי רגל, ורואים מה קורה.', style: TextStyle(color: AppColors.mute)),
          const SizedBox(height: 10),
          ...scenarios.when(
            data: (list) => [
              for (final s in list) ...[
                ActionTile(
                  icon: _topicIcon(s.topic),
                  iconColor: s.free || kUnlockAll ? AppColors.ok : AppColors.mute,
                  title: s.title,
                  subtitle: s.subtitle,
                  locked: !s.free && !kUnlockAll,
                  badge: s.free ? 'חינם' : (kUnlockAll ? 'תצוגה מקדימה' : null),
                  onTap: () => s.free || kUnlockAll ? context.push('/scenario/${s.id}') : context.push('/pack'),
                ),
                if ((progress.scenarioStars[s.id] ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 84, top: 4),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: Stars(progress.scenarioStars[s.id]!)),
                  ),
                const SizedBox(height: 10),
              ],
            ],
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (e, _) => [Text('שגיאה בטעינת התרחישים: $e')],
          ),
          _PackCard(onTap: () => context.push('/pack')),
          const SizedBox(height: 20),
          const Text(
            'מקור שאלות התיאוריה: מאגר השאלות של משרד התחבורה (data.gov.il). התרחישים טרם נבדקו על ידי מורה נהיגה מוסמך. האפליקציה אינה אפליקציה רשמית של משרד התחבורה.',
            style: TextStyle(color: AppColors.mute, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

IconData _topicIcon(String topic) => switch (topic) {
      'כיכרות' => Icons.roundabout_right,
      'הולכי רגל' => Icons.directions_walk,
      'עקיפה' => Icons.local_shipping,
      'מיוחד' => Icons.emergency,
      _ => Icons.traffic,
    };

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard(
      {required this.readiness,
      required this.lastMocks,
      required this.coverage,
      required this.ready,
      required this.sample});
  final int readiness;
  final List<MockResult> lastMocks;
  final ({int counted, int needed}) coverage;
  final bool ready;
  final bool sample;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.blue, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('מוכנות למבחן התיאוריה', style: TextStyle(color: Color(0xffd6e4f7), fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text('$readiness%',
            style: const TextStyle(fontFamily: 'Rubik', fontSize: 44, fontWeight: FontWeight.w800, color: Colors.white, height: 1)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: readiness / 100,
            minHeight: 8,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation(AppColors.yellow),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          lastMocks.isEmpty
              ? 'מבחני דמה (70%): עוד לא עשית. נחשבים 3 האחרונים.'
              : 'מבחני דמה (70%): ${lastMocks.map((m) => '${m.correct}/${m.total}').join(', ')}'
                  '${lastMocks.length < 3 ? ' · חסרים ${3 - lastMocks.length}' : ''}',
          style: const TextStyle(color: Color(0xffd6e4f7), fontSize: 13),
        ),
        Text(
          'תרגול בכל הנושאים (30%): ${coverage.counted} מתוך ${coverage.needed} תשובות נכונות',
          style: const TextStyle(color: Color(0xffd6e4f7), fontSize: 13),
        ),
        const SizedBox(height: 6),
        Text(
          !ready
              ? 'המטרה: 3 מבחני דמה ברצף עם 90% ומעלה. עד אז המד לא עולה מעל 90%.'
              : readiness >= 100
                  ? 'עברת 3 מבחני דמה ברצף ב-90% ומעלה ותרגלת את כל הנושאים. מוכנים למבחן!'
                  : 'עברת 3 מבחני דמה ברצף ב-90% ומעלה. כדי להגיע ל-100%, תרגל עוד שאלות בכל הנושאים.',
          style: const TextStyle(color: Colors.white),
        ),
        if (sample) ...[
          const SizedBox(height: 8),
          const Text('גרסת פיתוח: שאלות לדוגמה בלבד.', style: TextStyle(color: Color(0xffd6e4f7), fontSize: 12)),
        ],
      ]),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            const Icon(Icons.lock_outline, color: AppColors.yellow, size: 34),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('חבילת הטסט המעשי',
                    style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.w700, fontSize: 18, color: Colors.white)),
                SizedBox(height: 2),
                Text('בבנייה: 30 תרחישים, מבחן דמה מעשי וצ׳קליסט בוחן', style: TextStyle(color: Color(0xffa9b4c1), fontSize: 14)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(99)),
              child: const Text('49 ₪', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            ),
          ]),
        ),
      ),
    );
  }
}
