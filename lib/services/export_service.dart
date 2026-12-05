import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/repositories/record_repository.dart';
import '../data/repositories/template_repository.dart';
import '../models/form_question.dart';
import '../models/form_record.dart';
import '../models/form_template.dart';
import 'summary_service.dart';

class ExportData {
  const ExportData({
    required this.template,
    required this.records,
    required this.questionsByVersion,
    required this.summary,
  });

  final FormTemplate template;
  final List<FormRecord> records;
  final Map<int, List<FormQuestion>> questionsByVersion;
  final SummaryResult summary;

  String get filename {
    final safeName = template.name
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return '${safeName.isEmpty ? 'Form' : safeName}_Summary.xlsx';
  }
}

typedef ExportFileShare = Future<void> Function(File file);
typedef TemporaryDirectoryProvider = Future<Directory> Function();

class ExportService {
  ExportService({
    RecordRepository? recordRepository,
    TemplateRepository? templateRepository,
    this.summaryService = const SummaryService(),
    TemporaryDirectoryProvider? temporaryDirectoryProvider,
    ExportFileShare? shareFile,
  }) : _records = recordRepository ?? RecordRepository(),
       _templates = templateRepository ?? TemplateRepository(),
       _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? getTemporaryDirectory,
       _shareFile = shareFile ?? _shareWithSystem;

  final RecordRepository _records;
  final TemplateRepository _templates;
  final SummaryService summaryService;
  final TemporaryDirectoryProvider _temporaryDirectoryProvider;
  final ExportFileShare _shareFile;

  Future<ExportData> load(String templateId) async {
    final template = await _templates.getTemplate(templateId);
    if (template == null) throw StateError('Template not found.');

    final records = await _records.getRecords(templateId);
    final versions = await _templates.getVersions(templateId);
    final questionsByVersion = <int, List<FormQuestion>>{};
    for (final version in versions) {
      questionsByVersion[version] = await _templates.getQuestions(
        templateId,
        version,
      );
    }

    return ExportData(
      template: template,
      records: records,
      questionsByVersion: questionsByVersion,
      summary: summaryService.calculate(
        records: records,
        questionsByVersion: questionsByVersion,
      ),
    );
  }

  Future<File> exportAndShare(ExportData data) async {
    final excel = _createWorkbook(data);
    final bytes = excel.save();
    if (bytes == null || bytes.isEmpty) {
      throw StateError('Could not generate the Excel workbook.');
    }

    final directory = await _temporaryDirectoryProvider();
    final file = File(p.join(directory.path, data.filename));
    await file.writeAsBytes(bytes, flush: true);
    await _shareFile(file);
    return file;
  }

  Excel _createWorkbook(ExportData data) {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Records');
    final recordsSheet = excel['Records'];
    final columns = _questionColumns(data.questionsByVersion);
    final shared = data.template.isShared;
    recordsSheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Version'),
      if (shared) TextCellValue('Author'),
      ...columns.map((question) => TextCellValue(question.label)),
    ]);

    for (final record in data.records) {
      recordsSheet.appendRow([
        DateCellValue.fromDateTime(record.createdAt),
        IntCellValue(record.templateVersion),
        if (shared) TextCellValue(_authorLabel(record)),
        ...columns.map((question) => _cellValue(record.answers[question.id])),
      ]);
    }

    if (shared) {
      final notesSheet = excel['Notes'];
      notesSheet.appendRow([TextCellValue('Shared team export')]);
      notesSheet.appendRow([
        TextCellValue(
          'This file contains records created by other people. '
          'Share it only with people who are allowed to see their data.',
        ),
      ]);
    }

    final summarySheet = excel['Summary'];
    summarySheet.appendRow([
      TextCellValue('Section'),
      TextCellValue('Question'),
      TextCellValue('Option'),
      TextCellValue('Count'),
      TextCellValue('Percent'),
      TextCellValue('Average'),
      TextCellValue('Minimum'),
      TextCellValue('Maximum'),
    ]);
    summarySheet.appendRow([
      TextCellValue('Total'),
      TextCellValue('Records'),
      TextCellValue(''),
      IntCellValue(data.summary.totalRecords),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
    ]);

    for (final question in data.summary.checkboxQuestions) {
      for (final option in question.options) {
        summarySheet.appendRow([
          TextCellValue('Checkbox'),
          TextCellValue(question.label),
          TextCellValue(option.option),
          IntCellValue(option.count),
          IntCellValue(option.percent),
          TextCellValue(''),
          TextCellValue(''),
          TextCellValue(''),
        ]);
      }
    }
    for (final question in data.summary.singleChoiceQuestions) {
      for (final option in question.options) {
        summarySheet.appendRow([
          TextCellValue('Single choice'),
          TextCellValue(question.label),
          TextCellValue(option.option),
          IntCellValue(option.count),
          IntCellValue(option.percent),
          TextCellValue(''),
          TextCellValue(''),
          TextCellValue(''),
        ]);
      }
    }
    for (final question in data.summary.numberQuestions) {
      summarySheet.appendRow([
        TextCellValue('Number'),
        TextCellValue(question.label),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue(''),
        _cellValue(question.average),
        _cellValue(question.minimum),
        _cellValue(question.maximum),
      ]);
    }
    return excel;
  }

  String _authorLabel(FormRecord record) {
    final name = record.authorName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final uid = record.authorUid?.trim();
    return uid == null || uid.isEmpty ? 'Unknown author' : uid;
  }

  List<FormQuestion> _questionColumns(
    Map<int, List<FormQuestion>> questionsByVersion,
  ) {
    final versions = questionsByVersion.keys.toList()..sort();
    final byId = <String, FormQuestion>{};
    for (final version in versions) {
      for (final question in questionsByVersion[version] ?? const []) {
        byId[question.id] = question;
      }
    }
    return byId.values.toList();
  }

  CellValue _cellValue(Object? value) {
    if (value == null) return TextCellValue('');
    if (value is bool) return BoolCellValue(value);
    if (value is int) return IntCellValue(value);
    if (value is num) return DoubleCellValue(value.toDouble());
    if (value is DateTime) return DateCellValue.fromDateTime(value);
    if (value is Iterable) {
      return TextCellValue(value.map((item) => item.toString()).join(', '));
    }
    if (value is Map) {
      return TextCellValue(
        value.entries.map((entry) => '${entry.key}: ${entry.value}').join(', '),
      );
    }
    return TextCellValue(value.toString());
  }
}

Future<void> _shareWithSystem(File file) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      title: p.basename(file.path),
      text: 'This file contains patient data and is not encrypted.',
    ),
  );
}
