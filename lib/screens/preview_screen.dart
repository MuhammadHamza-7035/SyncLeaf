import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/template_provider.dart';
import '../models/form_question.dart';
import '../models/form_template.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/screen_header.dart';

class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key, required this.templateId});

  final String templateId;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  FormTemplate? _template;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTemplate();
  }

  Future<void> _loadTemplate() async {
    final template = await context.read<TemplateProvider>().getTemplate(
      widget.templateId,
    );
    if (!mounted) return;
    setState(() {
      _template = template;
      _loading = false;
      _error = template == null ? 'Not found' : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Preview')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _loadTemplate,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final template = _template;
    if (template == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Preview')),
        body: const Center(child: Text('Template not found.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Preview')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ScreenHeader(
              title: template.name,
              subtitle: 'Version ${template.version} · Read-only view',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.tealSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Read-only',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.tealDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Read-only view of what data collectors will see.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: template.questions.isEmpty
                  ? Text(
                      'No questions added yet.',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppColors.muted),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (
                          var index = 0;
                          index < template.questions.length;
                          index++
                        ) ...[
                          if (index > 0) const SizedBox(height: 14),
                          _PreviewQuestion(question: template.questions[index]),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            AppPrimaryButton(
              label: 'Use this template',
              onPressed: () =>
                  context.push('/templates/${widget.templateId}/records/new'),
            ),
            const SizedBox(height: 10),
            AppSecondaryButton(
              label: 'Back to editing',
              onPressed: () => context.pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewQuestion extends StatelessWidget {
  const _PreviewQuestion({required this.question});

  final FormQuestion question;

  @override
  Widget build(BuildContext context) {
    final label = Row(
      children: [
        Expanded(
          child: Text(
            question.label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (question.required)
          Text(
            '*',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: AppColors.error, fontWeight: FontWeight.w600),
          ),
      ],
    );

    if (question.type == QuestionType.checkboxes) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label,
          const SizedBox(height: 4),
          for (final option in question.options)
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  const SizedBox(
                    width: 48,
                    child: Center(
                      child: Checkbox(value: false, onChanged: null),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      option,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    if (question.type == QuestionType.singleChoice) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label,
          const SizedBox(height: 4),
          RadioGroup<String>(
            groupValue: null,
            onChanged: (_) {},
            child: Column(
              children: [
                for (final option in question.options)
                  RadioListTile<String>(
                    value: option,
                    title: Text(
                      option,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    enabled: false,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ],
      );
    }

    final input = switch (question.type) {
      QuestionType.shortText => TextField(
        enabled: false,
        decoration: const InputDecoration(hintText: 'Short text answer'),
      ),
      QuestionType.longText => TextField(
        enabled: false,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Long text answer'),
      ),
      QuestionType.number => TextField(
        enabled: false,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(hintText: _numberHint(question)),
      ),
      QuestionType.date => TextField(
        enabled: false,
        decoration: const InputDecoration(
          hintText: 'Select a date',
          suffixIcon: Icon(Icons.calendar_today_outlined),
        ),
      ),
      QuestionType.checkboxes => const SizedBox.shrink(),
      QuestionType.singleChoice => const SizedBox.shrink(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [label, const SizedBox(height: 6), input],
    );
  }

  String _numberHint(FormQuestion question) {
    if (question.min != null && question.max != null) {
      return '${question.min} – ${question.max}';
    }
    return 'Number';
  }
}
