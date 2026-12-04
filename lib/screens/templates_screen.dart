import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/form_template.dart';
import '../providers/template_provider.dart';
import '../services/template_transfer_service.dart';
import '../theme/app_colors.dart';
import '../widgets/brand_logo.dart';

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  final TemplateTransferService _transfer = TemplateTransferService();
  bool _sharing = false;
  bool _importing = false;
  bool _importDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_resumePendingImport());
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _resumePendingImport() async {
    final pending = PendingTemplateImport.pending;
    if (pending == null) return;
    await _confirmImport(pending);
  }

  Future<void> _shareTemplate(FormTemplate template) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await _transfer.shareTemplate(template);
    } on TemplateFileException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not share template. $error');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _importTemplate() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final picked = await _transfer.pickImport();
      if (picked == null) return;
      PendingTemplateImport.hold(picked);
      if (!mounted) return;
      await _confirmImport(picked);
    } on TemplateFileException catch (error) {
      PendingTemplateImport.clear();
      _showMessage(error.message);
    } catch (_) {
      PendingTemplateImport.clear();
      _showMessage('Could not read that file. Try another template file.');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _confirmImport(TemplateFile file) async {
    if (_importDialogOpen) return;
    _importDialogOpen = true;
    final questionCount = file.questionCount;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import template?'),
        content: Text(
          '"${file.name}" with $questionCount '
          'question${questionCount == 1 ? '' : 's'}.\n\n'
          'Records are not included in template files.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    _importDialogOpen = false;
    if (!mounted) return;
    PendingTemplateImport.clear();
    if (confirmed != true) return;

    final provider = context.read<TemplateProvider>();
    final imported = await provider.importTemplate(
      name: file.name,
      questions: file.questions,
    );
    if (!mounted) return;
    _showMessage(
      imported == null
          ? provider.error ?? 'Could not import template.'
          : 'Template imported: ${imported.name}',
    );
  }

  Future<void> _duplicate(FormTemplate template) async {
    final provider = context.read<TemplateProvider>();
    final duplicate = await provider.duplicateTemplate(template);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          duplicate == null
              ? 'Could not duplicate template.'
              : '${template.name} duplicated',
        ),
      ),
    );
  }

  void _openRecords(FormTemplate template) {
    context.push('/templates/${template.id}/records');
  }

  void _openBuilder(FormTemplate template) {
    context.push('/templates/${template.id}/edit');
  }

  void _openTeam(FormTemplate template) {
    context.push('/templates/${template.id}/team');
  }

  Future<void> _rename(FormTemplate template) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _RenameTemplateDialog(initialName: template.name),
    );
    if (name == null || !mounted) return;

    final provider = context.read<TemplateProvider>();
    final renamed = await provider.renameTemplate(id: template.id, name: name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          renamed == null
              ? provider.error ?? 'Could not rename template.'
              : 'Template renamed: ${renamed.name}',
        ),
      ),
    );
  }

  Future<void> _delete(FormTemplate template) async {
    final recordCount = template.recordCount ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete template?'),
        content: Text(
          'Delete "${template.name}"? '
          '$recordCount record${recordCount == 1 ? '' : 's'} will also be '
          'deleted. Export first if you need a copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final provider = context.read<TemplateProvider>();
    final deleted = await provider.deleteTemplate(template.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? '${template.name} deleted'
              : provider.error ?? 'Could not delete template.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Consumer<TemplateProvider>(
          builder: (context, provider, child) {
            final templates = provider.templates;
            if (provider.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (provider.error != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        provider.error!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: provider.load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (provider.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.description_outlined, size: 40),
                      const SizedBox(height: 10),
                      const Text('No templates yet'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => context.push('/templates/new'),
                        child: const Text('New template'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _importing ? null : _importTemplate,
                        icon: const Icon(Icons.file_download_outlined, size: 18),
                        label: const Text('Import template'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(child: BrandLogo(compact: true)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tealSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${templates.length} Active',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.tealDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Templates',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                            ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => context.push('/templates/new'),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('New template'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _importing ? null : _importTemplate,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: const Text('Import template'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const SizedBox(height: 14),
                ...templates.map(
                  (template) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: AppColors.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openRecords(template),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      template.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  _TemplateVersionTag(
                                    version: template.version,
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Template options',
                                    icon: const Icon(
                                      Icons.more_vert,
                                      color: AppColors.muted,
                                    ),
                                    onSelected: (value) {
                                      switch (value) {
                                        case 'team':
                                          _openTeam(template);
                                        case 'rename':
                                          _rename(template);
                                        case 'delete':
                                          _delete(template);
                                      }
                                    },
                                    itemBuilder: (context) {
                                      final owned =
                                          !template.isShared ||
                                          template.shareRole == 'lead';
                                      return [
                                        if (owned)
                                          const PopupMenuItem(
                                            value: 'team',
                                            child: Text('Team'),
                                          ),
                                        const PopupMenuItem(
                                          value: 'rename',
                                          child: Text('Rename'),
                                        ),
                                        const PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Delete'),
                                        ),
                                      ];
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children:
                                    [
                                          Text(
                                            '${template.questionCount ?? template.questions.length} questions',
                                          ),
                                          const Text('·'),
                                          Text('version ${template.version}'),
                                          const Text('·'),
                                          Text(
                                            '${template.recordCount ?? 0} records',
                                          ),
                                        ]
                                        .map(
                                          (item) => DefaultTextStyle.merge(
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall!
                                                .copyWith(
                                                  color: AppColors.muted,
                                                ),
                                            child: item,
                                          ),
                                        )
                                        .toList(),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => _openBuilder(template),
                                      child: const Text('Open'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _duplicate(template),
                                      child: const Text('Duplicate'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _sharing
                                    ? null
                                    : () => _shareTemplate(template),
                                icon: const Icon(Icons.share_outlined, size: 18),
                                label: const Text('Share'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TemplateVersionTag extends StatelessWidget {
  const _TemplateVersionTag({required this.version});

  final int version;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.tealSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'v$version',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.tealDark, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _RenameTemplateDialog extends StatefulWidget {
  const _RenameTemplateDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameTemplateDialog> createState() => _RenameTemplateDialogState();
}

class _RenameTemplateDialogState extends State<_RenameTemplateDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename template'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Template name'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
