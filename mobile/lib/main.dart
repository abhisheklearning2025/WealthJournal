import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'models/models.dart';
import 'services/storage.dart';
import 'services/seed.dart';
import 'services/formatters.dart';
import 'state/providers.dart';
import 'theme/app_theme.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_IN', null);

  final storage = await StorageService.create();
  // Boot flow: state = migrate(read() || seed()); write(state).
  // If read() fails to parse, the raw blob is preserved under a separate
  // key and storage.corruptionDetected is set so the UI can warn the user.
  final AppState state = migrate(await storage.read() ?? seed());
  await storage.write(state);
  Fmt.compact = state.settings.compactNumbers;

  runApp(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(storage),
        initialStateProvider.overrideWithValue(state),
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
    return MaterialApp(
      title: 'Net Worth',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(false),
      darkTheme: AppTheme.build(true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: const AppShell(),
    );
  }
}
