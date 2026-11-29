import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:syncleaf/data/local/app_database.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_template.dart';
import 'package:syncleaf/providers/template_provider.dart';
import 'package:syncleaf/screens/templates_screen.dart';
import 'package:syncleaf/theme/app_theme.dart';
import 'package:syncleaf/widgets/brand_logo.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('Inter theme displays the brand logo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: BrandLogo()),
      ),
    );
    expect(find.text('SyncLeaf'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('SyncLeaf')).style?.fontFamily,
      'Inter',
    );
  });

  testWidgets('templates screen has no overflow at 360 pixels', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final provider = TemplateProvider(repository: _LayoutTemplateRepository());
    provider.setActiveOwner('layout-test-user');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChangeNotifierProvider.value(
          value: provider,
          child: const TemplatesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Community Health Follow-up Template'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    provider.dispose();
  });
}

class _LayoutTemplateRepository extends TemplateRepository {
  _LayoutTemplateRepository()
    : super(
        database: AppDatabase(
          factory: databaseFactoryFfi,
          path: 'layout-test.db',
        ),
      );

  @override
  Future<List<FormTemplate>> getTemplates() async => const [
    FormTemplate(
      id: 'layout-template',
      name: 'Community Health Follow-up Template',
      version: 1,
      questions: [
        FormQuestion(
          id: 'full_name',
          label: 'Full name',
          type: QuestionType.shortText,
          required: true,
        ),
      ],
      questionCount: 1,
      recordCount: 0,
    ),
  ];
}
