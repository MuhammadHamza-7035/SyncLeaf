import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/form_template.dart';
import '../providers/template_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/brand_logo.dart';

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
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
