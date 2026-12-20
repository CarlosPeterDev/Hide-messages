import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n.dart';
import 'theme.dart';

/// "Suspicion gauge": hidden ÷ visible byte ratio. The bigger the secret is
/// compared with the cover text, the easier it is to notice something is off.
class SuspicionGauge extends StatelessWidget {
  const SuspicionGauge({super.key, required this.ratio});

  final double ratio;

  @override
  Widget build(BuildContext context) {
    final pct = math.min(1.0, ratio / 5);
    final (String status, Color color, List<Color> bar) = ratio <= 1
        ? (tr('safe'), Neon.green, const [Color(0xFF00FF88), Color(0xFF00FFF5)])
        : ratio <= 3
            ? (tr('suspicious'), Neon.yellow, const [Color(0xFFFFE600), Color(0xFFFF8800)])
            : (tr('critical'), Neon.pink, const [Color(0xFFFF00A8), Color(0xFFFF0040)]);

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  tr('gauge_title'),
                  style: Neon.display(size: 9, weight: FontWeight.w400, color: Neon.textDim),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(status, style: Neon.display(size: 10, color: color, letterSpacing: 2, shadows: Neon.textGlow(color))),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Neon.borderDim),
            ),
            clipBehavior: Clip.antiAlias,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeInOut,
              alignment: Alignment.centerLeft,
              widthFactor: pct.clamp(0.02, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(colors: bar),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 8)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final label in [tr('safe'), tr('suspicious'), tr('critical')])
                Text(label, style: Neon.mono(size: 9, color: Neon.textDim)),
            ],
          ),
        ],
      ),
    );
  }
}
