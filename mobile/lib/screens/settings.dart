import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../services/formatters.dart';
import '../services/export_import.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/modals.dart';
import '../widgets/toast.dart';
import 'cloud_sync.dart';
import 'shell.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appControllerProvider);
    final ctl = ref.read(appControllerProvider.notifier);
    final s = ctl.appState.settings;
    final c = context.c;

    return PageBody(
      children: [
        const ViewTitle(
          'Settings',
          sub:
              'Your preferences and your data — all of it stays on this device.',
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Check-in reminder'),
              fieldLabel(context, 'Remind me around day'),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<int>(
                  initialValue: s.reminderDay,
                  isExpanded: true,
                  decoration: inputDeco(context),
                  dropdownColor: c.surface,
                  items: List.generate(28, (i) => i + 1)
                      .map(
                        (d) => DropdownMenuItem(
                          value: d,
                          child: Text('$d${ordinal(d)} of the month'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => ctl.setReminderDay(v ?? 1),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'A single gentle nudge on the dashboard — no notifications, no streaks.',
                style: TextStyle(fontSize: 12, color: c.text3),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Appearance'),
              ToggleRow(
                label: 'Calm dark theme',
                sub: 'Easy on the eyes for an evening check-in',
                value: s.theme == 'dark',
                topBorder: false,
                onChanged: (v) => ctl.setTheme(v ? 'dark' : 'light'),
              ),
              ToggleRow(
                label: 'Compact numbers',
                sub: 'Show ₹1.23 Cr / ₹45.6 L on the dashboard',
                value: s.compactNumbers,
                onChanged: (v) => ctl.setCompact(v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Your data'),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'All data stays on this device only. Export regularly to back up.',
                  style: TextStyle(fontSize: 12.5, color: c.text3),
                ),
              ),
              AppButton(
                label: 'Export JSON · full backup',
                block: true,
                onTap: () => _exportJSON(context, ctl),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Import JSON · restore from backup',
                block: true,
                onTap: () => _import(context, ref),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Export CSV · accounts & snapshots',
                block: true,
                onTap: () => _exportCSV(context, ctl),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const CloudSyncCard(),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader('Danger zone', color: c.decline),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'This permanently removes every account and snapshot from this device. Export first.',
                  style: TextStyle(fontSize: 12.5, color: c.text3),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton(
                  label: 'Clear all data',
                  icon: const Icon(Icons.delete_outline),
                  variant: BtnVariant.danger,
                  onTap: () => _clearAll(context, ref),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Center(
          child: Text(
            'Private by design · no accounts · no servers · no tracking',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: c.text3),
          ),
        ),
      ],
    );
  }

  Future<void> _exportJSON(BuildContext context, AppController ctl) async {
    try {
      await exportJSON(ctl.appState);
    } catch (e) {
      if (context.mounted) {
        showToast(context, "Couldn't export — try again");
      }
    }
  }

  Future<void> _exportCSV(BuildContext context, AppController ctl) async {
    try {
      await exportCSV(ctl.appState, ctl.engine);
    } catch (e) {
      if (context.mounted) {
        showToast(context, "Couldn't export — try again");
      }
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    try {
      final imported = await pickImportJSON();
      if (imported == null) return;
      if (!context.mounted) return;
      final ok = await showConfirm(
        context,
        'Replace all current data with this backup? Your existing data will be overwritten.',
      );
      if (!ok) return;
      final ctl = ref.read(appControllerProvider.notifier);
      await ref.read(storageProvider).backupBeforeImport(ctl.appState);
      ctl.replaceState(imported);
      if (context.mounted) {
        ref.read(viewProvider.notifier).state = 'dashboard';
        showToast(context, 'Backup restored');
      }
    } catch (e) {
      if (context.mounted) {
        showToast(context, "Couldn't read that file");
      }
    }
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final ok1 = await showConfirm(
      context,
      'Clear ALL data from this device? This removes every account and snapshot and cannot be undone. Make sure you\'ve exported a backup first.',
    );
    if (!ok1) return;
    if (!context.mounted) return;
    final ok2 = await showConfirm(
      context,
      'Really clear everything? This is your last chance to cancel.',
    );
    if (!ok2) return;
    ref.read(appControllerProvider.notifier).clearAll();
    if (context.mounted) {
      ref.read(viewProvider.notifier).state = 'dashboard';
      showToast(context, 'All data cleared');
    }
  }
}
