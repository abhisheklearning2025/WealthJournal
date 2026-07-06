import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../state/providers.dart';
import '../state/session.dart';
import '../widgets/toast.dart';
import 'dashboard.dart';
import 'accounts.dart';
import 'checkin.dart';
import 'transactions.dart';
import 'trends.dart';
import 'settings.dart';

class NavItem {
  final String id, label;
  final IconData icon;
  const NavItem(this.id, this.label, this.icon);
}

const navItems = [
  NavItem('dashboard', 'Dashboard', Icons.home_outlined),
  NavItem('accounts', 'Accounts', Icons.format_list_bulleted),
  NavItem('txns', 'Transactions', Icons.swap_horiz),
  NavItem('checkin', 'Check-in', Icons.check),
  NavItem('trends', 'Trends', Icons.history),
  NavItem('settings', 'Settings', Icons.settings_outlined),
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(viewProvider);
    final c = context.c;
    final wide = MediaQuery.of(context).size.width >= 640;

    if (ref.watch(corruptionDetectedProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        showToast(
          context,
          "Couldn't read your saved data, so we started fresh. A backup was kept on this device.",
        );
        ref.read(corruptionDetectedProvider.notifier).state = false;
      });
    }

    Widget body;
    switch (view) {
      case 'accounts':
        body = const AccountsScreen();
        break;
      case 'txns':
        body = const TransactionsScreen();
        break;
      case 'checkin':
        body = const CheckinScreen();
        break;
      case 'trends':
        body = const TrendsScreen();
        break;
      case 'settings':
        body = const SettingsScreen();
        break;
      default:
        body = const DashboardScreen();
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(wide: wide),
            Expanded(child: body),
          ],
        ),
      ),
      bottomNavigationBar: wide ? null : _BottomNav(view: view),
    );
  }
}

class _TopBar extends ConsumerWidget {
  final bool wide;
  const _TopBar({required this.wide});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    ref.watch(appControllerProvider);
    final theme = ref
        .read(appControllerProvider.notifier)
        .appState
        .settings
        .theme;
    final view = ref.watch(viewProvider);
    return Container(
      decoration: BoxDecoration(
        color: c.bg.withValues(alpha: 0.92),
        border: Border(bottom: BorderSide(color: c.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kMaxWidth),
          child: Row(
            children: [
              _Brand(),
              if (wide) ...[
                const SizedBox(width: 18),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Row(
                      children: navItems.map((n) {
                        final active = n.id == view;
                        return Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: TextButton(
                            onPressed: () =>
                                ref.read(viewProvider.notifier).state = n.id,
                            style: TextButton.styleFrom(
                              backgroundColor: active
                                  ? c.surface2
                                  : Colors.transparent,
                              foregroundColor: active ? c.text : c.text2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                            ),
                            child: Text(
                              n.label,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              const SizedBox(width: 8),
              const _AccountButton(),
              const SizedBox(width: 8),
              _ThemeToggle(dark: theme == 'dark'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.bg, width: 2),
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Net Worth',
          style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: -0.15),
        ),
      ],
    );
  }
}

class _ThemeToggle extends ConsumerWidget {
  final bool dark;
  const _ThemeToggle({required this.dark});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    return Tooltip(
      message: dark ? 'Switch to light theme' : 'Switch to dark theme',
      child: Semantics(
        button: true,
        label: dark ? 'Switch to light theme' : 'Switch to dark theme',
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => ref.read(appControllerProvider.notifier).toggleTheme(),
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.surface,
              border: Border.all(color: c.divider2),
            ),
            child: Icon(
              dark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
              size: 18,
              color: c.text2,
            ),
          ),
        ),
      ),
    );
  }
}

/// Cloud/account entry point in the top bar. Shows a cloud icon when signed
/// out and the account initial when signed in; both open Settings (where the
/// cloud-sync controls live).
class _AccountButton extends ConsumerWidget {
  const _AccountButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final user = ref.watch(sessionProvider.select((s) => s.user));
    final signedIn = user != null;
    final label = signedIn
        ? 'Signed in as ${user.email}'
        : 'Sign in to sync';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => ref.read(viewProvider.notifier).state = 'settings',
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: signedIn ? c.accent : c.surface,
              border: Border.all(color: signedIn ? c.accent : c.divider2),
            ),
            child: signedIn
                ? Text(
                    (user.name.isNotEmpty ? user.name : user.email)
                        .substring(0, 1)
                        .toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  )
                : Icon(Icons.cloud_outlined, size: 18, color: c.text2),
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends ConsumerWidget {
  final String view;
  const _BottomNav({required this.view});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(top: BorderSide(color: c.divider)),
      ),
      padding: EdgeInsets.only(
        top: 6,
        left: 6,
        right: 6,
        bottom: 6 + MediaQuery.of(context).padding.bottom,
      ),
      child: Row(
        children: navItems.map((n) {
          final active = n.id == view;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => ref.read(viewProvider.notifier).state = n.id,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(n.icon, size: 21, color: active ? c.accent : c.text3),
                    const SizedBox(height: 3),
                    Text(
                      n.label,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: active ? c.accent : c.text3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Centered, scrollable page body with responsive padding.
class PageBody extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  const PageBody({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.of(context).size.width < 640;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        narrow ? 16 : 20,
        0,
        narrow ? 16 : 20,
        narrow ? 96 : 120,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kMaxWidth),
          child: Column(
            crossAxisAlignment: crossAxisAlignment,
            children: children,
          ),
        ),
      ),
    );
  }
}
