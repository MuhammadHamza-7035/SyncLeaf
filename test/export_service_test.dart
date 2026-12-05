import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/services/export_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'exports single choice counts and percents to the summary sheet',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'syncleaf_export_choice_',
      );
      final database = AppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(directory.path, 'export_choice.db'),
      );

      try {
        await database.activateUser('export-choice-user');
        final templateRepository = TemplateRepository(database: database);
        final recordRepository = RecordRepository(database: database);
        final template = await templateRepository.createTemplate(
          id: 'choice-export',
          name: 'Choice Export',
          questions: const [
            FormQuestion(
              id: 'visit_type',
              label: 'Visit type',
              type: QuestionType.singleChoice,
              required: true,
              options: ['New visit', 'Follow-up'],
            ),
          ],
        );
        await recordRepository.createRecord(
          id: 'choice-export-record',
          templateId: template.id,
          templateVersion: template.version,
          answers: const {'visit_type': 'Follow-up'},
        );

        final service = ExportService(
          recordRepository: recordRepository,
          templateRepository: templateRepository,
          temporaryDirectoryProvider: () async => directory,
          shareFile: (_) async {},
        );
        final data = await service.load(template.id);
        final options = data.summary.singleChoiceQuestions.single.options;
        expect(options.map((option) => option.option), [
          'New visit',
          'Follow-up',
        ]);
        expect(options.map((option) => option.count), [0, 1]);
        expect(options.map((option) => option.percent), [0, 100]);

        final file = await service.exportAndShare(data);
        final workbook = Excel.decodeBytes(await file.readAsBytes());
        final summaryRows = workbook.tables['Summary']!.rows;
        final singleChoiceRows = summaryRows
            .where((row) => row[0]?.value.toString() == 'Single choice')
            .toList();
        expect(singleChoiceRows, hasLength(2));
        expect(singleChoiceRows.first[1]?.value.toString(), 'Visit type');
        expect(singleChoiceRows.first[2]?.value.toString(), 'New visit');
        expect(singleChoiceRows.first[3]?.value.toString(), '0');
        expect(singleChoiceRows.last[2]?.value.toString(), 'Follow-up');
        expect(singleChoiceRows.last[3]?.value.toString(), '1');
        expect(singleChoiceRows.last[4]?.value.toString(), '100');
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'exports records and matching summary sheets, then shares the file',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'syncleaf_export_',
      );
      final database = AppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(directory.path, 'export.db'),
      );
      File? sharedFile;

      try {
        await database.activateUser('export-test-user');
        final recordRepository = RecordRepository(database: database);
        await recordRepository.createRecord(
          id: 'export-record',
          templateId: 'patient-intake',
          templateVersion: 3,
          answers: const {
            'full_name': 'Mina R.',
            'age': 34,
            'symptoms': ['Fever', 'Cough'],
            'visit_date': '28 Nov 2026',
          },
        );

        final service = ExportService(
          recordRepository: recordRepository,
          templateRepository: TemplateRepository(database: database),
          temporaryDirectoryProvider: () async => directory,
          shareFile: (file) async {
            sharedFile = file;
          },
        );
        final data = await service.load('patient-intake');
        expect(data.summary.totalRecords, 1);
        expect(
          data.summary.checkboxQuestions.single.options
              .where((option) => option.count > 0)
              .map((option) => option.option),
          ['Fever', 'Cough'],
        );
        expect(data.summary.numberQuestions.single.average, 34);

        final file = await service.exportAndShare(data);
        expect(file.existsSync(), isTrue);
        expect(file.path, sharedFile?.path);
        expect(p.basename(file.path), 'Patient_Intake_Summary.xlsx');

        final workbook = Excel.decodeBytes(await file.readAsBytes());
        expect(workbook.tables.keys, containsAll(['Records', 'Summary']));
        final recordRows = workbook.tables['Records']!.rows;
        expect(recordRows, hasLength(2));
        expect(recordRows.first[0]?.value.toString(), 'Date');
        expect(recordRows.first[1]?.value.toString(), 'Version');
        expect(recordRows[1][1]?.value, isA<IntCellValue>());
        expect(recordRows[1][2]?.value.toString(), 'Mina R.');

        final summaryRows = workbook.tables['Summary']!.rows;
        expect(summaryRows[1][0]?.value.toString(), 'Total');
        expect(summaryRows[1][3]?.value.toString(), '1');
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'shared exports add an Author column and an other-people warning',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'syncleaf_export_team_',
      );
      final database = AppDatabase(
        factory: databaseFactoryFfi,
        path: p.join(directory.path, 'export_team.db'),
      );

      try {
        await database.activateUser('lead-user', displayName: 'Lee Lead');
        final templateRepository = TemplateRepository(database: database);
        final recordRepository = RecordRepository(database: database);
        final template = await templateRepository.createTemplate(
          id: 'team-export',
          name: 'Team Export',
          questions: const [
            FormQuestion(
              id: 'full_name',
              label: 'Full name',
              type: QuestionType.shortText,
              required: true,
            ),
          ],
        );
        await templateRepository.setTemplateShared(
          template.id,
          'lead',
          'lead-user',
        );
        await recordRepository.createRecord(
          id: 'own-record',
          templateId: template.id,
          templateVersion: template.version,
          answers: const {'full_name': 'Lee'},
        );
        final other = await recordRepository.createRecord(
          id: 'other-record',
          templateId: template.id,
          templateVersion: template.version,
          answers: const {'full_name': 'Mo'},
        );
        final db = await database.database;
        await db.update(
          'records',
          {'author_uid': 'other-user', 'author_name': 'Other Person'},
          where: 'id = ?',
          whereArgs: [other.id],
        );

        final service = ExportService(
          recordRepository: recordRepository,
          templateRepository: templateRepository,
          temporaryDirectoryProvider: () async => directory,
          shareFile: (_) async {},
        );
        final data = await service.load(template.id);
        expect(data.template.isShared, isTrue);
        expect(
          data.records.map((record) => record.authorName),
          containsAll(['Lee Lead', 'Other Person']),
        );

        final file = await service.exportAndShare(data);
        final workbook = Excel.decodeBytes(await file.readAsBytes());
        final recordRows = workbook.tables['Records']!.rows;
        expect(recordRows.first[2]?.value.toString(), 'Author');
        expect(recordRows.first[3]?.value.toString(), 'Full name');
        final otherRow = recordRows.firstWhere(
          (row) => row[2]?.value.toString() == 'Other Person',
        );
        expect(otherRow[3]?.value.toString(), 'Mo');

        final notesRows = workbook.tables['Notes']!.rows;
        expect(
          notesRows.any(
            (row) =>
                row[0]?.value.toString().contains(
                  'records created by other people',
                ) ??
                false,
          ),
          isTrue,
        );
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
