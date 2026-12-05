import 'dart:async';

import 'package:flutter/material.dart';

import '../services/export_service.dart';
import '../services/summary_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/screen_header.dart';

class ExportSummaryScreen extends StatefulWidget {
  const ExportSummaryScreen({super.key, required this.templateId});

  final String templateId;

  @override
  State<ExportSummaryScreen> createState() => _ExportSummaryScreenState();
}

class _ExportSummaryScreenState extends State<ExportSummaryScreen> {
  final ExportService _exportService = ExportService();
  ExportData? _data;
  bool _loading = true;
  bool _notFound = false;
  bool _exporting = false;
  String? _error;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _notFound = false;
      _error = null;
    });
    try {
      final data = await _exportService.load(widget.templateId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _notFound =
            error is StateError && error.message == 'Template not found.';
        _error = _notFound ? null : 'Could not load export summary. $error';
        _loading = false;
      });
    }
  }

  Future<void> _export() async {
    final data = _data;
    if (data == null) return;
    setState(() {
      _exporting = true;
      _message = null;
      _error = null;
    });
    try {
      await _exportService.exportAndShare(data);
      if (!mounted) return;
      setState(() {
        _message = 'Prepared ${data.filename} for share sheet.';
        _exporting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not prepare the spreadsheet. $error';
        _exporting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_notFound) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Not found')),
      );
    }
    if (_error != null && _data == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    final data = _data!;
    final summary = data.summary;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ScreenHeader(
              title: 'Export summary',
              subtitle: '${data.template.name} · local records',
            ),
            const SizedBox(height: 16),
            if (data.template.isShared) ...[
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_outlined,
                      size: 18,
                      color: AppColors.warningInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "This file contains other people's data. Share it only "
                        'with people who are allowed to see it.',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.warningInk,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.tealDark,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total entries',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: const Color(0xFFCBE3E0)),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${summary.totalRecords}',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: AppColors.surface,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Ready to export for analysis',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: const Color(0xFFCBE3E0)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final question in summary.checkboxQuestions) ...[
              AppCard(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.label,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 11),
                    for (
                      var index = 0;
                      index < question.options.length;
                      index++
                    ) ...[
                      if (index > 0) const SizedBox(height: 11),
                      _SummaryBar(option: question.options[index]),
                    ],
                    if (question.options.isEmpty)
                      Text(
                        'No options in this question.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            for (final question in summary.singleChoiceQuestions) ...[
              AppCard(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.label,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 11),
                    for (
                      var index = 0;
                      index < question.options.length;
                      index++
                    ) ...[
                      if (index > 0) const SizedBox(height: 11),
                      _SummaryBar(option: question.options[index]),
                    ],
                    if (question.options.isEmpty)
                      Text(
                        'No options in this question.',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            for (final question in summary.numberQuestions) ...[
              Text(
                question.label.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: _AgeStat(
                      value: question.average?.toString() ?? '—',
                      label: 'Average',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _AgeStat(
                      value: question.minimum?.toString() ?? '—',
                      label: 'Minimum',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _AgeStat(
                      value: question.maximum?.toString() ?? '—',
                      label: 'Maximum',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (summary.checkboxQuestions.isEmpty &&
                summary.singleChoiceQuestions.isEmpty &&
                summary.numberQuestions.isEmpty)
              AppCard(
                child: Text(
                  summary.totalRecords == 0
                      ? 'No records or summary questions yet.'
                      : 'No checkbox, single choice or number questions to summarize.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted),
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _exporting ? null : _export,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: AppColors.lime,
                  foregroundColor: AppColors.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _exporting
                      ? 'Preparing spreadsheet...'
                      : 'Export to Excel (.xlsx)',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This file contains patient data and is not encrypted. Store and share it carefully.',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: AppColors.muted, height: 1.55),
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
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: AppColors.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({required this.option});

  final OptionSummary option;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(option.option, style: Theme.of(context).textTheme.bodySmall),
            Text(
              '${option.count} (${option.percent}%)',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 7,
            child: Stack(
              children: [
                Container(color: AppColors.tealSoft),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: option.percent.clamp(0, 100) / 100,
                  child: Container(color: AppColors.teal),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AgeStat extends StatelessWidget {
  const _AgeStat({required this.value, required this.label});

  final String value;
  final String label;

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
                ?.copyWith(fontWeight: FontWeight.w700),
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
