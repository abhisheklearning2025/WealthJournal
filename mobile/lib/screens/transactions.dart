import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../models/cats.dart';
import '../models/models.dart';
import '../services/engine.dart';
import '../services/formatters.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/modals.dart';
import '../widgets/toast.dart';
import 'shell.dart';

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appControllerProvider);
    final eng = ref.read(appControllerProvider.notifier).engine;
    final st = eng.state;
    final sub = ref.watch(txSubProvider);
    final hasAny = st.transactions.isNotEmpty || st.loans.isNotEmpty;

    final header = <Widget>[
      const ViewTitle(
        'Transactions',
        sub:
            "A calm log of money in, money out, and what's lent or borrowed — informational, never a budget.",
      ),
      Row(
        children: [
          AppButton(
            label: 'Quick add',
            icon: const Icon(Icons.add),
            variant: BtnVariant.primary,
            onTap: () => openTxModal(context, ref, 'expense'),
          ),
          const Spacer(),
          Segmented(
            options: const [
              (value: 'log', label: 'Log'),
              (value: 'people', label: 'Lent & Borrowed'),
            ],
            selected: sub,
            onChanged: (v) => ref.read(txSubProvider.notifier).state = v,
          ),
        ],
      ),
      const SizedBox(height: 16),
    ];

    if (!hasAny) {
      return PageBody(
        children: [
          ...header,
          EmptyState(
            title: 'Log a transaction to see your spending trends',
            body:
                'Add your first expense, income, or a loan to a friend. It stays a quiet record — no budgets, no limits.',
            cta: 'Quick add',
            onCta: () => openTxModal(context, ref, 'expense'),
          ),
        ],
      );
    }

    if (sub == 'people') {
      return PageBody(children: [...header, ..._peopleView(context, ref, eng)]);
    }
    return _LogView(header: header);
  }

  List<Widget> _peopleView(BuildContext context, WidgetRef ref, Engine eng) {
    final c = context.c;
    final people = eng.peopleLedger();
    final recv = eng.derivedReceivable(), pay = eng.derivedPayable();
    final openLent = eng
        .loansBy('lent')
        .where((l) => loanOutstandingAt(l) > 0)
        .length;
    final openBorr = eng
        .loansBy('borrowed')
        .where((l) => loanOutstandingAt(l) > 0)
        .length;

    final out = <Widget>[
      Grid2(
        left: _tile(
          context,
          'Owed to you',
          money(recv),
          c.gain,
          '$openLent open · receivable',
        ),
        right: _tile(
          context,
          'You owe',
          money(pay),
          c.text,
          '$openBorr open · payable',
        ),
      ),
    ];
    if (people.isEmpty) {
      out.add(const SizedBox(height: 6));
      out.add(
        EmptyState(
          icon: Icons.handshake_outlined,
          title: "No one's in your udhaar book yet",
          body:
              "Record money you've lent or borrowed and it'll appear here, person by person.",
          cta: 'Record a loan',
          onCta: () => openTxModal(context, ref, 'lent'),
        ),
      );
      return out;
    }
    out.add(const SizedBox(height: 16));
    out.add(
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          AppButton(
            label: 'Lent to someone',
            icon: const Icon(Icons.add),
            onTap: () => openTxModal(context, ref, 'lent'),
          ),
          AppButton(
            label: 'Borrowed from someone',
            icon: const Icon(Icons.add),
            onTap: () => openTxModal(context, ref, 'borrowed'),
          ),
        ],
      ),
    );
    out.add(const SizedBox(height: 4));
    for (final p in people) {
      out.add(_personCard(context, ref, eng, p));
    }
    return out;
  }

  Widget _tile(
    BuildContext context,
    String label,
    String val,
    Color col,
    String sub,
  ) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: c.text2)),
          const SizedBox(height: 6),
          Text(
            val,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: col,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(sub, style: TextStyle(fontSize: 12, color: c.text3)),
        ],
      ),
    );
  }

  Widget _personCard(
    BuildContext context,
    WidgetRef ref,
    Engine eng,
    Person p,
  ) {
    final c = context.c;
    final open = p.loans.where((l) => loanOutstandingAt(l) > 0).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final settled = p.loans.where((l) => loanOutstandingAt(l) <= 0).toList()
      ..sort((a, b) => (b.settledDate ?? '').compareTo(a.settledDate ?? ''));
    String netLabel;
    Color netCol;
    if (p.net.abs() < 1) {
      netLabel = 'Settled up';
      netCol = c.text2;
    } else if (p.net > 0) {
      netLabel = 'owes you ${money(p.net)}';
      netCol = c.gain;
    } else {
      netLabel = 'you owe ${money(p.net.abs())}';
      netCol = c.decline;
    }

    final items = <Widget>[];
    for (final l in open) {
      final out = loanOutstandingAt(l);
      final repaid = loanRepaidTotal(l);
      items.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l.direction == 'lent' ? 'You lent' : 'You borrowed'} ${money(l.amount)}${l.reason.isNotEmpty ? ' · ${l.reason}' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fmtDate(l.date)}${repaid > 0 ? ' · ${money(repaid)} repaid${l.status == 'partial' ? ' (partial)' : ''}' : ''} · ${money(out)} open',
                      style: TextStyle(fontSize: 12.5, color: c.text3),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    onPressed: () =>
                        openTxModal(context, ref, 'repayment', loanId: l.id),
                    child: Text(
                      'Record repayment',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.accent,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await showConfirm(
                        context,
                        'Mark this ${l.direction == 'lent' ? 'loan' : 'borrowing'} with ${p.name} as fully settled? This records the remaining ${money(loanOutstandingAt(l))} as repaid.',
                      );
                      if (!ok) return;
                      ref.read(appControllerProvider.notifier).settleLoan(l.id);
                      if (context.mounted) showToast(context, 'Settled up');
                    },
                    child: Text(
                      'Settle',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.gain,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    if (items.isEmpty) {
      items.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            'All settled — nothing open.',
            style: TextStyle(fontSize: 12.5, color: c.text3),
          ),
        ),
      );
    }
    Widget? settledLine;
    if (settled.isNotEmpty) {
      settledLine = Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Text(
          '${settled.length} settled ${settled.length == 1 ? 'item' : 'items'}${settled.first.settledDate != null ? ' · last on ${fmtDate(settled.first.settledDate!)}' : ''}',
          style: TextStyle(fontSize: 12.5, color: c.text3),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      (p.name.isEmpty ? '?' : p.name[0]).toUpperCase(),
                      style: TextStyle(
                        color: c.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          netLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: netCol,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ...items,
            ?settledLine,
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

class _LogView extends ConsumerStatefulWidget {
  final List<Widget> header;
  const _LogView({required this.header});
  @override
  ConsumerState<_LogView> createState() => _LogViewState();
}

class _LogViewState extends ConsumerState<_LogView> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(txFilterProvider).q);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appControllerProvider);
    final c = context.c;
    final eng = ref.read(appControllerProvider.notifier).engine;
    final st = eng.state;
    final f = ref.watch(txFilterProvider);
    final people = {
      for (final t in st.transactions)
        if (t.counterparty.isNotEmpty) t.counterparty,
    }.toList()..sort();
    final customCats = {
      for (final t in st.transactions)
        if (!TXCAT.containsKey(t.category)) t.category,
    }.toList()..sort();

    final list = eng.filteredTx(f);
    final spent = Engine.sumKind(list, 'expense');
    final recv = Engine.sumKind(list, 'income');

    final children = <Widget>[
      ...widget.header,
      // filter card
      AppCard(
        tight: true,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 220,
              child: TextField(
                controller: _search,
                onChanged: (v) => ref.read(txFilterProvider.notifier).state = f
                    .copyWith(q: v),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 18, color: c.text3),
                  hintText: 'Search reason, person, category…',
                  hintStyle: TextStyle(color: c.text3, fontSize: 14),
                  filled: true,
                  fillColor: c.bg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.divider2),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.divider2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: c.accent),
                  ),
                ),
              ),
            ),
            _filterDropdown(
              context,
              f.kind,
              [
                ('all', 'All types'),
                ('expense', 'Spent'),
                ('income', 'Received'),
              ],
              (v) => ref.read(txFilterProvider.notifier).state = f.copyWith(
                kind: v,
              ),
            ),
            _filterDropdown(
              context,
              f.cat,
              [
                ('all', 'All categories'),
                ...TXCAT.keys.map((k) => (k, txCatLabel(k))),
                ...customCats.map((k) => (k, txCatLabel(k))),
              ],
              (v) => ref.read(txFilterProvider.notifier).state = f.copyWith(
                cat: v,
              ),
            ),
            _filterDropdown(
              context,
              f.person,
              [('all', 'Anyone'), ...people.map((p) => (p, p))],
              (v) => ref.read(txFilterProvider.notifier).state = f.copyWith(
                person: v,
              ),
            ),
            _dateField(
              context,
              'From',
              f.from,
              (v) => ref.read(txFilterProvider.notifier).state = f.copyWith(
                from: v,
              ),
            ),
            _dateField(
              context,
              'To',
              f.to,
              (v) =>
                  ref.read(txFilterProvider.notifier).state = f.copyWith(to: v),
            ),
            if (f.active)
              AppButton(
                label: 'Clear',
                variant: BtnVariant.ghost,
                onTap: () {
                  _search.clear();
                  ref.read(txFilterProvider.notifier).state = const TxFilter();
                },
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      // run totals
      _runTotals(context, recv, spent, list.length),
    ];

    if (list.isEmpty) {
      children.add(
        AppCard(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Text(
                'No transactions match these filters.',
                style: TextStyle(color: c.text2),
              ),
            ),
          ),
        ),
      );
    } else {
      // group by month desc
      final groups = <String, List<Tx>>{};
      for (final t in list) {
        groups.putIfAbsent(t.date.substring(0, 7), () => []).add(t);
      }
      final months = groups.keys.toList()..sort((a, b) => b.compareTo(a));
      for (final mk in months) {
        final g = groups[mk]!;
        final mSpent = Engine.sumKind(g, 'expense');
        final mRecv = Engine.sumKind(g, 'income');
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  monthLabel(mk).toUpperCase(),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: c.text3,
                  ),
                ),
                RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 12.5, color: c.text2),
                    children: [
                      TextSpan(
                        text: '+${money(mRecv)} · ',
                        style: TextStyle(color: c.gain),
                      ),
                      TextSpan(text: '−${money(mSpent)}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        children.add(
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [for (final t in g) _txRow(context, ref, eng, t)],
            ),
          ),
        );
      }
    }

    return PageBody(children: children);
  }

  Widget _runTotals(BuildContext context, double recv, double spent, int n) {
    final c = context.c;
    Widget cell(String label, String val, Color? col) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(fontSize: 11.5, letterSpacing: 0.5, color: c.text3),
        ),
        Text(
          val,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: col,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
      child: Wrap(
        spacing: 22,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          cell('Received', money(recv), c.gain),
          cell('Spent', money(spent), null),
          cell(
            'Net',
            signFull(recv - spent),
            recv - spent > 0 ? c.gain : (recv - spent < 0 ? c.decline : null),
          ),
          cell(n == 1 ? '1 entry' : '$n entries', '', c.text3),
        ],
      ),
    );
  }

  Widget _filterDropdown(
    BuildContext context,
    String value,
    List<(String, String)> items,
    ValueChanged<String> onChanged,
  ) {
    final c = context.c;
    return Container(
      constraints: const BoxConstraints(maxWidth: 170),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.divider2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.any((it) => it.$1 == value) ? value : items.first.$1,
          isDense: true,
          dropdownColor: c.surface,
          style: TextStyle(fontSize: 13.5, color: c.text),
          items: items
              .map(
                (it) => DropdownMenuItem(
                  value: it.$1,
                  child: Text(it.$2, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (v) => onChanged(v ?? 'all'),
        ),
      ),
    );
  }

  Widget _dateField(
    BuildContext context,
    String label,
    String value,
    ValueChanged<String> onChanged,
  ) {
    final c = context.c;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final initial = value.isNotEmpty
            ? (DateTime.tryParse(value) ?? DateTime.now())
            : DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          onChanged(
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}',
          );
        }
      },
      child: Semantics(
        label: '$label date filter',
        button: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: 108, minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.divider2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_today_outlined, size: 14, color: c.text3),
              const SizedBox(width: 6),
              Text(
                value.isNotEmpty ? fmtDate(value) : label,
                style: TextStyle(
                  fontSize: 13.5,
                  color: value.isNotEmpty ? c.text : c.text3,
                ),
              ),
              if (value.isNotEmpty) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => onChanged(''),
                  child: Tooltip(
                    message: 'Clear $label date',
                    child: Icon(Icons.close, size: 14, color: c.text3),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _txRow(BuildContext context, WidgetRef ref, Engine eng, Tx t) {
    final c = context.c;
    final col = txCatColor(t.category);
    final exp = t.kind == 'expense';
    final sub = [
      txCatLabel(t.category),
      if (t.counterparty.isNotEmpty) t.counterparty,
      if (t.account.isNotEmpty) eng.accName(t.account),
    ].where((s) => s.isNotEmpty).join(' · ');
    return InkWell(
      onTap: () => openTxModal(context, ref, t.kind, editing: t),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.divider)),
        ),
        child: Row(
          children: [
            CatDot(col, size: 30, inner: 9),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.description.isNotEmpty
                        ? t.description
                        : txCatLabel(t.category),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${fmtDate(t.date)} · $sub',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: c.text3),
                  ),
                ],
              ),
            ),
            Text(
              '${exp ? '−' : '+'}${money(t.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: exp ? c.text : c.gain,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Tooltip(
              message: 'Delete transaction',
              child: IconButton(
                onPressed: () async {
                  final ok = await showConfirm(
                    context,
                    'Delete this transaction? This can\'t be undone.',
                  );
                  if (!ok) return;
                  ref.read(appControllerProvider.notifier).deleteTx(t.id);
                  if (context.mounted) {
                    showToast(context, 'Transaction removed');
                  }
                },
                icon: Icon(Icons.delete_outline, size: 16, color: c.text3),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
