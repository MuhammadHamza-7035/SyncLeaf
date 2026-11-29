import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/services/export_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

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
}
