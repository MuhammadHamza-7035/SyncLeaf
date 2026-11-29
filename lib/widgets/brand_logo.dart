import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final markSize = compact ? 34.0 : 56.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: markSize,
          height: markSize,
          decoration: BoxDecoration(
            color: AppColors.tealDark,
            borderRadius: BorderRadius.circular(compact ? 11 : 18),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.eco_outlined,
            size: compact ? 22 : 32,
            color: AppColors.lime,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'SyncLeaf',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
        ),
      ],
    );
  }
}
