import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/app_theme.dart';
import '../models/cats.dart';
import '../models/models.dart';
import '../services/engine.dart';
import '../services/formatters.dart';
import '../services/export_import.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/charts.dart';
import '../widgets/toast.dart';
import 'shell.dart';

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appControllerProvider);
    final eng = ref.read(appControllerProvider.notifier).engine;
    final st = eng.state;
    final period = ref.watch(trendsPeriodProvider);

    if (st.snapshots.length < 2) {
      return PageBody(
        children: [
          const ViewTitle(
            'Trends',
            sub:
                'A quiet look back — your written report first, then the numbers behind it.',
          ),
          EmptyState(
            icon: Icons.show_chart,
            title: 'Not enough history yet',
            body:
                'Save a couple of monthly check-ins and your report and trends will appear here.',
            cta: 'Start a check-in',
            onCta: () => ref.read(viewProvider.notifier).state = 'checkin',
          ),
        ],
      );
    }

    final rep = eng.buildReport(period)!;
    final children = <Widget>[
      const ViewTitle(
        'Trends',
        sub:
            'A quiet look back — your written report first, then the numbers behind it.',
      ),
      Align(
        alignment: Alignment.centerRight,
        child: Segmented(
          options: PERIODS.entries
              .map((e) => (value: e.key, label: e.value.label))
              .toList(),
          selected: period,
          onChanged: (v) => ref.read(trendsPeriodProvider.notifier).state = v,
        ),
      ),
      const SizedBox(height: 16),
      _reportCard(context, ref, eng, rep),
      _sectionHead(context, 'Where these numbers come from'),
      WrapGrid(
        children: [_growthCard(context, eng), _bestWorstCard(context, eng)],
      ),
      const SizedBox(height: 18),
      _analyticsTrendCard(context, eng),
      const SizedBox(height: 18),
      WrapGrid(
        children: [
          _allocationDriftCard(context, eng),
          _concentrationCard(context, eng),
        ],
      ),
      const SizedBox(height: 18),
      WrapGrid(
        children: [_liquidityCard(context, eng), _debtCard(context, eng)],
      ),
      const SizedBox(height: 18),
      WrapGrid(
        children: [
          _leaderboardCard(context, rep),
          _milestonesCard(context, eng),
        ],
      ),
    ];

    if (st.transactions.isNotEmpty || st.loans.isNotEmpty) {
      children.add(_sectionHead(context, 'Spending & cash flow'));
      children.add(_spendOverviewCard(context, eng, rep));
      children.add(const SizedBox(height: 18));
      children.add(
        WrapGrid(
          children: [
            _spendCategoryCard(context, eng, rep),
            _cashflowCard(context, eng),
          ],
        ),
      );
      children.add(_sectionHead(context, 'Lent & borrowed'));
      children.add(
        WrapGrid(
          children: [_lendBorrowCard(context, eng), _settleCard(context, eng)],
        ),
      );
    }

    children.add(const SizedBox(height: 18));
    children.add(_snapshotTable(context, ref, eng));

    return PageBody(children: children);
  }

  Widget _sectionHead(BuildContext context, String text) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 34, 4, 4),
      child: Text(text, style: TextStyle(color: c.text2, fontSize: 13)),
    );
  }

  // ---------- report card ----------
  Widget _reportCard(
    BuildContext context,
    WidgetRef ref,
    Engine eng,
    Report rep,
  ) {
    final c = context.c;
    final stats = <(String, String)>[
      ('Opening net worth', fmt(rep.opening.netWorth)),
      ('Closing net worth', fmt(rep.closing.netWorth)),
      ('Change', '${signFull(rep.change)} · ${pctStr(rep.pct)}'),
      ('Total assets', fmt(rep.closing.totalAssets)),
      ('Total liabilities', fmt(rep.closing.totalLiabilities)),
      ('Biggest mover', rep.biggestMover?.label ?? '—'),
    ];
    return AppCard(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'REPORT · ${rep.pLabel}',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 0.7,
              color: c.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            rep.headline,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 14),
          Text(rep.narr, style: const TextStyle(fontSize: 15.5, height: 1.65)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: c.divider),
                bottom: BorderSide(color: c.divider),
              ),
            ),
            child: _cellsGrid(
              context,
              stats
                  .map(
                    (s) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.$1,
                          style: TextStyle(fontSize: 12, color: c.text3),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.$2,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
              colsWide: 3,
              colsNarrow: 2,
              rowGap: 16,
              colGap: 14,
            ),
          ),
          const SizedBox(height: 20),
          _cmpTable(context, rep),
          if (rep.observations.isNotEmpty) ...[
            const SizedBox(height: 18),
            ...rep.observations.map((o) => _obsItem(context, o)),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              AppButton(
                label: 'Export report',
                onTap: () async {
                  await Share.share(eng.buildReportText(rep));
                },
              ),
              const SizedBox(width: 10),
              AppButton(
                label: 'Copy as text',
                variant: BtnVariant.ghost,
                onTap: () {
                  Clipboard.setData(
                    ClipboardData(text: eng.buildReportText(rep)),
                  );
                  showToast(context, 'Report copied');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cmpTable(BuildContext context, Report rep) {
    final c = context.c;
    TextStyle th = TextStyle(
      fontSize: 11.5,
      letterSpacing: 0.5,
      fontWeight: FontWeight.w600,
      color: c.text3,
    );
    Widget headerRow = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text('FIGURE', style: th)),
          Expanded(
            flex: 2,
            child: Text('THIS PERIOD', style: th, textAlign: TextAlign.right),
          ),
          Expanded(
            flex: 2,
            child: Text('PREVIOUS', style: th, textAlign: TextAlign.right),
          ),
        ],
      ),
    );
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.divider)),
          ),
          child: headerRow,
        ),
        ...rep.comparison.map(
          (r) => Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    r.label,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    r.cur,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    r.prev,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: c.text2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _obsItem(BuildContext context, Observation o) {
    final c = context.c;
    final dotColor = o.tone == 'good'
        ? c.gain
        : (o.tone == 'note' ? c.decline : c.text3);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              o.text,
              style: TextStyle(fontSize: 13.5, height: 1.55, color: c.text2),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- generic helpers ----------
  Widget _card(
    BuildContext context,
    String title, {
    Widget? trailing,
    required List<Widget> children,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title, trailing: trailing),
          ...children,
        ],
      ),
    );
  }

  Widget _cardEmpty(BuildContext context, String title, String msg) {
    final c = context.c;
    return _card(
      context,
      title,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(msg, style: TextStyle(color: c.text2)),
        ),
      ],
    );
  }

  Widget _kv(
    BuildContext context,
    String label,
    Widget value, {
    bool border = true,
  }) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: border ? Border(bottom: BorderSide(color: c.divider)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 14, color: c.text2)),
          ),
          value,
        ],
      ),
    );
  }

  Widget _cellsGrid(
    BuildContext context,
    List<Widget> cells, {
    required int colsWide,
    required int colsNarrow,
    double rowGap = 12,
    double colGap = 12,
  }) {
    return LayoutBuilder(
      builder: (context, cons) {
        final cols = cons.maxWidth <= 560 ? colsNarrow : colsWide;
        final rows = <Widget>[];
        for (int i = 0; i < cells.length; i += cols) {
          final rowCells = <Widget>[];
          for (int j = 0; j < cols; j++) {
            final idx = i + j;
            rowCells.add(
              Expanded(
                child: idx < cells.length ? cells[idx] : const SizedBox(),
              ),
            );
            if (j < cols - 1) rowCells.add(SizedBox(width: colGap));
          }
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rowCells,
            ),
          );
          if (i + cols < cells.length) rows.add(SizedBox(height: rowGap));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }

  Widget _growCell(
    BuildContext context,
    String label,
    Widget value,
    Widget sub,
  ) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        border: Border.all(color: c.divider),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(fontSize: 11, letterSpacing: 0.4, color: c.text3),
          ),
          const SizedBox(height: 7),
          value,
          const SizedBox(height: 2),
          sub,
        ],
      ),
    );
  }

  Color _dclsColor(BuildContext context, num v) {
    final c = context.c;
    return v > 0 ? c.gain : (v < 0 ? c.decline : c.text);
  }

  // ---------- growth ----------
  Widget _growthCard(BuildContext context, Engine eng) {
    final c = context.c;
    final snaps = eng.state.snapshots;
    final cur = snaps.last;
    final cells = eng.growthCells();
    final span = Engine.monthsBetween(snaps.first.month, cur.month);
    double? cagr;
    if (span >= 12 && snaps.first.netWorth > 0) {
      cagr = (_pow(cur.netWorth / snaps.first.netWorth, 12 / span) - 1) * 100;
    }
    return _card(
      context,
      'Growth over periods',
      children: [
        _cellsGrid(
          context,
          cells
              .map(
                (cell) => _growCell(
                  context,
                  cell.label,
                  cell.ok
                      ? Text(
                          signFull(cell.abs),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        )
                      : Text(
                          '—',
                          style: TextStyle(fontSize: 13, color: c.text3),
                        ),
                  cell.ok
                      ? Text(
                          pctStr(cell.pct),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _dclsColor(context, cell.abs),
                          ),
                        )
                      : Text(
                          'not yet',
                          style: TextStyle(fontSize: 12.5, color: c.text3),
                        ),
                ),
              )
              .toList(),
          colsWide: 3,
          colsNarrow: 2,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.only(top: 14),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.divider)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Annualized growth (CAGR)',
                style: TextStyle(fontSize: 13.5, color: c.text2),
              ),
              Text(
                cagr == null ? 'Needs 12+ months' : pctStr(cagr),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: cagr == null ? c.text3 : _dclsColor(context, cagr),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bestWorstCard(BuildContext context, Engine eng) {
    final c = context.c;
    final snaps = eng.state.snapshots;
    var best = snaps.length > 1 ? snaps[1] : null;
    var worst = snaps.length > 1 ? snaps[1] : null;
    for (int i = 1; i < snaps.length; i++) {
      if (best == null || snaps[i].change > best.change) best = snaps[i];
      if (worst == null || snaps[i].change < worst.change) worst = snaps[i];
    }
    Widget row(String label, String month, String value, Color col) =>
        Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.divider)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12, color: c.text3)),
                  const SizedBox(height: 2),
                  Text(
                    month,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: col,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
    return _card(
      context,
      'Best & toughest months',
      children: [
        row(
          'Best month',
          best != null ? monthLabel(best.month) : '—',
          best != null ? signFull(best.change) : '',
          c.gain,
        ),
        row(
          'Toughest month',
          worst != null ? monthLabel(worst.month) : '—',
          worst != null ? signFull(worst.change) : '',
          worst != null && worst.change < 0 ? c.decline : c.text,
        ),
        const SizedBox(height: 8),
        Text(
          "Every record has quieter months — they're part of the picture, not a setback.",
          style: TextStyle(fontSize: 12.5, color: c.text3, height: 1.5),
        ),
      ],
    );
  }

  Widget _analyticsTrendCard(BuildContext context, Engine eng) {
    final c = context.c;
    final snaps = eng.state.snapshots;
    final nw = snaps.map((s) => s.netWorth).toList();
    final ma = Engine.movingAvg(nw, 3);
    final cur = snaps.last;
    final y12 = eng.snapAtOrBefore(snaps, Engine.shiftMonth(cur.month, -12));
    final roll = (y12 != null && y12.month != cur.month)
        ? cur.netWorth - y12.netWorth
        : null;
    return _card(
      context,
      'Net worth & 3-month average',
      children: [
        LineChart(
          series: nw,
          dashed: ma,
          color: c.accent,
          labels: snaps.map((s) => monthLabel(s.month)).toList(),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          spacing: 12,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _legendDot(c.accent),
                Text(
                  'Net worth',
                  style: TextStyle(fontSize: 13, color: c.text2),
                ),
                const SizedBox(width: 16),
                _legendDash(c.text3),
                Text(
                  '3-mo average',
                  style: TextStyle(fontSize: 13, color: c.text2),
                ),
              ],
            ),
            roll == null
                ? Text(
                    'Rolling 12-mo change · not enough history yet',
                    style: TextStyle(fontSize: 13, color: c.text3),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Rolling 12-mo change ',
                        style: TextStyle(fontSize: 13, color: c.text2),
                      ),
                      Text(
                        signFull(roll),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: _dclsColor(context, roll),
                        ),
                      ),
                    ],
                  ),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(Color col) => Padding(
    padding: const EdgeInsets.only(right: 5),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: col, shape: BoxShape.circle),
    ),
  );

  Widget _legendDash(Color col) => Padding(
    padding: const EdgeInsets.only(right: 5),
    child: SizedBox(
      width: 14,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: col, width: 2)),
        ),
        child: const SizedBox(height: 2, width: 14),
      ),
    ),
  );

  Widget _allocationDriftCard(BuildContext context, Engine eng) {
    final c = context.c;
    final snaps = eng.state.snapshots;
    final cur = snaps.last;
    final now = eng.reconstructAt(todayISO());
    if (now.assets <= 0) {
      return _cardEmpty(
        context,
        'Allocation drift',
        'Add assets to see how your mix shifts over time.',
      );
    }
    final y = eng.snapAtOrBefore(snaps, Engine.shiftMonth(cur.month, -12));
    final base = (y != null && y.month != cur.month) ? y : snaps.first;
    final then = eng.reconstructAt(eng.snapDate(base));
    final since = (y != null && y.month != cur.month)
        ? '12 months ago'
        : 'since ${monthLabel(snaps.first.month)}';
    final keys = {...now.cats.keys, ...then.cats.keys};
    var rows = keys.map((k) {
      final nS = now.assets != 0 ? (now.cats[k] ?? 0) / now.assets * 100 : 0.0;
      final tS = then.assets != 0
          ? (then.cats[k] ?? 0) / then.assets * 100
          : 0.0;
      return (label: CATS[k]?.label ?? k, nS: nS, tS: tS, d: nS - tS);
    }).toList();
    rows = rows.where((r) => r.nS >= 0.5 || r.tS >= 0.5).toList()
      ..sort((a, b) => b.nS.compareTo(a.nS));
    rows = rows.take(6).toList();
    return _card(
      context,
      'Allocation drift',
      trailing: Text(
        '$since → today',
        style: TextStyle(fontSize: 12, color: c.text3),
      ),
      children: rows.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Not enough history yet.',
                  style: TextStyle(color: c.text2),
                ),
              ),
            ]
          : rows
                .map(
                  (r) => Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.divider)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: c.text2),
                          ),
                        ),
                        Text(
                          '${r.tS.toStringAsFixed(0)}%',
                          style: TextStyle(fontSize: 13.5, color: c.text3),
                        ),
                        Text('  →  ', style: TextStyle(color: c.text3)),
                        Text(
                          '${r.nS.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(
                          width: 46,
                          child: Text(
                            '${r.d >= 0 ? '+' : '−'}${r.d.abs().toStringAsFixed(0)}',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: _dclsColor(context, r.d),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
    );
  }

  Widget _concentrationCard(BuildContext context, Engine eng) {
    final assets =
        eng.state.accounts
            .where((a) => a.type == 'asset' && a.currentValue > 0)
            .toList()
          ..sort((x, y) => y.currentValue.compareTo(x.currentValue));
    final total = assets.fold(0.0, (s, a) => s + a.currentValue);
    if (total <= 0) {
      return _cardEmpty(
        context,
        'Concentration',
        'Add some assets to see how concentrated your wealth is.',
      );
    }
    final largest = assets.first;
    final top3 = assets.take(3).fold(0.0, (s, a) => s + a.currentValue);
    final re = assets
        .where((a) => a.category == 'realestate')
        .fold(0.0, (s, a) => s + a.currentValue);
    final gold = assets
        .where((a) => a.category == 'gold')
        .fold(0.0, (s, a) => s + a.currentValue);
    final reGoldPct = (re + gold) / total * 100;
    return _card(
      context,
      'Concentration',
      children: [
        _kv(
          context,
          'Largest single holding',
          Text(
            '${largest.name} · ${(largest.currentValue / total * 100).round()}%',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        _kv(
          context,
          'Top 3 holdings',
          Text(
            '${(top3 / total * 100).round()}% of assets',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        _kv(
          context,
          'Property + gold',
          Text(
            '${reGoldPct.round()}% of assets',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          border: reGoldPct < 55,
        ),
        if (reGoldPct >= 55)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _obsItem(
              context,
              Observation(
                'note',
                'Most of your wealth is in property and gold — typical in India, but worth keeping an eye on for liquidity.',
              ),
            ),
          ),
      ],
    );
  }

  Widget _liquidityCard(BuildContext context, Engine eng) {
    final c = context.c;
    final t = eng.totals(eng.state.accounts);
    final liqNW = t.liquidNetWorth;
    final liqShare = t.netWorth != 0 ? liqNW / t.netWorth * 100 : 0.0;
    final snaps = eng.state.snapshots;
    final cur = snaps.last;
    final y = eng.snapAtOrBefore(snaps, Engine.shiftMonth(cur.month, -12));
    Widget trend;
    if (y != null && y.month != cur.month) {
      final r = eng.reconstructAt(eng.snapDate(y));
      final pShare = r.netWorth != 0
          ? (r.liquid - r.liab) / r.netWorth * 100
          : 0.0;
      final d = liqShare - pShare;
      trend = _kv(
        context,
        'vs 12 months ago',
        Text(
          '${d >= 0 ? '+' : '−'}${d.abs().toStringAsFixed(0)} pts',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: _dclsColor(context, d),
          ),
        ),
      );
    } else {
      trend = _kv(
        context,
        'vs 12 months ago',
        Text('Needs 12+ months', style: TextStyle(color: c.text3)),
      );
    }
    return _card(
      context,
      'Liquidity',
      children: [
        _kv(
          context,
          'Liquid net worth',
          Text(
            money(liqNW),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        _kv(
          context,
          'Liquid share of net worth',
          Text(
            '${liqShare.round()}%',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        trend,
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 10,
            color: c.surface2,
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (liqShare.clamp(0, 100)) / 100,
              child: Container(color: c.gain),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Liquid excludes property, vehicles and anything marked illiquid.',
          style: TextStyle(fontSize: 12.5, color: c.text3, height: 1.5),
        ),
      ],
    );
  }

  Widget _debtCard(BuildContext context, Engine eng) {
    final c = context.c;
    final t = eng.totals(eng.state.accounts);
    if (t.totalLiabilities <= 0) {
      return _cardEmpty(
        context,
        'Debt',
        'No liabilities recorded — nothing owed. A calm place to be.',
      );
    }
    final ratio = t.totalAssets != 0
        ? t.totalLiabilities / t.totalAssets * 100
        : 0.0;
    final snaps = eng.state.snapshots;
    final cur = snaps.last;
    final y = eng.snapAtOrBefore(snaps, Engine.shiftMonth(cur.month, -12));
    final children = <Widget>[
      _kv(
        context,
        'Total liabilities',
        Text(
          money(t.totalLiabilities),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      _kv(
        context,
        'Debt-to-asset ratio',
        Text(
          '${ratio.toStringAsFixed(0)}%',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ];
    if (y != null && y.month != cur.month) {
      final pr = y.totalAssets != 0
          ? y.totalLiabilities / y.totalAssets * 100
          : 0.0;
      final d = ratio - pr;
      children.add(
        _kv(
          context,
          'Debt-to-asset vs 12 mo ago',
          Text(
            '${d >= 0 ? '+' : '−'}${d.abs().toStringAsFixed(0)} pts',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: d <= 0 ? c.gain : c.decline,
            ),
          ),
        ),
      );
    }
    children.add(
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Sparkline(
          vals: snaps.map((s) => s.totalLiabilities).toList(),
          color: c.decline,
        ),
      ),
    );
    return _card(context, 'Debt', children: children);
  }

  Widget _leaderboardCard(BuildContext context, Report rep) {
    final c = context.c;
    final grew = rep.movers.where((m) => m.delta > 0).take(3).toList();
    final shr =
        (rep.movers.where((m) => m.delta < 0).toList()
              ..sort((a, b) => a.delta.compareTo(b.delta)))
            .take(3)
            .toList();
    Widget row(Mover m) => Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              m.label,
              style: TextStyle(fontSize: 14, color: c.text2),
            ),
          ),
          Text(
            signFull(m.delta),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: _dclsColor(context, m.delta),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            ' (${pctStr(m.pct)})',
            style: TextStyle(fontSize: 13, color: c.text3),
          ),
        ],
      ),
    );
    return _card(
      context,
      'Category leaderboard',
      trailing: Text(
        rep.pLabel,
        style: TextStyle(fontSize: 12, color: c.text3),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2, top: 6),
          child: Text(
            'GREW MOST',
            style: TextStyle(
              fontSize: 12.5,
              letterSpacing: 0.5,
              fontWeight: FontWeight.w600,
              color: c.text3,
            ),
          ),
        ),
        if (grew.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'No gains this period.',
              style: TextStyle(color: c.text2),
            ),
          )
        else
          ...grew.map(row),
        Padding(
          padding: const EdgeInsets.only(bottom: 2, top: 14),
          child: Text(
            'EASED MOST',
            style: TextStyle(
              fontSize: 12.5,
              letterSpacing: 0.5,
              fontWeight: FontWeight.w600,
              color: c.text3,
            ),
          ),
        ),
        if (shr.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Nothing eased this period.',
              style: TextStyle(color: c.text2),
            ),
          )
        else
          ...shr.map(row),
      ],
    );
  }

  Widget _milestonesCard(BuildContext context, Engine eng) {
    final c = context.c;
    final hits = eng.milestoneHits();
    final curNW = eng.state.snapshots.last.netWorth;
    double? next;
    for (final m in MILESTONES) {
      if (m > curNW) {
        next = m;
        break;
      }
    }
    return _card(
      context,
      'Milestones',
      children: [
        if (hits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              "No thresholds crossed yet — they'll appear here as you grow.",
              style: TextStyle(color: c.text2),
            ),
          )
        else
          ...hits.map(
            (h) => _kv(
              context,
              'Crossed ${mileLabel(h.value)}',
              Text(
                monthLabel(h.month),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        if (next != null)
          _kv(
            context,
            'Next',
            Text(
              '${mileLabel(next)} · ${fmt(next - curNW)} to go',
              style: TextStyle(fontWeight: FontWeight.w600, color: c.text3),
            ),
            border: false,
          ),
      ],
    );
  }

  // ---------- spending ----------
  Widget _spendOverviewCard(BuildContext context, Engine eng, Report rep) {
    final c = context.c;
    final cells = eng.spendWindowCells();
    return _card(
      context,
      'Total spend by window',
      children: [
        _cellsGrid(
          context,
          cells
              .map(
                (cell) => _growCell(
                  context,
                  cell.label,
                  cell.v > 0
                      ? Text(
                          money(cell.v),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        )
                      : Text(
                          '—',
                          style: TextStyle(fontSize: 16, color: c.text3),
                        ),
                  const SizedBox.shrink(),
                ),
              )
              .toList(),
          colsWide: 3,
          colsNarrow: 2,
        ),
        if (rep.spend > 0) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.divider)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${rep.period == 'monthly' ? 'This month' : 'This period'} vs previous',
                  style: TextStyle(fontSize: 13.5, color: c.text2),
                ),
                Text(
                  rep.prevSpend != 0 ? pctStr(rep.spendPct) : 'No prior period',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: rep.prevSpend != 0
                        ? (rep.spend <= rep.prevSpend ? c.gain : c.decline)
                        : c.text3,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          "A record, not a budget — there's no target to hit here.",
          style: TextStyle(fontSize: 12.5, color: c.text3),
        ),
      ],
    );
  }

  Widget _spendCategoryCard(BuildContext context, Engine eng, Report rep) {
    final c = context.c;
    final fromMk = rep.fromMk;
    final cur = eng.state.snapshots.last.month;
    final win = eng.state.transactions
        .where(
          (t) =>
              t.date.substring(0, 7).compareTo(fromMk) >= 0 &&
              t.date.substring(0, 7).compareTo(cur) <= 0,
        )
        .toList();
    final map = Engine.spendByCat(win);
    var arr =
        map.entries
            .map(
              (e) => (
                k: e.key,
                v: e.value,
                label: txCatLabel(e.key),
                color: txCatColor(e.key),
              ),
            )
            .toList()
          ..sort((a, b) => b.v.compareTo(a.v));
    if (arr.isEmpty) {
      return _cardEmpty(
        context,
        'Where it went',
        'No spending logged for this period yet.',
      );
    }
    final total = arr.fold(0.0, (s, x) => s + x.v);
    var top = arr.take(6).toList();
    final restV = arr.skip(6).fold(0.0, (s, x) => s + x.v);
    final bars = <Widget>[];
    for (final x in top) {
      bars.add(
        BarRow(
          label: x.label,
          value: x.v,
          max: total,
          color: x.color,
          display: money(x.v),
          margin: const EdgeInsets.symmetric(vertical: 11),
        ),
      );
    }
    if (restV > 0) {
      bars.add(
        BarRow(
          label: 'Other',
          value: restV,
          max: total,
          color: const Color(0xFF9AA0A6),
          display: money(restV),
          margin: const EdgeInsets.symmetric(vertical: 11),
        ),
      );
    }
    final people = eng.topPeople(win, 'expense', 3);
    return _card(
      context,
      'Where it went · ${rep.pLabel}',
      children: [
        ...bars,
        if (people.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.divider)),
            ),
            child: Text(
              'Top counterparties',
              style: TextStyle(fontSize: 12.5, color: c.text3),
            ),
          ),
          ...people.map(
            (p) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(p.name, style: TextStyle(color: c.text2)),
                  Text(
                    money(p.v),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _cashflowCard(BuildContext context, Engine eng) {
    final c = context.c;
    final snaps = eng.state.snapshots;
    final months = snaps.map((s) => s.month).toList();
    final inc = months
        .map((mk) => Engine.sumKind(eng.txForMonth(mk), 'income'))
        .toList();
    final spd = months
        .map((mk) => Engine.sumKind(eng.txForMonth(mk), 'expense'))
        .toList();
    final net = List.generate(months.length, (i) => inc[i] - spd[i]);
    if (inc.every((v) => v == 0) && spd.every((v) => v == 0)) {
      return _cardEmpty(
        context,
        'Income vs spending',
        'Log income and expenses to see your monthly cash flow.',
      );
    }
    final lastNet = net.last;
    return _card(
      context,
      'Income vs spending · net',
      children: [
        CashflowChart(
          net: net,
          labels: months.map((m) => monthLabel(m)).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Latest month net',
              style: TextStyle(fontSize: 13.5, color: c.text2),
            ),
            Text(
              signFull(lastNet),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _dclsColor(context, lastNet),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _lendBorrowCard(BuildContext context, Engine eng) {
    final c = context.c;
    final recv = eng.derivedReceivable(), pay = eng.derivedPayable();
    final lentPpl = eng
        .peopleLedger()
        .where((p) => p.lent > 0)
        .take(3)
        .toList();
    final owePpl = eng
        .peopleLedger()
        .where((p) => p.borrowed > 0)
        .take(3)
        .toList();
    if (recv <= 0 && pay <= 0 && eng.state.loans.isEmpty) {
      return _cardEmpty(
        context,
        'Receivables & payables',
        'Record a loan to see who owes you and whom you owe.',
      );
    }
    final children = <Widget>[
      _kv(
        context,
        'Owed to you (receivable)',
        Text(
          money(recv),
          style: TextStyle(fontWeight: FontWeight.bold, color: c.gain),
        ),
      ),
      _kv(
        context,
        'You owe (payable)',
        Text(money(pay), style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      _kv(
        context,
        'Net position',
        Text(
          signFull(recv - pay),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: _dclsColor(context, recv - pay),
          ),
        ),
      ),
    ];
    if (lentPpl.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
          child: Text(
            'Who owes you most',
            style: TextStyle(fontSize: 12.5, color: c.text3),
          ),
        ),
      );
      for (final p in lentPpl) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(p.name, style: TextStyle(color: c.text2)),
                Text(
                  money(p.lent),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        );
      }
    }
    if (owePpl.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
          child: Text(
            'Whom you owe most',
            style: TextStyle(fontSize: 12.5, color: c.text3),
          ),
        ),
      );
      for (final p in owePpl) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(p.name, style: TextStyle(color: c.text2)),
                Text(
                  money(p.borrowed),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        );
      }
    }
    return _card(context, 'Outstanding', children: children);
  }

  Widget _settleCard(BuildContext context, Engine eng) {
    final c = context.c;
    final loans = eng.state.loans;
    if (loans.isEmpty) {
      return _cardEmpty(
        context,
        'Settled vs outstanding',
        'Nothing in your udhaar book yet.',
      );
    }
    final open = loans.where((l) => loanOutstandingAt(l) > 0).length;
    final settled = loans.where((l) => loanOutstandingAt(l) <= 0).length;
    final durs = loans
        .where((l) => loanOutstandingAt(l) <= 0 && l.settledDate != null)
        .map(
          (l) =>
              (DateTime.parse(
                l.settledDate!,
              ).difference(DateTime.parse(l.date)).inMilliseconds ~/
              86400000),
        )
        .map((d) => d < 0 ? 0 : d)
        .toList();
    final avg = durs.isNotEmpty
        ? (durs.fold(0, (a, b) => a + b) / durs.length).round()
        : null;
    final total = open + settled;
    return _card(
      context,
      'Settled vs outstanding',
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 14,
            color: c.surface2,
            margin: const EdgeInsets.only(bottom: 8),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: total > 0 ? settled / total : 0,
              child: Container(color: c.gain),
            ),
          ),
        ),
        _kv(
          context,
          'Settled',
          Text(
            '$settled of $total',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        _kv(
          context,
          'Still open',
          Text('$open', style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        _kv(
          context,
          'Average time to settle',
          avg == null
              ? Text('Not enough data', style: TextStyle(color: c.text3))
              : Text(
                  '$avg days',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
        ),
        const SizedBox(height: 10),
        Text(
          'Settling takes the time it takes — no clock to beat.',
          style: TextStyle(fontSize: 12.5, color: c.text3),
        ),
      ],
    );
  }

  Widget _snapshotTable(BuildContext context, WidgetRef ref, Engine eng) {
    final c = context.c;
    final snaps = eng.state.snapshots.reversed.toList();
    TextStyle th = TextStyle(
      fontSize: 11.5,
      letterSpacing: 0.4,
      fontWeight: FontWeight.w600,
      color: c.text3,
    );
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            'Snapshot history',
            trailing: AppButton(
              label: 'Export CSV',
              variant: BtnVariant.ghost,
              onTap: () async {
                await exportCSV(eng.state, eng);
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: math.min(
                  MediaQuery.of(context).size.width - 80,
                  90.0 + 4 * 110 + 120,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.divider)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 90, child: Text('MONTH', style: th)),
                        _thCell('ASSETS', th),
                        _thCell('LIABILITIES', th),
                        _thCell('NET WORTH', th),
                        _thCell('CHANGE', th),
                        SizedBox(width: 120, child: Text('NOTE', style: th)),
                      ],
                    ),
                  ),
                  ...snaps.map((s) {
                    final dir = s.change > 0
                        ? 'up'
                        : (s.change < 0 ? 'down' : '');
                    final chTxt = s.change == 0
                        ? '—'
                        : '${s.change > 0 ? '▲' : '▼'} ${money(s.change.abs())}';
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.divider)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: Text(
                              monthLabel(s.month),
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          _tdCell(money(s.totalAssets), null),
                          _tdCell(money(s.totalLiabilities), null),
                          _tdCell(money(s.netWorth), null, bold: true),
                          _tdCell(
                            chTxt,
                            dir == 'up'
                                ? c.gain
                                : (dir == 'down' ? c.decline : c.text),
                          ),
                          SizedBox(
                            width: 120,
                            child: Tooltip(
                              message: s.note.isEmpty ? 'No note' : s.note,
                              child: Text(
                                s.note,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: c.text2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _thCell(String t, TextStyle style) => SizedBox(
    width: 110,
    child: Text(t, style: style, textAlign: TextAlign.right),
  );

  Widget _tdCell(String t, Color? col, {bool bold = false}) => SizedBox(
    width: 110,
    child: Text(
      t,
      textAlign: TextAlign.right,
      style: TextStyle(
        fontSize: 14,
        color: col,
        fontWeight: bold ? FontWeight.bold : FontWeight.normal,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );

  double _pow(double base, double exp) =>
      base <= 0 ? 0 : math.pow(base, exp).toDouble();
}
