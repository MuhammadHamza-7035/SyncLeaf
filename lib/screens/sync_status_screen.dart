import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/form_record.dart';
import '../providers/sync_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/status_tag.dart';

class SyncStatusScreen extends StatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  State<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends State<SyncStatusScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(context.read<SyncProvider>().refresh());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Consumer<SyncProvider>(
          builder: (context, sync, child) {
            final online = sync.isOnline;
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sync status',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                            ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: online
                            ? AppColors.successBg
                            : AppColors.warningBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        online ? '● Online' : '● Offline',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: online
                              ? AppColors.successInk
                              : AppColors.warningInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: online ? AppColors.successBg : AppColors.warningBg,
                    border: Border.all(
                      color: online
                          ? const Color(0xFFB5DFC7)
                          : const Color(0xFFF2D59B),
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        online ? 'Connection available' : 'Offline',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: online
                              ? AppColors.successInk
                              : AppColors.warningInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        online
                            ? 'Local changes can be uploaded securely to your account.'
                            : 'Records are safe on this device and will upload when you reconnect.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: online
                              ? AppColors.successInk
                              : AppColors.warningInk,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _SyncStat(
                        value: '${sync.countFor(SyncStatus.pending)}',
                        label: 'Pending',
                        color: AppColors.warningInk,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SyncStat(
                        value: '${sync.countFor(SyncStatus.synced)}',
                        label: 'Synced',
                        color: AppColors.successInk,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SyncStat(
                        value: '${sync.countFor(SyncStatus.failed)}',
                        label: 'Failed',
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (sync.queue.isEmpty)
                  AppCard(
                    child: Text(
                      'No pending or failed items.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                    ),
                  )
                else
                  for (var index = 0; index < sync.queue.length; index++) ...[
                    if (index > 0) const SizedBox(height: 9),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sync.queue[index].title,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  sync.queue[index].subtitle,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          StatusTag(status: sync.queue[index].status),
                        ],
                      ),
                    ),
                  ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: sync.syncing
                        ? null
                        : () => unawaited(
                            context.read<SyncProvider>().retryNow(),
                          ),
                    child: Text(sync.syncing ? 'Uploading...' : 'Retry now'),
                  ),
                ),
                if (sync.message != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppColors.tealSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      sync.message!,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.tealDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                if (sync.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    sync.error!,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppColors.error),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SyncStat extends StatelessWidget {
  const _SyncStat({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
