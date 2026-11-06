import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/card_heading.dart';
import '../../../core/widgets/glow_card.dart';

/// Five daily finance headlines. Slots stay empty until the news feed is connected.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, this.headlines = const []});

  static const slots = 5;

  final List<String> headlines;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CardHeading(
            icon: Icons.newspaper_outlined,
            title: 'Haberler',
            subtitle: 'Günün önemli 5 finans haberi',
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < slots; i++) ...[
            if (i > 0) Divider(height: 1, color: colors.surfaceAlt),
            _NewsSlot(index: i + 1, text: i < headlines.length ? headlines[i] : null),
          ],
        ],
      ),
    );
  }
}

class _NewsSlot extends StatelessWidget {
  const _NewsSlot({required this.index, required this.text});

  final int index;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      label: text == null ? '$index. haber yeri' : '$index. haber: $text',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: colors.surfaceAlt, shape: BoxShape.circle),
              child: Text(
                '$index',
                style: TextStyle(color: colors.primary, fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textPrimary, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
