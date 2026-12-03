import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/form_question.dart';
import '../models/form_template.dart';

typedef TemplateTempDirectoryProvider = Future<Directory> Function();
typedef TemplateFileShare = Future<void> Function(File file);
typedef TemplateFilePicker = Future<PickedTemplateFile?> Function();

class TemplateFileException implements Exception {
  const TemplateFileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A template read from a `.syncleaf.json` file, already validated.
class TemplateFile {
  const TemplateFile({required this.name, required this.questions});

  final String name;
  final List<FormQuestion> questions;

  int get questionCount => questions.length;
}

class PickedTemplateFile {
  const PickedTemplateFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Holds a picked template until the user confirms it, so a rebuild (for
/// example when the app lock screen appears) does not lose the file.
abstract final class PendingTemplateImport {
  static TemplateFile? _pending;

  static TemplateFile? get pending => _pending;

  static void hold(TemplateFile file) => _pending = file;

  static void clear() => _pending = null;
}

/// Shares a template as a JSON file containing the form only, and reads
/// template files back for import.
class TemplateTransferService {
  TemplateTransferService({
    TemplateTempDirectoryProvider? temporaryDirectoryProvider,
    TemplateFileShare? shareFile,
    TemplateFilePicker? filePicker,
  }) : _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? getTemporaryDirectory,
       _shareFile = shareFile ?? _shareWithSystem,
       _filePicker = filePicker ?? _pickWithSystem;

  static const String format = 'syncleaf-template';
  static const int formatVersion = 1;
  static const int maxFileBytes = 1024 * 1024;
  static const int maxQuestions = 200;

  final TemplateTempDirectoryProvider _temporaryDirectoryProvider;
  final TemplateFileShare _shareFile;
  final TemplateFilePicker _filePicker;

  String encodeTemplate(FormTemplate template) {
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'formatVersion': formatVersion,
      'name': template.name,
      'questions': template.questions.map(_questionToMap).toList(),
    });
  }

  String fileNameFor(String name) {
    final cleaned = name
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
        .trim();
    return '${cleaned.isEmpty ? 'Template' : cleaned}.syncleaf.json';
  }

  Future<File> writeTemplateFile(FormTemplate template) async {
    final directory = await _temporaryDirectoryProvider();
    final file = File(p.join(directory.path, fileNameFor(template.name)));
    await file.writeAsString(encodeTemplate(template), flush: true);
    return file;
  }

  Future<void> shareTemplate(FormTemplate template) async {
    final file = await writeTemplateFile(template);
    await _shareFile(file);
  }

  /// Opens the system file picker. Returns null when the user cancels.
  Future<TemplateFile?> pickImport() async {
    final picked = await _filePicker();
    if (picked == null) return null;
    return decodeBytes(picked.bytes);
  }

  TemplateFile decodeBytes(Uint8List bytes) {
    if (bytes.length > maxFileBytes) {
      throw const TemplateFileException('This file is larger than 1 MB.');
    }
    String content;
    try {
      content = utf8.decode(bytes);
    } on FormatException {
      throw const TemplateFileException('This file is not valid JSON.');
    }
    return decode(content);
  }

  TemplateFile decode(String content) {
    Object? decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      throw const TemplateFileException('This file is not valid JSON.');
    }
    if (decoded is! Map) {
      throw const TemplateFileException('This is not a SyncLeaf template.');
    }
    final map = Map<String, dynamic>.from(decoded);
    if (map['format'] != format || map['formatVersion'] != formatVersion) {
      throw const TemplateFileException('This is not a SyncLeaf template.');
    }

    final rawName = map['name'];
    if (rawName is! String || rawName.trim().isEmpty) {
      throw const TemplateFileException('The template name is empty.');
    }

    final rawQuestions = map['questions'];
    if (rawQuestions is! List) {
      throw const TemplateFileException(
        'A template must have between 1 and 200 questions.',
      );
    }
    if (rawQuestions.isEmpty || rawQuestions.length > maxQuestions) {
      throw const TemplateFileException(
        'A template must have between 1 and 200 questions.',
      );
    }

    final seenIds = <String>{};
    final questions = <FormQuestion>[];
    for (var index = 0; index < rawQuestions.length; index++) {
      questions.add(
        _questionFromMap(rawQuestions[index], index + 1, seenIds),
      );
    }

    return TemplateFile(name: rawName.trim(), questions: questions);
  }

  FormQuestion _questionFromMap(
    Object? rawQuestion,
    int position,
    Set<String> seenIds,
  ) {
    if (rawQuestion is! Map) {
      throw TemplateFileException('Question $position is invalid.');
    }
    final map = Map<String, dynamic>.from(rawQuestion);

    final id = map['id'];
    if (id is! String || id.trim().isEmpty) {
      throw TemplateFileException('Question $position is missing an id.');
    }
    if (!seenIds.add(id)) {
      throw const TemplateFileException('Question ids must be unique.');
    }

    final label = map['label'];
    if (label is! String || label.trim().isEmpty) {
      throw TemplateFileException('Question $position needs a label.');
    }

    final typeName = map['type'];
    QuestionType? type;
    for (final value in QuestionType.values) {
      if (value.name == typeName) {
        type = value;
        break;
      }
    }
    if (type == null) {
      throw TemplateFileException(
        'Question $position has an unknown field type.',
      );
    }

    final required = map['required'];
    if (required != null && required is! bool) {
      throw TemplateFileException('Question $position is invalid.');
    }

    final rawOptions = map['options'];
    final options = <String>[];
    if (rawOptions != null) {
      if (rawOptions is! List) {
        throw TemplateFileException('Question $position has invalid options.');
      }
      for (final option in rawOptions) {
        if (option is! String) {
          throw TemplateFileException(
            'Question $position has invalid options.',
          );
        }
        final trimmed = option.trim();
        if (trimmed.isNotEmpty) options.add(trimmed);
      }
    }

    if (type == QuestionType.checkboxes && options.isEmpty) {
      throw TemplateFileException(
        'Question $position needs at least one option.',
      );
    }
    if (type == QuestionType.singleChoice && options.toSet().length < 2) {
      throw TemplateFileException(
        'Question $position needs at least two options.',
      );
    }

    final min = _number(map['min'], position);
    final max = _number(map['max'], position);
    if (min != null && max != null && min > max) {
      throw TemplateFileException(
        'Question $position has a minimum greater than its maximum.',
      );
    }

    return FormQuestion(
      id: id,
      label: label.trim(),
      type: type,
      required: required == true,
      options: options,
      min: min,
      max: max,
    );
  }

  num? _number(Object? value, int position) {
    if (value == null) return null;
    if (value is num) return value;
    throw TemplateFileException('Question $position is invalid.');
  }

  Map<String, Object?> _questionToMap(FormQuestion question) => {
    'id': question.id,
    'label': question.label,
    'type': question.type.name,
    'required': question.required,
    'options': question.options,
    if (question.min != null) 'min': question.min,
    if (question.max != null) 'max': question.max,
  };
}

Future<PickedTemplateFile?> _pickWithSystem() async {
  final files = await FilePicker.pickFiles(
    dialogTitle: 'Choose a SyncLeaf template',
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  if (files.isEmpty) return null;
  final file = files.first;
  final length = await file.length();
  if (length != null && length > TemplateTransferService.maxFileBytes) {
    throw const TemplateFileException('This file is larger than 1 MB.');
  }
  return PickedTemplateFile(name: file.name, bytes: await file.readAsBytes());
}

Future<void> _shareWithSystem(File file) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      title: p.basename(file.path),
      text: 'SyncLeaf form template. Records are not included.',
    ),
  );
}
