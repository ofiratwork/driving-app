import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';

/// "Fake door" for the paid practical-test pack: measures demand before the
/// 30 scenarios are built. Spec gate: at least 3% of users tap "I want it".
class PracticalPackScreen extends ConsumerStatefulWidget {
  const PracticalPackScreen({super.key});

  @override
  ConsumerState<PracticalPackScreen> createState() => _PracticalPackScreenState();
}

class _PracticalPackScreenState extends ConsumerState<PracticalPackScreen> {
  static const features = [
    ('30 תרחישי כביש אינטראקטיביים', 'צמתים, כיכרות, הולכי רגל, נתיבים, עקיפה וחניה'),
    ('מבחן דמה מעשי', '6 תרחישים ברצף עם ציון עבר/נכשל, כמו בטסט'),
    ('צ׳קליסט בוחן', 'מה פוסל מיד ומה רק הערה'),
    ('מדריך ליום הטסט', 'מה להביא, מה קורה ברכב ומה עושים אחרי'),
    ('תוכנית אחרי כישלון', 'בוחרים מה הבוחן כתב ומקבלים תרגול ממוקד'),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(progressProvider.notifier).viewPracticalPack();
      ref.read(analyticsProvider).log('practical_pack_view');
    });
  }

  @override
  Widget build(BuildContext context) {
    final joined = ref.watch(progressProvider).joinedPracticalWaitlist;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('חבילת הטסט המעשי')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('רק כ-38% עוברים את הטסט המעשי בפעם הראשונה', style: t.headlineSmall),
          const SizedBox(height: 8),
          const Text(
            'רוב הכישלונות הם החלטה לא נכונה בצומת, בכיכר או מול הולך רגל. כאן מתרגלים בדיוק את הרגעים האלה, עד שזה אוטומטי.',
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: AppColors.blueSoft, borderRadius: BorderRadius.circular(10)),
            child: const Text('החבילה עדיין בבנייה. אם נבנה אותה, היא תכלול:',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          for (final (title, sub) in features)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule, color: AppColors.mute),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(sub),
            ),
          const SizedBox(height: 18),
          Center(
            child: Text('49 ₪', style: t.headlineLarge),
          ),
          const Center(child: Text('מחיר מתוכנן, תשלום חד-פעמי, בלי מנוי. עדיין אי אפשר לקנות.', style: TextStyle(color: AppColors.mute))),
          const SizedBox(height: 16),
          if (joined)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.blueSoft, borderRadius: BorderRadius.circular(14)),
              child: const Text('תודה! החבילה עדיין בבנייה, והלחיצה שלך עוזרת לנו להחליט אם לבנות אותה.',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            )
          else
            FilledButton(
              onPressed: () {
                ref.read(progressProvider.notifier).joinPracticalWaitlist();
                ref.read(analyticsProvider).log('practical_pack_waitlist');
              },
              child: const Text('אני רוצה את החבילה'),
            ),
          const SizedBox(height: 10),
          const Text('בינתיים, 2 תרחישים פתוחים בחינם במסך הבית.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.mute)),
        ],
      ),
    );
  }
}
