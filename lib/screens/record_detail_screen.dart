import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/form_template.dart';
import '../providers/record_provider.dart';
import '../providers/template_provider.dart';
import '../services/team_permissions.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/screen_header.dart';
import '../widgets/status_tag.dart';

class RecordDetailScreen extends StatefulWidget {
  const RecordDetailScreen({
    super.key,
    required this.templateId,
    required this.recordId,
  });

  final String templateId;
  final String recordId;

  @override
  State<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends State<RecordDetailScreen> {
  FormTemplate? _template;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    final provider = context.read<RecordProvider>();
    await Future.wait([
      provider.loadDetail(widget.templateId, widget.recordId),
      _loadTemplate(),
    ]);
  }

  Future<void> _loadTemplate() async {
    final template = await context.read<TemplateProvider>().getTemplate(
      widget.templateId,
    );
    if (!mounted) return;
    setState(() => _template = template);
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _displayValue(Object? value) {
    if (value is List) return value.map((item) => item.toString()).join(', ');
    if (value == null || value.toString().isEmpty) return '—';
    return value.toString();
  }

  Future<void> _confirmDelete() async {
    final shared = _template?.isShared == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete record?'),
        content: Text(
          shared
              ? 'This record will be removed for the whole team after the '
                    'next sync. This action cannot be undone.'
              : 'This record will be removed from this device. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    final deleted = await context.read<RecordProvider>().deleteRecord(
      templateId: widget.templateId,
      recordId: widget.recordId,
    );
    if (!mounted) return;
    if (!deleted) {
      setState(() => _deleting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not delete record.')));
      return;
    }

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Record deleted.')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Consumer<RecordProvider>(
          builder: (context, provider, child) {
            if (provider.isLoadingDetail(widget.recordId)) {
              return const Center(child: CircularProgressIndicator());
            }
            final error = provider.detailError(widget.recordId);
            final details = provider.detailsFor(widget.recordId);
            if (error != null || details == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error ?? 'Not found', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final record = details.record;
            final activeUid = provider.activeUid;
            final canEdit = TeamPermissions.canEditRecord(
              record,
              _template,
              activeUid,
            );
            final canDelete = TeamPermissions.canDeleteRecord(
              record,
              _template,
              activeUid,
            );
            final author = record.authorName?.trim();
            final subtitle = [
              _template?.name ?? 'Form',
              if (record.isShared && author != null && author.isNotEmpty)
                'By $author',
              'version ${record.templateVersion}',
              _formatDate(record.createdAt),
            ].join(' · ');
            final name = details.questions
                .where((question) => question.type.name == 'shortText')
                .map((question) => record.answers[question.id])
                .whereType<String>()
                .firstWhere(
                  (answer) => answer.trim().isNotEmpty,
                  orElse: () => 'Record details',
                );
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                ScreenHeader(
                  title: name,
                  subtitle: subtitle,
                  trailing: StatusTag(status: record.syncStatus),
                ),
                const SizedBox(height: 16),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (
                        var index = 0;
                        index < details.questions.length;
                        index++
                      ) ...[
                        if (index > 0)
                          const Divider(height: 1, color: AppColors.line),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 13,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                details.questions[index].label,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: AppColors.muted,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _displayValue(
                                  record.answers[details.questions[index].id],
                                ),
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (details.questions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No answer details are available.'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (canEdit || canDelete)
                  Row(
                    children: [
                      if (canEdit)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _deleting
                                ? null
                                : () => context.push(
                                    '/templates/${widget.templateId}/records/${widget.recordId}/edit',
                                  ),
                            child: const Text('Edit'),
                          ),
                        ),
                      if (canEdit && canDelete) const SizedBox(width: 10),
                      if (canDelete)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _deleting ? null : _confirmDelete,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: Color(0xFFE6B8B8)),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(_deleting ? 'Deleting...' : 'Delete'),
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
