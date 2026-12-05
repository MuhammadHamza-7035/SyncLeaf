import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/template_provider.dart';
import '../models/form_question.dart';
import '../models/form_template.dart';
import '../services/question_validator.dart';
import '../services/team_permissions.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/screen_header.dart';

class FormBuilderScreen extends StatefulWidget {
  const FormBuilderScreen({super.key, this.templateId});

  final String? templateId;

  @override
  State<FormBuilderScreen> createState() => _FormBuilderScreenState();
}

class _FormBuilderScreenState extends State<FormBuilderScreen> {
  FormTemplate? _template;
  bool _loading = true;
  String? _loadError;
  late final TextEditingController _nameController = TextEditingController();
  final List<_QuestionDraft> _questions = [];
  int _nextQuestionId = 0;

  @override
  void initState() {
    super.initState();
    _loadTemplate();
  }

  Future<void> _loadTemplate() async {
    if (widget.templateId == null) {
      setState(() {
        _loading = false;
        _nameController.text = '';
      });
      return;
    }
    final template = await context.read<TemplateProvider>().getTemplate(
      widget.templateId!,
    );
    if (!mounted) return;
    setState(() {
      _template = template;
      _loading = false;
      _loadError = template == null ? 'Not found' : null;
      if (template != null) {
        _nameController.text = template.name;
        _questions
          ..clear()
          ..addAll(template.questions.map(_QuestionDraft.fromQuestion));
      }
    });
  }

