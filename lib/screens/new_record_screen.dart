import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/form_question.dart';
import '../models/form_record.dart';
import '../models/form_template.dart';
import '../providers/record_provider.dart';
import '../providers/template_provider.dart';
import '../services/team_permissions.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/screen_header.dart';

class NewRecordScreen extends StatefulWidget {
  const NewRecordScreen({super.key, required this.templateId, this.recordId});

  final String templateId;
  final String? recordId;

  @override
  State<NewRecordScreen> createState() => _NewRecordScreenState();
}

class _NewRecordScreenState extends State<NewRecordScreen> {
  FormTemplate? _template;
  List<FormQuestion> _questions = [];
  final Map<String, Object?> _answers = {};
  final Map<String, TextEditingController> _controllers = {};
  final Set<String> _touched = {};
  bool _loading = true;
  bool _notFound = false;
  bool _notAuthorized = false;
  bool _saving = false;
  bool _submitted = false;
  String? _loadError;
  Timer? _draftTimer;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    setState(() {
      _loading = true;
      _notFound = false;
      _notAuthorized = false;
      _loadError = null;
    });
    try {
      final templateProvider = context.read<TemplateProvider>();
      final recordProvider = context.read<RecordProvider>();
      final activeUid = recordProvider.activeUid;
      final template = await templateProvider.getTemplate(widget.templateId);
      if (template == null) {
        if (!mounted) return;
        setState(() {
          _notFound = true;
          _loading = false;
        });
        return;
      }

      FormRecord? record;
      List<FormQuestion> questions;
      Map<String, Object?> answers;
      if (widget.recordId != null) {
        final details = await recordProvider.loadDetail(
          widget.templateId,
          widget.recordId!,
        );
        if (details == null) {
          if (!mounted) return;
          setState(() {
            _notFound = true;
            _loading = false;
          });
          return;
        }
        if (!TeamPermissions.canEditRecord(
          details.record,
          template,
          activeUid,
        )) {
          if (!mounted) return;
          setState(() {
            _notAuthorized = true;
            _loading = false;
          });
          return;
        }
        record = details.record;
        questions = details.questions;
        answers = Map<String, Object?>.from(record.answers);
      } else {
        questions = template.questions;
        answers = await recordProvider.restoreDraft(widget.templateId) ?? {};
      }

      if (!mounted) return;
      _disposeControllers();
      setState(() {
        _template = template;
        _questions = questions;
        _answers
          ..clear()
          ..addAll(answers);
        _controllers.clear();
        for (final question in questions) {
          if (question.type != QuestionType.checkboxes &&
              question.type != QuestionType.singleChoice) {
            _controllers[question.id] = TextEditingController(
              text: answers[question.id]?.toString() ?? '',
            );
          }
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not load form. $error';
        _loading = false;
      });
    }
  }

