import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import '../models/cats.dart';
import '../services/formatters.dart';
import '../services/sync.dart';
import '../state/providers.dart';
import '../state/session.dart';
import '../widgets/common.dart';

/* First-launch guided setup (mirror of web/components/Onboarding.tsx).
   Local-first: onboarding IS the first data entry — the user picks the accounts
   they have, enters balances (net worth totals up live), and lands on a
   populated dashboard. Cloud sync is offered afterwards, once there's data worth
   syncing — never a prerequisite. The session store's `onboarded` flag is set on
   completion so this runs only once. */

// Sensible starting selection so the flow feels alive, not blank.
const _defaultPicks = {'cash', 'mf', 'epf', 'gold', 'homeloan'};

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0; // 0 welcome, 1 pick, 2 balances, 3 reveal, 4 sync
  final Set<String> _picked = {..._defaultPicks};
  final Map<String, String> _values = {};

  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _authErr;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // ---- derived ----
  List<String> get _orderedCats =>
      [...ASSET_CATS, ...LIAB_CATS].where(_picked.contains).toList();

  double get _assets {
    var s = 0.0;
    for (final k in _picked) {
      if (CATS[k]?.type == 'asset') s += parseNum(_values[k] ?? '');
    }
    return s;
  }

  double get _liab {
    var s = 0.0;
    for (final k in _picked) {
      if (CATS[k]?.type == 'liability') s += parseNum(_values[k] ?? '');
    }
    return s;
  }

  double get _net => _assets - _liab;

  // ---- actions ----
  void _goto(int s) => setState(() {
    _step = s;
    _authErr = null;
  });

  void _finish() {
    final cats = _orderedCats;
    if (cats.isNotEmpty) {
      final vals = {for (final k in cats) k: parseNum(_values[k] ?? '')};
      ref.read(appControllerProvider.notifier).completeSetup(cats, vals);
    }
    final session = ref.read(sessionProvider.notifier);
    if (ref.read(sessionProvider).user != null) {
      session.setSyncEnabled(true).catchError((_) {});
    }
    session.completeOnboarding();
  }

  void _exploreSample() {
    ref.read(appControllerProvider.notifier).loadSample();
    ref.read(sessionProvider.notifier).completeOnboarding();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _authErr = null;
    });
    try {
      await fn();
    } catch (e) {
      final msg = e is Exception
          ? e.toString().replaceFirst('Exception: ', '')
          : 'Something went wrong.';
      if (mounted) setState(() => _authErr = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final user = ref.watch(sessionProvider.select((s) => s.user));

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 468),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(c),
                  const SizedBox(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: _stepBody(c, user),
                        ),
                      ),
                    ),
                  ),
                  _footer(c, user),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppColors c) {
    return Row(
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
          'WealthJournal',
          style: TextStyle(fontWeight: FontWeight.w600, letterSpacing: -0.15),
        ),
        const Spacer(),
        if (_step > 0)
          Row(
            children: List.generate(4, (i) {
              final on = i <= _step - 1;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.only(left: 6),
                width: on ? 20 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: on ? c.accent : c.divider2,
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          ),
      ],
    );
  }

  Widget _stepBody(AppColors c, CloudUser? user) {
    switch (_step) {
      case 1:
        return _pick(c);
      case 2:
        return _balances(c);
      case 3:
        return _reveal(c);
      case 4:
        return _sync(c, user);
      default:
        return _welcome(c);
    }
  }

  // ---- step: welcome ----
  Widget _welcome(AppColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.card),
                  border: Border.all(color: c.divider),
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [c.accentSoft, c.surface],
                  ),
                ),
              ),
              _ring(c, 150),
              _ring(c, 96, opacity: 0.6),
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(Icons.auto_awesome_outlined, color: c.accent, size: 30),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Your net worth, in one honest number.',
          style: TextStyle(
            fontSize: 25,
            height: 1.18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: c.text,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Track everything you own and owe, watch the trend, and keep it entirely on your device. Setup takes a minute.',
          style: TextStyle(fontSize: 15, height: 1.55, color: c.text2),
        ),
        const SizedBox(height: 24),
        AppButton(
          label: 'Set up my net worth',
          variant: BtnVariant.primary,
          large: true,
          block: true,
          onTap: () => _goto(1),
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Explore with sample data',
          large: true,
          block: true,
          onTap: _exploreSample,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_outline, size: 14, color: c.text3),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                'Private by default — no account needed to start',
                style: TextStyle(fontSize: 12.5, color: c.text3),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _ring(AppColors c, double size, {double opacity = 1}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: c.accent.withValues(alpha: 0.28 * opacity),
          width: 1.5,
        ),
      ),
    );
  }

  // ---- step: pick ----
  Widget _pick(AppColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(c, 'What do you have?'),
        _sub(c, 'Tap everything that applies. You can add, edit or remove anytime later.'),
        _groupLabel(c, 'Things you own'),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: ASSET_CATS.map((k) => _chip(c, k)).toList(),
        ),
        _groupLabel(c, 'Things you owe'),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: LIAB_CATS.map((k) => _chip(c, k)).toList(),
        ),
        const SizedBox(height: 18),
        Text(
          _picked.isEmpty
              ? 'Pick at least one to continue.'
              : 'Selected ${_picked.length} — we\'ll ask for a balance next.',
          style: TextStyle(fontSize: 12.5, color: c.text3),
        ),
      ],
    );
  }

  Widget _chip(AppColors c, String key) {
    final cat = CATS[key]!;
    final on = _picked.contains(key);
    return Material(
      color: on ? c.accentSoft : c.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() {
          if (on) {
            _picked.remove(key);
          } else {
            _picked.add(key);
          }
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? c.accent : c.divider2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: cat.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                cat.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: c.text,
                ),
              ),
              if (on) ...[
                const SizedBox(width: 6),
                Icon(Icons.check, size: 14, color: c.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---- step: balances ----
  Widget _balances(AppColors c) {
    final assets = _orderedCats.where((k) => CATS[k]!.type == 'asset').toList();
    final liabs = _orderedCats.where((k) => CATS[k]!.type == 'liability').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(c, 'Add a balance for each'),
        _sub(c, 'Rough figures are fine — you can refine them at your monthly check-in.'),
        if (assets.isNotEmpty) ...[
          _groupLabel(c, 'Assets'),
          ...assets.map((k) => _balRow(c, k)),
        ],
        if (liabs.isNotEmpty) ...[
          _groupLabel(c, 'Liabilities'),
          ...liabs.map((k) => _balRow(c, k)),
        ],
      ],
    );
  }

  Widget _balRow(AppColors c, String key) {
    final cat = CATS[key]!;
    final liab = cat.type == 'liability';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: cat.color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              cat.label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 138,
            child: Container(
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.divider2),
              ),
              padding: const EdgeInsets.only(left: 11, right: 6),
              child: Row(
                children: [
                  Text('₹', style: TextStyle(color: c.text3, fontSize: 14)),
                  const SizedBox(width: 2),
                  Expanded(
                    child: TextFormField(
                      initialValue: _values[key],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 15,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: liab ? c.decline : c.text,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: '0',
                        hintStyle: TextStyle(color: c.text3),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onChanged: (v) => setState(() => _values[key] = v),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- step: reveal ----
  Widget _reveal(AppColors c) {
    final maxAL = [_assets, _liab, 1.0].reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'YOUR NET WORTH',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: c.text2,
                ),
              ),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.97, end: 1),
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) =>
                    Transform.scale(scale: v, alignment: Alignment.centerLeft, child: child),
                child: Text(
                  money(_net),
                  style: TextStyle(
                    fontSize: 42,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.2,
                    color: c.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  color: c.gainSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome_outlined, size: 15, color: c.gain),
                    const SizedBox(width: 6),
                    Text(
                      'Baseline set — your trend line starts here',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.gain,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _revealTile(c, 'Assets', _assets, _assets, maxAL, c.gain)),
            const SizedBox(width: 12),
            Expanded(child: _revealTile(c, 'Liabilities', _liab, _liab, maxAL, c.decline)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.accent.withValues(alpha: 0.18)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.auto_awesome_outlined, size: 17, color: c.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Nice start. Log a monthly check-in and this becomes a trend you can watch climb — we\'ll remind you, no pressure.',
                  style: TextStyle(fontSize: 13, height: 1.5, color: c.text),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _revealTile(
    AppColors c,
    String label,
    double value,
    double fillVal,
    double max,
    Color color,
  ) {
    final pct = max > 0 ? (fillVal / max).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: c.text2,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            money(value),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 7,
              color: c.surface2,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: pct,
                child: Container(color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- step: sync ----
  Widget _sync(AppColors c, CloudUser? user) {
    if (user != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 8),
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.gainSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(Icons.check, color: c.gain, size: 30),
          ),
          const SizedBox(height: 16),
          Text(
            "You're signed in.",
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: c.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Signed in as ${user.email}. Your net worth will sync across your devices — turn it off anytime in Settings.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, height: 1.5, color: c.text2),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(Icons.cloud_outlined, color: c.accent, size: 30),
        ),
        const SizedBox(height: 16),
        _title(c, 'Use it on your phone too?'),
        _sub(
          c,
          'Optional. Sign in to sync this device with WealthJournal on the web and keep a backup. Skip it and everything keeps working offline — your data stays on your device.',
        ),
        const SizedBox(height: 18),
        _fieldLabel(c, 'Email'),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: _inputDeco(c, 'you@example.com'),
        ),
        const SizedBox(height: 12),
        _fieldLabel(c, 'Password'),
        TextField(
          controller: _password,
          obscureText: true,
          decoration: _inputDeco(c, 'At least 6 characters'),
        ),
        if (_authErr != null) ...[
          const SizedBox(height: 8),
          Text(
            _authErr!,
            style: TextStyle(fontSize: 12.5, color: c.decline),
          ),
        ],
        const SizedBox(height: 14),
        AppButton(
          label: _busy ? 'Signing in…' : 'Sign in & turn on sync',
          variant: BtnVariant.primary,
          block: true,
          enabled: !_busy,
          onTap: () => _run(() async {
            await ref
                .read(sessionProvider.notifier)
                .signIn(_email.text, _password.text);
            _password.clear();
          }),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: Divider(color: c.divider)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('or', style: TextStyle(color: c.text3, fontSize: 12.5)),
            ),
            Expanded(child: Divider(color: c.divider)),
          ],
        ),
        const SizedBox(height: 14),
        AppButton(
          label: 'Continue with Google',
          block: true,
          enabled: !_busy,
          onTap: () => _run(
            () => ref.read(sessionProvider.notifier).signInWithProvider('google'),
          ),
        ),
        const SizedBox(height: 9),
        AppButton(
          label: 'Continue with Apple',
          block: true,
          enabled: !_busy,
          onTap: () => _run(
            () => ref.read(sessionProvider.notifier).signInWithProvider('apple'),
          ),
        ),
        if (ref.read(sessionProvider.notifier).backend.isMock) ...[
          const SizedBox(height: 14),
          Text(
            'Demo backend — sign-in is simulated on this device for now. The full flow is wired; a real provider drops in without any UI changes.',
            style: TextStyle(fontSize: 12, height: 1.5, color: c.text3),
          ),
        ],
      ],
    );
  }

  // ---- footer ----
  Widget _footer(AppColors c, CloudUser? user) {
    if (_step == 0) return const SizedBox.shrink();

    final back = Expanded(
      child: AppButton(
        label: 'Back',
        variant: BtnVariant.ghost,
        block: true,
        onTap: () => _goto(_step - 1),
      ),
    );

    if (_step == 4) {
      final signedIn = user != null;
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            Expanded(
              child: AppButton(
                label: signedIn ? 'Done' : 'Skip for now',
                variant: BtnVariant.ghost,
                block: true,
                onTap: _finish,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: signedIn ? 'Go to dashboard' : 'Enter WealthJournal',
                variant: BtnVariant.primary,
                block: true,
                onTap: _finish,
              ),
            ),
          ],
        ),
      );
    }

    late final Widget primary;
    if (_step == 1) {
      primary = AppButton(
        label: 'Continue',
        variant: BtnVariant.primary,
        block: true,
        enabled: _picked.isNotEmpty,
        onTap: () => _goto(2),
      );
    } else if (_step == 2) {
      primary = AppButton(
        label: 'See my net worth',
        variant: BtnVariant.primary,
        block: true,
        onTap: () => _goto(3),
      );
    } else {
      primary = AppButton(
        label: 'Continue',
        variant: BtnVariant.primary,
        block: true,
        onTap: () => _goto(4),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          if (_step == 2) _runningTotal(c),
          Row(children: [back, const SizedBox(width: 10), Expanded(child: primary)]),
        ],
      ),
    );
  }

  Widget _runningTotal(AppColors c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.divider),
      ),
      child: Row(
        children: [
          Text(
            'NET WORTH SO FAR',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: c.text2,
            ),
          ),
          const Spacer(),
          Text(
            money(_net),
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: c.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  // ---- small shared pieces ----
  Widget _title(AppColors c, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: TextStyle(
        fontSize: 23,
        height: 1.18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: c.text,
      ),
    ),
  );

  Widget _sub(AppColors c, String t) =>
      Text(t, style: TextStyle(fontSize: 14.5, height: 1.5, color: c.text2));

  Widget _groupLabel(AppColors c, String t) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      t.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: c.text3,
      ),
    ),
  );

  Widget _fieldLabel(AppColors c, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      t,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.text2),
    ),
  );

  InputDecoration _inputDeco(AppColors c, String hint) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: c.text3),
    filled: true,
    fillColor: c.bg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c.divider2),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: c.accent),
    ),
  );
}
