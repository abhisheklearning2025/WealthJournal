import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../models/models.dart';
import '../services/engine.dart';
import '../services/formatters.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/charts.dart';
import '../widgets/modals.dart';
import 'shell.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  void _go(WidgetRef ref, String v) =>
      ref.read(viewProvider.notifier).state = v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appControllerProvider);
    final ctl = ref.read(appControllerProvider.notifier);
    final eng = ctl.engine;
    final st = eng.state;
    final c = context.c;
    final trendMode = ref.watch(trendModeProvider);

    if (st.accounts.isEmpty) {
      return PageBody(
        children: [
          const SizedBox(height: 22),
          EmptyState(
            title: 'Add your first account to see your net worth',
            body:
                'Everything stays on this device. Add what you own and owe — start with just one.',
            cta: 'Add your first account',
            onCta: () => openAccountModal(context, ref),
          ),
        ],
      );
    }

    final t = eng.totals(st.accounts);
    final snaps = st.snapshots;
    final last = snaps.isNotEmpty ? snaps.last : null;
    final prev = snaps.length >= 2 ? snaps[snaps.length - 2] : null;
    final change = last != null && prev != null
        ? last.netWorth - prev.netWorth
        : 0.0;
    final changePct = prev != null && prev.netWorth != 0
        ? change / prev.netWorth.abs() * 100
        : 0.0;
    final dir = change > 0 ? 'up' : (change < 0 ? 'down' : 'flat');
    final asof = last != null ? monthLabel(last.month) : 'today';
    final ref12 = eng.snapAtOrBefore(
      snaps,
      Engine.shiftMonth(monthKeyOf(), -12),
    );
    final hasYr = ref12 != null && ref12.month != monthKeyOf();
    final yr = hasYr ? t.netWorth - ref12.netWorth : 0.0;
    final nwShown = trendMode == 'without' ? t.netWorthExHome : t.netWorth;
    final ml = eng.monthsLogged();

    // insight line
    String? insight;
    if (snaps.length >= 2) {
      final rep = eng.buildReport('monthly');
      final drv = rep?.topDriverLabel?.toLowerCase() ?? '';
      String s;
      if (dir == 'up') {
        s = 'Up ${money(change.abs())} (+${changePct.abs().toStringAsFixed(1)}%) this month${drv.isNotEmpty ? ', mostly from your $drv' : ''}.';
      } else if (dir == 'down') {
        s = 'Down ${money(change.abs())} (−${changePct.abs().toStringAsFixed(1)}%) this month — markets move.${hasYr && yr > 0 ? " You're still up ${money(yr)} over the past year." : ''}';
      } else {
        s = 'Little changed this month — a calm, steady month.';
      }
      final mtx = eng.txForMonth(monthKeyOf());
      final mSpent = Engine.sumKind(mtx, 'expense');
      final topC = Engine.topCatLabel(Engine.spendByCat(mtx));
      if (mSpent > 0) {
        s +=
            ' You spent ${money(mSpent)} this month${topC != null ? ', mostly on ${topC.toLowerCase()}' : ''}.';
      }
      insight = s;
    }

    final mtx = eng.txForMonth(monthKeyOf());
    final spent = Engine.sumKind(mtx, 'expense');
    final recv = Engine.sumKind(mtx, 'income');
    final netcf = recv - spent;
    final owed = eng.derivedReceivable(), owe = eng.derivedPayable();
    final hasTx = st.transactions.isNotEmpty, hasLoans = st.loans.isNotEmpty;

    final children = <Widget>[];

    // banner
    if (eng.dueForCheckin() && st.bannerDismissed != monthKeyOf()) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(Radii.card),
              border: Border.all(color: c.accent.withValues(alpha: 0.22)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "It's been a month — ready for your 5-minute check-in?",
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Update your balances and we'll save a fresh snapshot.",
                        style: TextStyle(fontSize: 13, color: c.text2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                AppButton(
                  label: 'Start',
                  variant: BtnVariant.primary,
                  onTap: () => _go(ref, 'checkin'),
                ),
                Tooltip(
                  message: 'Dismiss reminder',
                  child: IconButton(
                    onPressed: () => ctl.dismissBanner(),
                    icon: Icon(Icons.close, size: 18, color: c.text3),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // hero
    children.add(
      Padding(
        padding: const EdgeInsets.only(top: 22),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Net worth${trendMode == 'without' ? ' · without home' : ''}',
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  money(nwShown),
                  style: const TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.8,
                    height: 1,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 18,
                runSpacing: 14,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  if (dir == 'flat')
                    const StatChip(dir: 'flat', label: 'No change yet')
                  else
                    StatChip(
                      dir: dir,
                      label: money(change.abs()),
                      pct:
                          '${changePct >= 0 ? '+' : '−'}${changePct.abs().toStringAsFixed(1)}%',
                    ),
                  Text(
                    'Data as of $asof${ml > 0 ? " · You've logged $ml of the last 12 months" : ''}',
                    style: TextStyle(fontSize: 13, color: c.text3),
                  ),
                ],
              ),
              if (insight != null) ...[
                const SizedBox(height: 16),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      insight,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.55,
                        color: c.text,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => _go(ref, 'trends'),
                      child: Text(
                        ' Read full report →',
                        style: TextStyle(
                          fontSize: 14.5,
                          color: c.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    // tiles
    if (hasTx || hasLoans) {
      final cfTile = AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'This month · cash flow',
                  style: TextStyle(fontSize: 12.5, color: c.text2),
                ),
                GestureDetector(
                  onTap: () => _go(ref, 'txns'),
                  child: Text(
                    'Open log →',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              signFull(netcf),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: netcf > 0 ? c.gain : (netcf < 0 ? c.decline : c.text),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _cfCol(
                    context,
                    'Received',
                    money(recv),
                    recv,
                    recv + spent,
                    c.gain,
                    true,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _cfCol(
                    context,
                    'Spent',
                    money(spent),
                    spent,
                    recv + spent,
                    c.decline,
                    false,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
      final lbTile = AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Lent & borrowed',
                  style: TextStyle(fontSize: 12.5, color: c.text2),
                ),
                GestureDetector(
                  onTap: () => _go(ref, 'txns'),
                  child: Text(
                    'Ledger →',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 26,
              runSpacing: 10,
              children: [
                _miniStat(context, 'Owed to you', money(owed), c.gain),
                _miniStat(context, 'You owe', money(owe), c.text),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Already counted inside your net worth.',
              style: TextStyle(fontSize: 12, color: c.text3),
            ),
          ],
        ),
      );
      children.add(const SizedBox(height: 20));
      children.add(Grid2(left: cfTile, right: lbTile));
    }

    // trend card
    children.add(const SizedBox(height: 20));
    children.add(
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              'Trend',
              trailing: Segmented(
                options: const [
                  (value: 'with', label: 'With home'),
                  (value: 'without', label: 'Without home'),
                ],
                selected: trendMode,
                onChanged: (v) =>
                    ref.read(trendModeProvider.notifier).state = v,
              ),
            ),
            TrendChart(
              points: snaps
                  .map(
                    (s) => ChartPoint(
                      trendMode == 'without' ? s.netWorthExHome : s.netWorth,
                      monthLabel(s.month),
                      fmt(
                        trendMode == 'without' ? s.netWorthExHome : s.netWorth,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );

    // grid2: assets vs liab + allocation
    children.add(const SizedBox(height: 20));
    children.add(
      Grid2(
        left: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Assets vs Liabilities'),
              BarRow(
                label: 'Assets',
                value: t.totalAssets,
                max: t.totalAssets,
                color: c.accent,
                display: money(t.totalAssets),
              ),
              BarRow(
                label: 'Liabilities',
                value: t.totalLiabilities,
                max: t.totalAssets,
                color: c.decline,
                display: money(t.totalLiabilities),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.only(top: 14),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.divider)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Net worth',
                      style: TextStyle(color: c.text2, fontSize: 14),
                    ),
                    Text(
                      money(t.netWorth),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        right: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Asset allocation'),
              Donut(
                slices: eng
                    .assetAllocation(st.accounts)
                    .map(
                      (s) => (color: s.color, label: s.label, value: s.value),
                    )
                    .toList(),
                centerVal: t.netWorth,
              ),
            ],
          ),
        ),
      ),
    );

    // liquid vs total
    children.add(const SizedBox(height: 20));
    final liqMax = [
      t.netWorth,
      t.liquidNetWorth,
      1.0,
    ].reduce((a, b) => a > b ? a : b);
    children.add(
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader('Liquid vs total'),
            BarRow(
              label: 'Liquid net worth',
              value: t.liquidNetWorth < 0 ? 0 : t.liquidNetWorth,
              max: liqMax,
              color: c.gain,
              display: money(t.liquidNetWorth),
            ),
            BarRow(
              label: 'Total net worth',
              value: t.netWorth < 0 ? 0 : t.netWorth,
              max: liqMax,
              color: c.accent,
              display: money(t.netWorth),
            ),
            const SizedBox(height: 14),
            Text(
              "Liquid excludes property, vehicles and anything you've marked illiquid.",
              style: TextStyle(fontSize: 12.5, color: c.text3, height: 1.5),
            ),
          ],
        ),
      ),
    );

    return PageBody(children: children);
  }

  Widget _cfCol(
    BuildContext context,
    String label,
    String val,
    double num,
    double denom,
    Color color,
    bool posLabel,
  ) {
    final c = context.c;
    final pct = denom > 0 ? (num / denom * 100).round() : 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: c.text2)),
            Text(
              val,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: posLabel ? c.gain : c.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 10,
            color: c.surface2,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: pct / 100,
              child: Container(color: color),
            ),
          ),
        ),
      ],
    );
  }

  Widget _miniStat(BuildContext context, String label, String val, Color col) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: c.text3)),
        const SizedBox(height: 2),
        Text(
          val,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: col,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
