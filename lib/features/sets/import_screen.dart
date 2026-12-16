import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation.dart';
import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/utils/id.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/import/set_importer.dart';
import '../../data/import/set_validator.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';

/// Paste or pick a set, check it, then save it (tasks 3.2 and 3.3).
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _text = TextEditingController();
  final _name = TextEditingController();
  ValidationResult? _result;

  @override
  void dispose() {
    _text.dispose();
    _name.dispose();
    super.dispose();
  }

  void _check() {
    final raw = _text.text;
    if (raw.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(S.importEmptyInput)));
      return;
    }
    final result = const SetImporter().parse(raw);
    setState(() {
      _result = result;
      _name.text = result.set?.name ?? '';
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(S.importClipboardEmpty)));
      return;
    }
    _text.text = text;
    _check();
  }

  Future<void> _pickFile() async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json', 'txt'],
    );
    final file = picked.firstOrNull;
    if (!mounted) return;
    if (file == null) {
      messenger.showSnackBar(const SnackBar(content: Text(S.importFileFailed)));
      return;
    }
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    _text.text = utf8.decode(bytes, allowMalformed: true);
    _check();
  }

  /// Adds " (2)", " (3)" … when a set with the same name already exists.
  String _uniqueName(String wanted, List<QuestionSet> existing) {
    final names = existing.map((s) => s.name).toSet();
    if (!names.contains(wanted)) return wanted;
    var n = 2;
    while (names.contains('$wanted ($n)')) {
      n++;
    }
    return '$wanted ($n)';
  }

  Future<void> _save(QuestionSet parsed) async {
    final sets = ref.read(setsProvider).value ?? const <QuestionSet>[];
    final name = _uniqueName(
      _name.text.trim().isEmpty ? parsed.name : _name.text.trim(),
      sets,
    );
    final set = parsed.copyWith(
      id: newId(),
      name: name,
      createdAt: DateTime.now(),
      enabled: true,
      isDefault: false,
    );
    await ref.read(setsProvider.notifier).save(set);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(S.setsSaved(name))));
    backToSets(context);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final result = _result;
    final set = result?.set;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: S.setsBack,
          icon: const Icon(Icons.arrow_back),
          onPressed: () => backToSets(context),
        ),
        title: const Text(S.titleSetImport),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            TextField(
              controller: _text,
              minLines: 6,
              maxLines: 10,
              decoration: const InputDecoration(hintText: S.importPasteHint),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste),
                  label: const Text(S.importFromClipboard),
                ),
                OutlinedButton.icon(
                  onPressed: _pickFile,
                  icon: const Icon(Icons.folder_open),
                  label: const Text(S.importFromFile),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(label: S.importCheck, onPressed: _check),
            if (result != null) ...[
              const SizedBox(height: AppSpacing.lg),
              if (result.errors.isNotEmpty)
                _Messages(
                  title: S.importErrors,
                  messages: result.errors,
                  color: AppColors.coral,
                ),
              if (result.warnings.isNotEmpty)
                _Messages(
                  title: S.importWarnings,
                  messages: result.warnings,
                  color: AppColors.goldLight,
                ),
              if (set != null) ...[
                TextField(
                  controller: _name,
                  maxLength: SetValidator.maxSetName,
                  decoration: const InputDecoration(
                    labelText: S.importNameLabel,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  S.importPreview(set.questionCount, set.categories.length),
                  style: textTheme.bodySmall,
                ),
                for (final c in set.categories)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(c.name),
                    trailing: Text('${c.questions.length}'),
                  ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(label: S.importSave, onPressed: () => _save(set)),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages({
    required this.title,
    required this.messages,
    required this.color,
  });

  final String title;
  final List<String> messages;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          for (final m in messages)
            Text(m, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
