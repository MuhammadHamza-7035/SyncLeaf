# SyncLeaf: project rules

## Product
Offline-first form builder and field data collection app for healthcare workers
and field researchers with unreliable internet. Flutter, Android first.

## Phases
A (UI only): static mock data. Only package: go_router; use the bundled Inter font.
B (functional): state with Provider (ChangeNotifier), never Riverpod or Bloc.
  Local: path, path_provider, uuid, shared_preferences.
  Export: excel, share_plus. Cloud: firebase_core, firebase_auth,
  cloud_firestore, connectivity_plus. Security: local_auth,
  sqflite_sqlcipher, flutter_secure_storage.
Add a package only in the chunk that needs it, with `flutter pub add`.
Never hand-write version numbers.
Chunks N1 to N6 after B6 are new features. The Phase A mock-data rules do not apply to them.
Chunks T2 to T6 add team templates.

## Visual rules
- Design file: design/syncleaf.html. Never read all of it. Read only the part
  the prompt names.
- The HTML design is the visual source of truth for layout, spacing and copy,
  except where "Design fixes" below says otherwise. Do not build its review
  header, jump links, phone frame, fake status bar or design notes.
- Colors: ink #162928, muted #607270, tealDark #0F5C57, teal #147A72,
  tealSoft #E3F2F0, lime #B8ED75, line #DBE5E3, screen #F6F9F8,
  surface #FFFFFF, warningBg #FFF3DA, warningInk #8A5A10, error #C93B3B,
  errorBg #FDECEC, successBg #E2F5EB, successInk #16653E.
- Material 3, Inter. Bundle from `assets/fonts/`: Regular (400), Medium (500),
  SemiBold (600), Bold (700). Radius: cards 18, buttons 14, inputs 12.
  Primary buttons 48 high. All tap targets at least 48.
- Logo icon: Icons.eco_outlined. Use SafeArea. No overflow at 360 width.
- Bottom nav (Templates, Sync, Settings) only on those three screens.

## File map (fixed names)
lib/main.dart, lib/app.dart (SyncLeafApp)
lib/theme/app_colors.dart, app_theme.dart
lib/router/app_router.dart
lib/widgets/brand_logo.dart, app_buttons.dart, app_card.dart, status_tag.dart,
  screen_header.dart, stat_box.dart, main_shell.dart
lib/models/form_question.dart, form_template.dart, form_record.dart
lib/data/mock_data.dart
Phase B: lib/data/local/app_database.dart, lib/data/repositories/,
  lib/providers/, lib/services/

## Screens in lib/screens/ (file: class and constructor)
sign_in_screen.dart: SignInScreen()
register_screen.dart: RegisterScreen()
templates_screen.dart: TemplatesScreen()
form_builder_screen.dart: FormBuilderScreen({String? templateId})
preview_screen.dart: PreviewScreen({required String templateId})
new_record_screen.dart: NewRecordScreen({required String templateId, String? recordId})
records_screen.dart: RecordsScreen({required String templateId})
record_detail_screen.dart: RecordDetailScreen({required String templateId, required String recordId})
export_summary_screen.dart: ExportSummaryScreen({required String templateId})
sync_status_screen.dart: SyncStatusScreen()
settings_screen.dart: SettingsScreen()

## Routes (declare "new" before ":id" routes)
/sign-in
/register
/templates, /sync, /settings   (shell route with bottom nav)
/templates/new
/templates/:templateId/edit
/templates/:templateId/preview
/templates/:templateId/records
/templates/:templateId/records/new
/templates/:templateId/records/:recordId
/templates/:templateId/records/:recordId/edit
/templates/:templateId/summary
Use push for drill-down screens so Back works.

## Models
enum QuestionType {
  shortText, longText, number, date, checkboxes, singleChoice,
}
enum SyncStatus { pending, synced, failed }
FormQuestion: id, label, type, required, options, min, max
FormTemplate: id, name, version, questions
FormRecord: id, templateId, templateVersion, answers (Map<String, Object?>
  keyed by question id), createdAt, syncStatus
Single choice: answers are stored as a String holding one of the question
  options. A single choice question needs at least 2 non-empty, unique options.

## Mock data (Phase A)
Templates (name, version, shown question count, shown record count):
  Patient Intake 3, 12, 100; Malaria Survey 1, 8, 24; Household Survey 2, 15, 61.
Patient Intake questions: Full name (shortText, required); Age (number,
  required, 0 to 120); Symptoms (checkboxes: Fever, Cough, Headache);
  Visit date (date).
Records: Amina K., 34, Fever + Cough, 22 Nov 2026, synced;
  John M., 52, Headache, 21 Nov 2026, failed;
  Rosa T., 7, Fever, 21 Nov 2026, pending.
Summary: 100 entries; Fever 46, Cough 31, Headache 23; age average 41,
  min 2, max 87. Sync: 4 pending, 95 synced, 1 failed.

## Design fixes (override the HTML)
- Tapping a template card opens its records. "Open" still opens the builder.
- Records screen has a "New record" button.
- Builder and preview include the Visit date question.
- Field type list includes Checkboxes, with editable options.
- Export copy never says the spreadsheet is encrypted.
- Settings shows device encryption as an "Always on" row, not a switch.
- Deleting a question or record asks for confirmation.
- Sign-in fields start empty with hint text.

## Code rules
- Null-safe Dart, no deprecated APIs, must pass `flutter analyze`.
- Edit files directly. Never leave "..." placeholders.
- Change only what the current chunk needs.
- After changes, run `flutter analyze` and fix every issue.
- Stop and ask before deleting a file, changing the database schema, or adding
  or upgrading a package, unless the prompt approves it.
- If the same error survives 3 attempts, stop and report it.
- End with a short list of files changed.
- Age error text: "Age must be between 0 and 120."

## graphify
This project has a code graph in graphify-out/.
- Before searching or reading many files, run `graphify query "<question>"`.
- Use `graphify explain "<name>"` for one class or function, and `graphify path "<A>" "<B>"` to see how two things connect.
- Open only the files the results point to. Read the current code before editing it.
- If the graph doesn't answer the question or looks outdated, search the files normally.
- Don't read graphify-out/graph.json or graph.html directly, and don't edit anything in graphify-out/.
- After changing code, run `graphify update .`

## Reply style
- Be concise. No introductions or repeated summaries.
- Don't paste unchanged code or whole files in replies.
- End with: files changed, commands run, errors, and how to test.
- Never shorten or omit code written to files.
