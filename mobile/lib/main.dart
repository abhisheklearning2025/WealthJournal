import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'models/models.dart';
import 'services/storage.dart';
import 'services/seed.dart';
import 'services/sync.dart';
import 'services/formatters.dart';
import 'state/providers.dart';
import 'state/session.dart';
import 'theme/app_theme.dart';
import 'screens/shell.dart';
import 'screens/onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_IN', null);

  final storage = await StorageService.create();
  // Boot flow: state = migrate(read() || seed()); write(state).
  // If read() fails to parse, the raw blob is preserved under a separate
  // key and storage.corruptionDetected is set so the UI can warn the user.
  // New users start empty — no sample data. Demo data is opt-in via the
  // onboarding "Explore with sample data" action / AppController.loadSample().
  final AppState state = migrate(await storage.read() ?? emptyState());
  await storage.write(state);
  Fmt.compact = state.settings.compactNumbers;

  runApp(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(storage),
        initialStateProvider.overrideWithValue(state),
        // Local-first cloud sync seam. Ships with the mock backend (round-trips
        // through separate SharedPreferences keys); swap for a real provider
        // here and nothing else changes.
        syncBackendProvider.overrideWithValue(MockSyncBackend(storage.prefs)),
        corruptionDetectedProvider.overrideWith(
          (ref) => storage.corruptionDetected,
        ),
      ],
      child: const NetWorthApp(),
    ),
  );
}

class NetWorthApp extends ConsumerWidget {
  const NetWorthApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appControllerProvider);
    final settings = ref.read(appControllerProvider.notifier).appState.settings;
    Fmt.compact = settings.compactNumbers;
    final dark = settings.theme == 'dark';
    // Local-first onboarding gate: show the guided setup until it's completed
    // (per-device flag in the session store), then the main app. Anyone who
    // already has data counts as onboarded, so existing users are never pushed
    // back through setup (which would duplicate their accounts).
    final onboarded =
        ref.watch(sessionProvider.select((s) => s.onboarded)) ||
        ref.read(appControllerProvider.notifier).appState.accounts.isNotEmpty;
    return MaterialApp(
      title: 'Net Worth',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(false),
      darkTheme: AppTheme.build(true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: onboarded ? const AppShell() : const OnboardingScreen(),
    );
  }
}
