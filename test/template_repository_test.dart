import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('new template survives closing and reopening the database', () async {
    final directory = await Directory.systemTemp.createTemp('syncleaf_test_');
    final databasePath = p.join(directory.path, 'templates.db');
    final templateId = 'clinic-visit-${DateTime.now().microsecondsSinceEpoch}';
    const templateName = 'Clinic Visit';
    final questions = const [
      FormQuestion(
        id: 'full_name',
        label: 'Full name',
        type: QuestionType.shortText,
        required: true,
      ),
    ];

    final firstDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      path: databasePath,
    );
    try {
      await firstDatabase.activateUser('repository-test-user');
      final firstRepository = TemplateRepository(database: firstDatabase);
      await firstRepository.createTemplate(
        id: templateId,
        name: templateName,
        questions: questions,
      );
      await firstDatabase.close();

      final reopenedDatabase = AppDatabase(
        factory: databaseFactoryFfi,
        path: databasePath,
      );
      try {
        await reopenedDatabase.activateUser('repository-test-user');
        final reopenedRepository = TemplateRepository(
          database: reopenedDatabase,
        );
        final template = await reopenedRepository.getTemplate(templateId);

        expect(template, isNotNull);
        expect(template!.name, templateName);
        expect(template.questions, hasLength(1));
        expect(template.questions.single.label, 'Full name');
      } finally {
        await reopenedDatabase.close();
      }
    } finally {
      await firstDatabase.close();
      await directory.delete(recursive: true);
    }
  });
}
