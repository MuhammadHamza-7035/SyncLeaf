import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../models/form_record.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/status_tag.dart';

class SyncStatusScreen extends StatefulWidget {
  const SyncStatusScreen({super.key});

  @override
  State<SyncStatusScreen> createState() => _SyncStatusScreenState();
}

class _SyncStatusScreenState extends State<SyncStatusScreen> {
  bool _retrying = false;
  String? _message;

  Future<void> _retry() async {
    setState(() {
      _retrying = true;
      _message = 'Checking connection...';
    });
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _retrying = false;
      _message = 'Checking connection... Still offline. 5 records remain safely queued.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final pending = mockSyncCounts[SyncStatus.pending] ?? 4;
    final synced = mockSyncCounts[SyncStatus.synced] ?? 95;
    final failed = mockSyncCounts[SyncStatus.failed] ?? 1;
    final queue = mockRecords
        .where(
          (record) =>
              record.syncStatus == SyncStatus.pending ||
              record.syncStatus == SyncStatus.failed,
        )
        .toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Sync status',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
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
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '● Offline',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.warningInk,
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
                color: AppColors.warningBg,
                border: Border.all(color: const Color(0xFFF2D59B)),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Offline',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppColors.warningInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Records are safe on this device and will upload when you reconnect.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.warningInk, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SyncStat(
                    value: '$pending',
                    label: 'Pending',
                    color: AppColors.warningInk,
                    background: AppColors.warningBg,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SyncStat(
                    value: '$synced',
                    label: 'Synced',
                    color: AppColors.successInk,
                    background: AppColors.successBg,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SyncStat(
                    value: '$failed',
                    label: 'Failed',
                    color: AppColors.error,
                    background: AppColors.errorBg,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < queue.length; index++) ...[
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
                            queue[index].answers['full_name']?.toString() ??
                                'Record',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Patient Intake',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    StatusTag(status: queue[index].syncStatus),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _retrying ? null : _retry,
                child: Text(_retrying ? 'Checking...' : 'Retry now'),
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.tealSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _message!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.tealDark,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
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
    required this.background,
  });

  final String value;
  final String label;
  final Color color;
  final Color background;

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
