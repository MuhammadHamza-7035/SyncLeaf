import '../models/form_question.dart';
import '../models/form_record.dart';
import '../models/form_template.dart';

const patientIntakeQuestions = <FormQuestion>[
  FormQuestion(
    id: 'full_name',
    label: 'Full name',
    type: QuestionType.shortText,
    required: true,
  ),
  FormQuestion(
    id: 'age',
    label: 'Age',
    type: QuestionType.number,
    required: true,
    min: 0,
    max: 120,
  ),
  FormQuestion(
    id: 'symptoms',
    label: 'Symptoms',
    type: QuestionType.checkboxes,
    options: ['Fever', 'Cough', 'Headache'],
  ),
  FormQuestion(
    id: 'visit_date',
    label: 'Visit date',
    type: QuestionType.date,
  ),
];

const mockTemplates = <FormTemplate>[
  FormTemplate(
    id: 'patient-intake',
    name: 'Patient Intake',
    version: 3,
    questions: patientIntakeQuestions,
    questionCount: 12,
    recordCount: 100,
  ),
  FormTemplate(
    id: 'malaria-survey',
    name: 'Malaria Survey',
    version: 1,
    questions: [],
    questionCount: 8,
    recordCount: 24,
  ),
  FormTemplate(
    id: 'household-survey',
    name: 'Household Survey',
    version: 2,
    questions: [],
    questionCount: 15,
    recordCount: 61,
  ),
];

final mockRecords = <FormRecord>[
  FormRecord(
    id: 'amina-k',
    templateId: 'patient-intake',
    templateVersion: 3,
    answers: const {
      'full_name': 'Amina K.',
      'age': 34,
      'symptoms': ['Fever', 'Cough'],
      'visit_date': '22 Nov 2026',
    },
    createdAt: DateTime(2026, 11, 22),
    syncStatus: SyncStatus.synced,
  ),
  FormRecord(
    id: 'john-m',
    templateId: 'patient-intake',
    templateVersion: 3,
    answers: const {
      'full_name': 'John M.',
      'age': 52,
      'symptoms': ['Headache'],
      'visit_date': '21 Nov 2026',
    },
    createdAt: DateTime(2026, 11, 21),
    syncStatus: SyncStatus.failed,
  ),
  FormRecord(
    id: 'rosa-t',
    templateId: 'patient-intake',
    templateVersion: 3,
    answers: const {
      'full_name': 'Rosa T.',
      'age': 7,
      'symptoms': ['Fever'],
      'visit_date': '21 Nov 2026',
    },
    createdAt: DateTime(2026, 11, 21),
    syncStatus: SyncStatus.pending,
  ),
];

const mockSummary = <String, Object>{
  'entries': 100,
  'fever': 46,
  'cough': 31,
  'headache': 23,
  'averageAge': 41,
  'minimumAge': 2,
  'maximumAge': 87,
};

const mockSyncCounts = <SyncStatus, int>{
  SyncStatus.pending: 4,
  SyncStatus.synced: 95,
  SyncStatus.failed: 1,
};
