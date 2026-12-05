import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/form_record.dart';
import '../models/form_template.dart';
import '../providers/record_provider.dart';
import '../providers/template_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/screen_header.dart';
import '../widgets/status_tag.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key, required this.templateId});

  final String templateId;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  String _query = '';
  FormTemplate? _template;
  bool _templateLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadTemplate();
      context.read<RecordProvider>().loadRecords(widget.templateId);
    });
  }

  Future<void> _loadTemplate() async {
    final template = await context.read<TemplateProvider>().getTemplate(
      widget.templateId,
    );
    if (!mounted) return;
    setState(() {
      _template = template;
      _templateLoaded = true;
    });
  }

  @override
  void didUpdateWidget(covariant RecordsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.templateId != widget.templateId) {
      _query = '';
      _template = null;
      _templateLoaded = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadTemplate();
        context.read<RecordProvider>().loadRecords(widget.templateId);
      });
    }
  }

  String _stringify(Object? value) {
    if (value is Iterable) return value.map(_stringify).join(' ');
    if (value is Map) {
      return value.entries
          .map((entry) => '${entry.key} ${_stringify(entry.value)}')
          .join(' ');
    }
    return value?.toString() ?? '';
  }

  bool _matchesQuery(FormRecord record) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    final text = record.answers.entries
        .map((entry) => '${entry.key} ${_stringify(entry.value)}')
        .join(' ')
        .toLowerCase();
    return text.contains(query);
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

  String _metaLine(FormRecord record) {
    final date = _formatDate(record.createdAt);
    if (!record.isShared) return date;
    final author = record.authorName?.trim();
    return author == null || author.isEmpty
        ? 'By unknown author · $date'
        : 'By $author · $date';
  }

  String _summary(FormRecord record) {
    final titleQuestionId = _template?.questions
        .where((question) => question.type.name == 'shortText')
        .firstOrNull
        ?.id;
    return record.answers.entries
        .where(
          (entry) => entry.key != titleQuestionId && entry.key != 'visit_date',
        )
        .map((entry) => _stringify(entry.value).replaceAll(' ', ', '))
        .where((value) => value.isNotEmpty)
        .join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    if (_templateLoaded && _template == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Not found')),
      );
    }
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Consumer<RecordProvider>(
          builder: (context, provider, child) {
            if (provider.isLoadingRecords(widget.templateId)) {
              return const Center(child: CircularProgressIndicator());
            }
            final error = provider.recordsError(widget.templateId);
            if (error != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () =>
                            provider.loadRecords(widget.templateId),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final allRecords = provider.recordsFor(widget.templateId);
            final records = allRecords.where(_matchesQuery).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                ScreenHeader(
                  title: '${_template?.name ?? 'Form'} records',
                  subtitle: '${allRecords.length} entries stored locally',
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Search by name or answer',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 14),
                AppPrimaryButton(
                  label: 'New record',
                  icon: Icons.add,
                  onPressed: () => context.push(
                    '/templates/${widget.templateId}/records/new',
                  ),
                ),
                const SizedBox(height: 14),
                if (records.isEmpty)
                  _EmptyRecordsState(hasQuery: _query.trim().isNotEmpty)
                else
                  ...records.map(
                    (record) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppColors.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.push(
                            '/templates/${widget.templateId}/records/${record.id}',
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        provider.titleFor(
                                          widget.templateId,
                                          record.id,
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _summary(record),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(color: AppColors.muted),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _metaLine(record),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(color: AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusTag(status: record.syncStatus),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                AppSecondaryButton(
                  label: 'Export / Summary',
                  onPressed: () =>
                      context.push('/templates/${widget.templateId}/summary'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EmptyRecordsState extends StatelessWidget {
  const _EmptyRecordsState({required this.hasQuery});

  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off_outlined,
            color: AppColors.muted,
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            hasQuery ? 'No matching records' : 'No records yet',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            hasQuery
                ? 'Try another name or answer.'
                : 'Create a new record to get started.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
