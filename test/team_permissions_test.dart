import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:syncleaf/data/repositories/record_repository.dart';
import 'package:syncleaf/data/repositories/template_repository.dart';
import 'package:syncleaf/models/form_question.dart';
import 'package:syncleaf/models/form_record.dart';
import 'package:syncleaf/models/form_template.dart';
import 'package:syncleaf/providers/record_provider.dart';
import 'package:syncleaf/providers/template_provider.dart';
import 'package:syncleaf/screens/form_builder_screen.dart';
import 'package:syncleaf/screens/record_detail_screen.dart';
import 'package:syncleaf/screens/records_screen.dart';
import 'package:syncleaf/screens/templates_screen.dart';
import 'package:syncleaf/services/team_permissions.dart';
import 'package:syncleaf/theme/app_theme.dart';

const _question = FormQuestion(
  id: 'full_name',
  label: 'Full name',
  type: QuestionType.shortText,
  required: true,
);

FormTemplate _template({
  required String id,
  required String name,
  bool isShared = false,
  String? role,
}) => FormTemplate(
  id: id,
  name: name,
  version: 1,
  questions: const [_question],
  questionCount: 1,
  recordCount: 0,
  isShared: isShared,
  shareRole: role,
  sharedOwnerUid: isShared ? 'lead-user' : null,
);

FormRecord _record({
  required String id,
  required String templateId,
  required String? authorUid,
  required String authorName,
  bool isShared = true,
}) => FormRecord(
  id: id,
  templateId: templateId,
  templateVersion: 1,
  answers: const {'full_name': 'Name'},
  createdAt: DateTime.utc(2026, 12, 1),
  syncStatus: SyncStatus.synced,
  authorUid: authorUid,
  authorName: authorName,
  isShared: isShared,
);

