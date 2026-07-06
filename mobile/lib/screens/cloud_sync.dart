import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import '../services/formatters.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import '../widgets/modals.dart';

/* Optional cloud sync card for Settings (mirror of web/components/CloudSync.tsx).
   Local-first: this whole panel does nothing to your data until you sign in AND
   flip the toggle on. The shipped backend is the mock (see services/sync.dart);
   the UI is identical once a real provider is wired in. */

String _statusLabel(String status, String? lastSyncedAt) {
  if (status == 'syncing') return 'Syncing…';
  if (status == 'error') return 'Sync error';
  if (status == 'ok' || lastSyncedAt != null) {
    return 'Synced ${relDate(lastSyncedAt)}';
  }
  return 'Not synced yet';
}

class CloudSyncCard extends ConsumerStatefulWidget {
  const CloudSyncCard({super.key});
  @override
  ConsumerState<CloudSyncCard> createState() => _CloudSyncCardState();
}

class _CloudSyncCardState extends ConsumerState<CloudSyncCard> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showForm = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
    } catch (e) {
      final msg = e is Exception
          ? e.toString().replaceFirst('Exception: ', '')
          : 'Something went wrong.';
      if (mounted) setState(() => _error = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final session = ref.watch(sessionProvider);
    final ctl = ref.read(sessionProvider.notifier);
    final backend = ctl.backend;

    if (session.user == null) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              'Cloud sync',
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Optional',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.accent,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'WealthJournal works fully offline — your data lives on this device. '
                'Sign in to also keep a copy in the cloud and use it on another device. '
                'Nothing syncs until you turn it on.',
                style: TextStyle(fontSize: 12.5, height: 1.5, color: c.text3),
              ),
            ),
            if (!_showForm)
              AppButton(
                label: 'Sign in to enable sync',
                icon: const Icon(Icons.cloud_outlined),
                block: true,
                onTap: () => setState(() => _showForm = true),
              )
            else ...[
              fieldLabel(context, 'Email'),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: inputDeco(context),
              ),
              const SizedBox(height: 12),
              fieldLabel(context, 'Password'),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: inputDeco(context),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(fontSize: 12.5, color: c.decline)),
              ],
              const SizedBox(height: 14),
              AppButton(
                label: _busy ? 'Signing in…' : 'Sign in & turn on sync',
                variant: BtnVariant.primary,
                block: true,
                enabled: !_busy,
                onTap: () => _run(() async {
                  await ctl.signIn(_email.text, _password.text);
                  await ctl.setSyncEnabled(true);
                  _password.clear();
                  if (mounted) setState(() => _showForm = false);
                }),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Continue with Google',
                block: true,
                enabled: !_busy,
                onTap: () => _run(() async {
                  await ctl.signInWithProvider('google');
                  await ctl.setSyncEnabled(true);
                  if (mounted) setState(() => _showForm = false);
                }),
              ),
              const SizedBox(height: 9),
              AppButton(
                label: 'Continue with Apple',
                block: true,
                enabled: !_busy,
                onTap: () => _run(() async {
                  await ctl.signInWithProvider('apple');
                  await ctl.setSyncEnabled(true);
                  if (mounted) setState(() => _showForm = false);
                }),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => setState(() {
                  _showForm = false;
                  _error = null;
                }),
                child: Text('Cancel', style: TextStyle(color: c.text3)),
              ),
            ],
            if (backend.isMock) ...[
              const SizedBox(height: 12),
              Text(
                'Demo backend — sign-in is simulated on this device (no real server yet). '
                'The full flow is wired; a real provider drops in without UI changes.',
                style: TextStyle(fontSize: 12, height: 1.5, color: c.text3),
              ),
            ],
          ],
        ),
      );
    }

    // ── Signed in ──
    final user = session.user!;
    final initial = (user.name.isNotEmpty ? user.name : user.email)
        .substring(0, 1)
        .toUpperCase();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader('Cloud sync'),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.accent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.email,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      'Signed in via ${backend.label}',
                      style: TextStyle(fontSize: 12.5, color: c.text3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ToggleRow(
            label: 'Sync to cloud',
            sub: "Keep this device's data backed up and available elsewhere",
            value: session.syncEnabled,
            onChanged: (v) => _run(() => ctl.setSyncEnabled(v)),
          ),
          if (session.syncEnabled) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: session.syncStatus == 'ok'
                        ? c.gain
                        : session.syncStatus == 'error'
                        ? c.decline
                        : session.syncStatus == 'syncing'
                        ? c.accent
                        : c.text3,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  _statusLabel(session.syncStatus, session.lastSyncedAt),
                  style: TextStyle(fontSize: 13.5, color: c.text2),
                ),
                const Spacer(),
                AppButton(
                  label: 'Sync now',
                  variant: BtnVariant.ghost,
                  enabled: !_busy && session.syncStatus != 'syncing',
                  onTap: () => _run(() => ctl.syncNow()),
                ),
              ],
            ),
          ],
          if (session.syncStatus == 'error' && session.syncError != null) ...[
            const SizedBox(height: 8),
            Text(
              session.syncError!,
              style: TextStyle(fontSize: 12.5, color: c.decline),
            ),
          ],
          const SizedBox(height: 14),
          AppButton(
            label: 'Sign out',
            block: true,
            enabled: !_busy,
            onTap: () => _run(() => ctl.signOut()),
          ),
        ],
      ),
    );
  }
}