  String get _displayName {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) return name;
    return widget.templateId == null ? 'New form' : 'Form builder';
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final question in _questions) {
      question.dispose();
    }
    super.dispose();
  }

  void _addQuestion() {
    setState(() {
      _nextQuestionId++;
      _questions.add(
        _QuestionDraft(
          id: 'question-${DateTime.now().microsecondsSinceEpoch}-$_nextQuestionId',
          label: 'New question',
          type: QuestionType.shortText,
        ),
      );
    });
  }

  void _reorderQuestions(int oldIndex, int newIndex) {
    setState(() {
      final question = _questions.removeAt(oldIndex);
      _questions.insert(newIndex, question);
    });
  }

  Future<void> _deleteQuestion(_QuestionDraft question) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete question?'),
        content: const Text('This question will be removed from the form.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _questions.remove(question));
    question.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a form name before saving.')),
      );
      return;
    }

    final questions = _questions
        .map(
          (draft) => FormQuestion(
            id: draft.id,
            label: draft.labelController.text.trim().isEmpty
                ? 'New question'
                : draft.labelController.text.trim(),
            type: draft.type,
            required: draft.required,
            options: draft.options
                .map((controller) => controller.text.trim())
                .where((text) => text.isNotEmpty)
                .toList(),
          ),
        )
        .toList();

    final optionError = QuestionValidator.singleChoiceQuestions(questions);
    if (optionError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(optionError)));
      return;
    }

    final provider = context.read<TemplateProvider>();
    FormTemplate? saved;
    if (widget.templateId == null) {
      saved = await provider.createTemplate(name: name, questions: questions);
    } else {
      saved = await provider.saveTemplate(
        id: widget.templateId!,
        name: name,
        questions: questions,
      );
    }
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved == null
              ? provider.error ?? 'Could not save template.'
              : widget.templateId == null
              ? 'Template created: $name'
              : 'Template saved: $name',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_loadError!, textAlign: TextAlign.center),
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

    final templateVersion = _template?.version ?? 1;
    final readOnly =
        _template != null && !TeamPermissions.canEditTemplate(_template!);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ScreenHeader(
              title: _displayName,
              subtitle: readOnly
                  ? 'Version $templateVersion · read-only'
                  : 'Version $templateVersion · drag the handle to reorder',
            ),
            if (readOnly) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      size: 18,
                      color: AppColors.warningInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Read-only team template. Only the team lead can change '
                        'its questions or name.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.warningInk,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (readOnly) ...[
              Text(
                _nameController.text,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              for (final question in _questions) ...[
                _ReadOnlyQuestion(
                  key: ValueKey(question.id),
                  question: question,
                ),
                const SizedBox(height: 10),
              ],
            ] else ...[
              TextField(
                controller: _nameController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Form name',
                  hintText: 'Enter a form name',
                ),
              ),
              const SizedBox(height: 14),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: _questions.length,
                onReorderItem: _reorderQuestions,
                itemBuilder: (context, index) {
                  final question = _questions[index];
                  return Padding(
                    key: ValueKey(question.id),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _QuestionEditor(
                      question: question,
                      index: index,
                      onDelete: () => _deleteQuestion(question),
                      onChanged: () => setState(() {}),
                    ),
                  );
                },
              ),
              AppSecondaryButton(
                label: 'Add question',
                icon: Icons.add,
                onPressed: _addQuestion,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.templateId == null
                        ? null
                        : () => context.push(
                            '/templates/${widget.templateId}/preview',
                          ),
                    child: const Text('Preview'),
                  ),
                ),
                if (!readOnly) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppPrimaryButton(
                      label: 'Save template',
                      onPressed: _save,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadOnlyQuestion extends StatelessWidget {
  const _ReadOnlyQuestion({super.key, required this.question});

  final _QuestionDraft question;

  @override
  Widget build(BuildContext context) {
    final options = question.options
        .map((controller) => controller.text.trim())
        .where((option) => option.isNotEmpty)
        .toList();
    return AppCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question.labelController.text.trim().isEmpty
                ? 'New question'
                : question.labelController.text.trim(),
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            _questionTypeLabel(question.type),
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.muted),
          ),
          if (options.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              options.join(' · '),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionEditor extends StatelessWidget {
  const _QuestionEditor({
    required this.question,
    required this.index,
    required this.onDelete,
    required this.onChanged,
  });

  final _QuestionDraft question;
  final int index;
  final VoidCallback onDelete;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: const SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.drag_handle, color: AppColors.muted),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: question.labelController,
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    labelText: 'Question',
                    hintText: 'Question label',
                  ),
                ),
              ),
              const SizedBox(width: 4),
              TextButton(
                onPressed: onDelete,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.error,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<QuestionType>(
            initialValue: question.type,
            decoration: const InputDecoration(labelText: 'Field type'),
            items: QuestionType.values
                .map(
                  (type) => DropdownMenuItem(
                    value: type,
                    child: Text(_questionTypeLabel(type)),
                  ),
                )
                .toList(),
            onChanged: (type) {
              if (type == null) return;
              question.type = type;
              if (type == QuestionType.singleChoice) {
                question.ensureOptionCount(
                  QuestionValidator.minimumSingleChoiceOptions,
                );
              }
              onChanged();
            },
          ),
          const SizedBox(height: 2),
          Material(
            color: Colors.transparent,
            child: CheckboxListTile(
              value: question.required,
              onChanged: (value) {
                question.required = value ?? false;
                onChanged();
              },
              title: const Text('Required'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              visualDensity: VisualDensity.compact,
            ),
          ),
          if (question.type == QuestionType.checkboxes ||
              question.type == QuestionType.singleChoice) ...[
            const SizedBox(height: 4),
            Text(
              'Options',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            ...question.options.asMap().entries.map((entry) {
              final optionIndex = entry.key;
              final optionController = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: optionController,
                        onChanged: (_) => onChanged(),
                        decoration: InputDecoration(
                          labelText: 'Option ${optionIndex + 1}',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove option',
                      onPressed: () {
                        question.removeOption(optionIndex);
                        onChanged();
                      },
                      icon: const Icon(Icons.remove_circle_outline),
                      color: AppColors.error,
                    ),
                  ],
                ),
              );
            }),
            TextButton.icon(
              onPressed: () {
                question.addOption();
                onChanged();
              },
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add option'),
            ),
          ],
        ],
      ),
    );
  }
}

String _questionTypeLabel(QuestionType type) => switch (type) {
  QuestionType.shortText => 'Short text',
  QuestionType.longText => 'Long text',
  QuestionType.number => 'Number',
  QuestionType.date => 'Date',
  QuestionType.checkboxes => 'Checkboxes',
  QuestionType.singleChoice => 'Single choice',
};

class _QuestionDraft {
  _QuestionDraft({
    required this.id,
    required String label,
    required this.type,
    this.required = false,
    List<String> options = const [],
  }) : labelController = TextEditingController(text: label),
       options = options
           .map((option) => TextEditingController(text: option))
           .toList();

  factory _QuestionDraft.fromQuestion(FormQuestion question) => _QuestionDraft(
    id: question.id,
    label: question.label,
    type: question.type,
    required: question.required,
    options: question.options,
  );

  final String id;
  final TextEditingController labelController;
  QuestionType type;
  bool required;
  final List<TextEditingController> options;

  void addOption() => options.add(TextEditingController());

  void ensureOptionCount(int count) {
    while (options.length < count) {
      addOption();
    }
  }

  void removeOption(int index) => options.removeAt(index).dispose();

  void dispose() {
    labelController.dispose();
    for (final option in options) {
      option.dispose();
    }
  }
}