void main() {
  group('team permissions', () {
    test('personal templates keep full control', () {
      final template = _template(id: 'personal', name: 'Personal');
      final record = _record(
        id: 'record',
        templateId: 'personal',
        authorUid: 'someone-else',
        authorName: 'Other',
        isShared: false,
      );

      expect(TeamPermissions.roleLabel(template), 'Personal');
      expect(TeamPermissions.canEditTemplate(template), isTrue);
      expect(TeamPermissions.canEditRecord(record, template, 'me'), isTrue);
      expect(TeamPermissions.canDeleteRecord(record, template, 'me'), isTrue);
    });

    test('members edit and delete only their own shared records', () {
      final template = _template(
        id: 'team',
        name: 'Team',
        isShared: true,
        role: 'member',
      );
      final own = _record(
        id: 'own',
        templateId: 'team',
        authorUid: 'member-user',
        authorName: 'Mo',
      );
      final other = _record(
        id: 'other',
        templateId: 'team',
        authorUid: 'another-user',
        authorName: 'Other',
      );

      expect(TeamPermissions.roleLabel(template), 'Member');
      expect(TeamPermissions.canEditTemplate(template), isFalse);
      expect(
        TeamPermissions.canEditRecord(own, template, 'member-user'),
        isTrue,
      );
      expect(
        TeamPermissions.canDeleteRecord(own, template, 'member-user'),
        isTrue,
      );
      expect(
        TeamPermissions.canEditRecord(other, template, 'member-user'),
        isFalse,
      );
      expect(
        TeamPermissions.canDeleteRecord(other, template, 'member-user'),
        isFalse,
      );
    });

    test('the lead deletes another author record but never edits it', () {
      final template = _template(
        id: 'team',
        name: 'Team',
        isShared: true,
        role: 'lead',
      );
      final other = _record(
        id: 'other',
        templateId: 'team',
        authorUid: 'another-user',
        authorName: 'Other',
      );

      expect(TeamPermissions.roleLabel(template), 'Lead');
      expect(TeamPermissions.canEditTemplate(template), isTrue);
      expect(
        TeamPermissions.canEditRecord(other, template, 'lead-user'),
        isFalse,
      );
      expect(
        TeamPermissions.canDeleteRecord(other, template, 'lead-user'),
        isTrue,
      );
    });
  });

  testWidgets('templates list shows roles and gates member actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final provider = TemplateProvider(
      repository: _FakeTemplateRepository([
        _template(id: 'personal', name: 'Personal form'),
        _template(id: 'lead', name: 'Lead form', isShared: true, role: 'lead'),
        _template(
          id: 'member',
          name: 'Member form',
          isShared: true,
          role: 'member',
        ),
      ]),
    );
    provider.setActiveOwner('member-user');
    addTearDown(provider.dispose);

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

    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Lead'), findsOneWidget);
    expect(find.text('Member'), findsOneWidget);

    await tester.tap(find.byTooltip('Template options').at(2));
    await tester.pumpAndSettle();
    expect(find.text('Leave team'), findsOneWidget);
    expect(find.text('Team'), findsNothing);
    expect(find.text('Rename'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.tap(find.text('Leave team'));
    await tester.pumpAndSettle();
    expect(find.text('Leave team?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Template options').at(1));
    await tester.pumpAndSettle();
    expect(find.text('Team'), findsOneWidget);
    expect(find.text('Rename'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Leave team'), findsNothing);
  });

  testWidgets(
    'the builder is read-only for members and editable for the lead',
    (tester) async {
      final memberTemplates = TemplateProvider(
        repository: _FakeTemplateRepository([
          _template(
            id: 'member',
            name: 'Member form',
            isShared: true,
            role: 'member',
          ),
        ]),
      );
      memberTemplates.setActiveOwner('member-user');
      addTearDown(memberTemplates.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ChangeNotifierProvider.value(
            value: memberTemplates,
            child: const FormBuilderScreen(templateId: 'member'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Read-only team template'), findsOneWidget);
      expect(find.text('Save template'), findsNothing);
      expect(find.text('Add question'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());

      final leadTemplates = TemplateProvider(
        repository: _FakeTemplateRepository([
          _template(
            id: 'lead',
            name: 'Lead form',
            isShared: true,
            role: 'lead',
          ),
        ]),
      );
      leadTemplates.setActiveOwner('lead-user');
      addTearDown(leadTemplates.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ChangeNotifierProvider.value(
            value: leadTemplates,
            child: const FormBuilderScreen(templateId: 'lead'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Read-only team template'), findsNothing);
      expect(find.text('Save template'), findsOneWidget);
      expect(find.text('Add question'), findsOneWidget);
    },
  );

  testWidgets('records show the author and only the author sees Edit', (
    tester,
  ) async {
    final template = _template(
      id: 'team',
      name: 'Team form',
      isShared: true,
      role: 'member',
    );
    final other = _record(
      id: 'other',
      templateId: 'team',
      authorUid: 'another-user',
      authorName: 'Other Person',
    );

    await _pumpRecordDetail(tester, template, other, 'member-user');

    expect(find.textContaining('By Other Person'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());

    final own = _record(
      id: 'own',
      templateId: 'team',
      authorUid: 'member-user',
      authorName: 'Mo Member',
    );
    await _pumpRecordDetail(tester, template, own, 'member-user');

    expect(find.textContaining('By Mo Member'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('the lead can delete another author record but not edit it', (
    tester,
  ) async {
    final template = _template(
      id: 'team',
      name: 'Team form',
      isShared: true,
      role: 'lead',
    );
    final other = _record(
      id: 'other',
      templateId: 'team',
      authorUid: 'another-user',
      authorName: 'Other Person',
    );

    await _pumpRecordDetail(tester, template, other, 'lead-user');

    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('the records list shows the author for shared records', (
    tester,
  ) async {
    final template = _template(
      id: 'team',
      name: 'Team form',
      isShared: true,
      role: 'member',
    );
    final record = _record(
      id: 'other',
      templateId: 'team',
      authorUid: 'another-user',
      authorName: 'Other Person',
    );
    final templates = TemplateProvider(
      repository: _FakeTemplateRepository([template]),
    )..setActiveOwner('member-user');
    final records = RecordProvider(
      repository: _FakeRecordRepository(
        records: [record],
        details: RecordDetails(record: record, questions: const [_question]),
      ),
    )..setActiveOwner('member-user');
    addTearDown(templates.dispose);
    addTearDown(records.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: templates),
          ChangeNotifierProvider.value(value: records),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const RecordsScreen(templateId: 'team'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('By Other Person'), findsOneWidget);
  });
}

Future<void> _pumpRecordDetail(
  WidgetTester tester,
  FormTemplate template,
  FormRecord record,
  String activeUid,
) async {
  final templates = TemplateProvider(
    repository: _FakeTemplateRepository([template]),
  )..setActiveOwner(activeUid);
  final records = RecordProvider(
    repository: _FakeRecordRepository(
      records: [record],
      details: RecordDetails(record: record, questions: const [_question]),
    ),
  )..setActiveOwner(activeUid);
  addTearDown(templates.dispose);
  addTearDown(records.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: templates),
        ChangeNotifierProvider.value(value: records),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: RecordDetailScreen(templateId: template.id, recordId: record.id),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeTemplateRepository extends TemplateRepository {
  _FakeTemplateRepository(this.templates);

  final List<FormTemplate> templates;

  @override
  Future<List<FormTemplate>> getTemplates() async => templates;

  @override
  Future<FormTemplate?> getTemplate(String id) async {
    for (final template in templates) {
      if (template.id == id) return template;
    }
    return null;
  }
}

class _FakeRecordRepository extends RecordRepository {
  _FakeRecordRepository({required this.records, required this.details});

  final List<FormRecord> records;
  final RecordDetails details;

  @override
  Future<List<FormRecord>> getRecords(String templateId) async => records;

  @override
  Future<String> getTitle(FormRecord record) async => 'Name';

  @override
  Future<RecordDetails?> getRecordDetails(
    String templateId,
    String recordId,
  ) async => details;
}
