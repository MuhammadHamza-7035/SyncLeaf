import 'package:flutter/material.dart';

import '../models/form_record.dart';
import '../theme/app_colors.dart';

class StatusTag extends StatelessWidget {
  const StatusTag({super.key, required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, background, foreground) = switch (status) {
      SyncStatus.pending => ('Pending', AppColors.warningBg, AppColors.warningInk),
      SyncStatus.synced => ('Synced', AppColors.successBg, AppColors.successInk),
      SyncStatus.failed => ('Failed', AppColors.errorBg, AppColors.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