  void _disposeControllers() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _disposeControllers();
    super.dispose();
  }

  void _scheduleDraftSave() {
    if (widget.recordId != null) return;
    _draftTimer?.cancel();
    final answers = Map<String, Object?>.from(_answers);
    _draftTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      unawaited(
        context.read<RecordProvider>().saveDraft(widget.templateId, answers),
      );
    });
  }

  List<String> _selectedOptions(FormQuestion question) {
    final value = _answers[question.id];
    if (value is List) return value.map((item) => item.toString()).toList();
    return [];
  }

  String? _errorFor(FormQuestion question, {bool force = false}) {
    if (!force && !_submitted && !_touched.contains(question.id)) return null;

    final answer = _answers[question.id]?.toString().trim() ?? '';
    final hasAnswer = switch (question.type) {
      QuestionType.checkboxes => _selectedOptions(question).isNotEmpty,
      _ => answer.isNotEmpty,
    };
    if (question.required && !hasAnswer) {
      return '${question.label} is required.';
    }

    if (question.type != QuestionType.number || answer.isEmpty) return null;
    final number = num.tryParse(answer);
    if (number == null) return 'Enter a valid number.';

    final belowMin = question.min != null && number < question.min!;
    final aboveMax = question.max != null && number > question.max!;
    if (!belowMin && !aboveMax) return null;

    if (question.label.toLowerCase() == 'age' &&
        question.min == 0 &&
        question.max == 120) {
      return 'Age must be between 0 and 120.';
    }
    if (question.min != null && question.max != null) {
      return '${question.label} must be between ${question.min} and ${question.max}.';
    }
    if (belowMin) return '${question.label} must be at least ${question.min}.';
    return '${question.label} must be at most ${question.max}.';
  }

  bool _hasErrors() =>
      _questions.any((question) => _errorFor(question, force: true) != null);

  void _updateAnswer(FormQuestion question, Object? value) {
    setState(() {
      _touched.add(question.id);
      _answers[question.id] = value;
      if (question.type == QuestionType.date) {
        _controllers[question.id]?.text = value?.toString() ?? '';
      }
    });
    _scheduleDraftSave();
  }

  Future<void> _pickDate(FormQuestion question) async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _dateFor(question) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      helpText: question.label,
    );
    if (selectedDate == null || !mounted) return;
    _updateAnswer(question, _formatDate(selectedDate));
  }

  DateTime? _dateFor(FormQuestion question) {
    final value = _answers[question.id];
    if (value is DateTime) return value;
    if (value is! String || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;

    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length < 3 || parts[1].length < 3) return null;
    final day = int.tryParse(parts[0]);
    final year = int.tryParse(parts[2]);
    const months = [
      'jan',
      'feb',
      'mar',
      'apr',
      'may',
      'jun',
      'jul',
      'aug',
      'sep',
      'oct',
      'nov',
      'dec',
    ];
    final month =
        months.indexWhere(
          (candidate) => candidate == parts[1].toLowerCase().substring(0, 3),
        ) +
        1;
    if (day == null || year == null || month < 1) return null;
    return DateTime(year, month, day);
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

  Widget _questionLabel(BuildContext context, FormQuestion question) {
    return Row(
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
  }

  Widget _buildQuestion(BuildContext context, FormQuestion question) {
    final error = _errorFor(question);
    Widget input;

    switch (question.type) {
      case QuestionType.shortText:
        input = TextField(
          controller: _controllers[question.id],
          onChanged: (value) => _updateAnswer(question, value),
          decoration: const InputDecoration(hintText: 'Short text answer'),
        );
      case QuestionType.longText:
        input = TextField(
          controller: _controllers[question.id],
          maxLines: 3,
          onChanged: (value) => _updateAnswer(question, value),
          decoration: const InputDecoration(hintText: 'Enter your answer'),
        );
      case QuestionType.number:
        input = TextField(
          controller: _controllers[question.id],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (value) => _updateAnswer(question, value),
          decoration: InputDecoration(hintText: _numberHint(question)),
        );
      case QuestionType.date:
        input = TextField(
          controller: _controllers[question.id],
          readOnly: true,
          onTap: () => _pickDate(question),
          decoration: const InputDecoration(
            hintText: 'Select a date',
            suffixIcon: Icon(Icons.calendar_today_outlined),
          ),
        );
      case QuestionType.checkboxes:
        input = Column(
          children: [
            for (final option in question.options)
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: Checkbox(
                        value: _selectedOptions(question).contains(option),
                        onChanged: (selected) {
                          final options = _selectedOptions(question);
                          if (selected == true) {
                            options.add(option);
                          } else {
                            options.remove(option);
                          }
                          _updateAnswer(question, options);
                        },
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          final options = _selectedOptions(question);
                          if (options.contains(option)) {
                            options.remove(option);
                          } else {
                            options.add(option);
                          }
                          _updateAnswer(question, options);
                        },
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(option),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      case QuestionType.singleChoice:
        final selected = _answers[question.id]?.toString();
        input = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RadioGroup<String>(
              groupValue: selected,
              onChanged: (value) => _updateAnswer(question, value),
              child: Column(
                children: [
                  for (final option in question.options)
                    RadioListTile<String>(
                      value: option,
                      title: Text(option),
                      toggleable: !question.required,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
            if (!question.required && selected != null && selected.isNotEmpty)
              TextButton.icon(
                onPressed: () => _updateAnswer(question, null),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.clear),
                label: const Text('Clear selection'),
              ),
          ],
        );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _questionLabel(context, question),
        const SizedBox(height: 6),
        input,
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(
            error,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }

  String _numberHint(FormQuestion question) {
    if (question.min != null && question.max != null) {
      return '${question.min} – ${question.max}';
    }
    return 'Enter a number';
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (_hasErrors()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fix the highlighted field before saving.'),
        ),
      );
      return;
    }

    final template = _template;
    if (template == null) return;
    _draftTimer?.cancel();
    setState(() => _saving = true);
    final recordProvider = context.read<RecordProvider>();
    final record = widget.recordId == null
        ? await recordProvider.createRecord(
            templateId: widget.templateId,
            templateVersion: template.version,
            answers: Map<String, Object?>.from(_answers),
          )
        : await recordProvider.updateRecord(
            templateId: widget.templateId,
            recordId: widget.recordId!,
            answers: Map<String, Object?>.from(_answers),
          );
    if (!mounted) return;

    setState(() => _saving = false);
    if (record == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            recordProvider.error ?? 'Could not save record. Try again.',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Record saved locally on this device.')),
    );
    context.pop();
  }

  String get _screenTitle =>
      widget.recordId == null ? 'New record' : 'Edit record';

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_notFound) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Not found')),
      );
    }
    if (_notAuthorized) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Only the author can edit this record.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      );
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
                  onPressed: _initialize,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ScreenHeader(
              title: _screenTitle,
              subtitle:
                  '${_template?.name ?? 'Form'} · saved on this device as you go',
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_questions.isEmpty)
                    Text(
                      'This form does not have any questions yet.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                    )
                  else
                    for (var index = 0; index < _questions.length; index++) ...[
                      if (index > 0) const SizedBox(height: 14),
                      _buildQuestion(context, _questions[index]),
                    ],
                  const SizedBox(height: 18),
                  AppPrimaryButton(
                    label: _saving ? 'Saving...' : 'Save record',
                    onPressed: _saving ? null : _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
