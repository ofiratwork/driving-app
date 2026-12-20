import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class StatPill extends StatelessWidget {
  const StatPill(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
      );
}

class AppBarStats extends StatelessWidget {
  const AppBarStats({super.key, required this.points, required this.streak});
  final int points;
  final int streak;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          StatPill('$points נק׳'),
          const SizedBox(width: 8),
          StatPill('🔥 $streak'),
        ]),
      );
}

/// A large tappable row used on the home screen.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.badge,
    this.onTap,
    this.locked = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback? onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: iconColor, borderRadius: BorderRadius.circular(14)),
              child: Icon(locked ? Icons.lock : icon, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: AppColors.mute, fontSize: 14)),
              ]),
            ),
            if (badge != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: AppColors.blueSoft, borderRadius: BorderRadius.circular(99)),
                child: Text(badge!, style: const TextStyle(color: AppColors.blue, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class FeedbackCard extends StatelessWidget {
  const FeedbackCard(
      {super.key, required this.good, required this.title, this.rule, required this.body, this.action, this.image});
  final bool good;
  final String title;
  final String? rule;
  final String body;
  final Widget? action;

  /// Optional image URL shown under the title (theory mistakes list).
  final String? image;

  @override
  Widget build(BuildContext context) {
    final c = good ? AppColors.ok : AppColors.red;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .1),
        border: Border.all(color: c, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (rule != null) ...[
          const SizedBox(height: 6),
          Text(rule!, style: const TextStyle(color: AppColors.mute, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
        if (image != null) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(image!,
                height: 120,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (c, e, st) => const SizedBox.shrink()),
          ),
        ],
        if (body.isNotEmpty) ...[const SizedBox(height: 4), Text(body)],
        if (action != null) ...[const SizedBox(height: 12), action!],
      ]),
    );
  }
}

class Stars extends StatelessWidget {
  const Stars(this.n, {super.key, this.size = 18});
  final int n;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(i < n ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: AppColors.yellow),
        ],
      );
}
