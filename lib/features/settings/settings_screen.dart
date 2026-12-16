import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/spacing.dart';
import '../../core/widgets/section_header.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/providers.dart';

/// Time limit, sound, vibration and app info (task 2.13).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final notifier = ref.read(settingsProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(S.titleSettings)),
      body: settings == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const SectionHeader(S.settingsGame),
                  Text(S.settingsTime, style: textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final option in AppSettings.timeLimitOptions)
                        ChoiceChip(
                          label: Text(
                            option == null
                                ? S.settingsNoLimit
                                : S.settingsSeconds(option),
                          ),
                          selected: settings.timeLimitSeconds == option,
                          selectedColor: AppColors.gold,
                          labelStyle: TextStyle(
                            color: settings.timeLimitSeconds == option
                                ? AppColors.background
                                : AppColors.textPrimary,
                          ),
                          onSelected: (_) => notifier.change(
                            (s) => s.copyWith(timeLimitSeconds: () => option),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const SectionHeader(S.settingsFeedback),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(S.settingsSound),
                    subtitle: const Text(S.settingsSoundHint),
                    value: settings.sound,
                    onChanged: (v) =>
                        notifier.change((s) => s.copyWith(sound: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(S.settingsHaptics),
                    subtitle: const Text(S.settingsHapticsHint),
                    value: settings.haptics,
                    onChanged: (v) =>
                        notifier.change((s) => s.copyWith(haptics: v)),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const SectionHeader(S.settingsInfo),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(S.settingsVersion),
                    trailing: Text(S.appVersion),
                  ),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(S.settingsOffline),
                    trailing: Text(S.settingsOfflineValue),
                  ),
                ],
              ),
            ),
    );
  }
}
