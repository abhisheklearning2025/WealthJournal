import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../models/cats.dart';
import '../models/models.dart';
import '../services/formatters.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/modals.dart';
import '../widgets/toast.dart';
import 'shell.dart';

class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({super.key});
  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen> {
  final Map<String, TextEditingController> _ctls = {};
  final Map<String, FocusNode> _nodes = {};
  final Map<String, double> _values = {};
  final TextEditingController _noteCtl = TextEditingController();
  List<Account> _ordered = [];

  @override
  void initState() {
    super.initState();
    final st = ref.read(appControllerProvider.notifier).appState;
    final draft = ref.read(checkinDraftProvider);
    _ordered = [...st.accounts]
      ..sort((a, b) => a.type == b.type ? 0 : (a.type == 'asset' ? -1 : 1));
    for (final a in _ordered) {
      final v = draft.values[a.id] ?? a.currentValue;
      _ctls[a.id] = TextEditingController(text: v.toStringAsFixed(0));
      _nodes[a.id] = FocusNode();
      _values[a.id] = v;
    }
    _noteCtl.text = draft.note;
  }

  void _saveDraft() {
    ref.read(checkinDraftProvider.notifier).state = CheckinDraft(
      values: Map.of(_values),
      note: _noteCtl.text,
    );
  }

  @override
  void dispose() {
    for (final c in _ctls.values) {
      c.dispose();
    }
    for (final n in _nodes.values) {
      n.dispose();
    }
    _noteCtl.dispose();
    super.dispose();
  }

  void _save() {
    final vals = <String, String>{};
    _ctls.forEach((k, v) => vals[k] = v.text);
    ref.read(appControllerProvider.notifier).saveCheckin(vals, _noteCtl.text);
    ref.read(checkinDraftProvider.notifier).state = const CheckinDraft();
    showToast(context, 'Check-in saved · snapshot added');
    ref.read(viewProvider.notifier).state = 'dashboard';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appControllerProvider);
    final eng = ref.read(appControllerProvider.notifier).engine;
    final st = eng.state;
    final c = context.c;

    if (st.accounts.isEmpty) {
      return PageBody(
        children: [
          const ViewTitle('Monthly check-in'),
          EmptyState(
            title: 'Nothing to check in yet',
            body:
                'Add a few accounts first, then come back for your 5-minute monthly update.',
            cta: 'Add account',
            onCta: () => openAccountModal(context, ref),
          ),
        ],
      );
    }

    // projected total
    double a = 0, l = 0;
    for (final acc in st.accounts) {
      final v = _values[acc.id] ?? acc.currentValue;
      if (acc.type == 'asset') {
        a += v;
      } else {
        l += v;
      }
    }
    a += eng.derivedReceivable();
    l += eng.derivedPayable();
    final projected = a - l;
    final prevNW = eng.totals(st.accounts).netWorth;
    final ch = projected - prevNW;

    final narrow = MediaQuery.of(context).size.width < 640;

    final rows = <Widget>[];
    String? curType;
    for (final acc in _ordered) {
      if (acc.type != curType) {
        curType = acc.type;
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Text(
              acc.type == 'asset' ? 'ASSETS' : 'LIABILITIES',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: c.text2,
              ),
            ),
          ),
        );
      }
      rows.add(_ciRow(context, acc));
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              narrow ? 16 : 20,
              0,
              narrow ? 16 : 20,
              20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: kMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const ViewTitle(
                      'Monthly check-in',
                      sub:
                          'Update each balance — tab through, press Enter to advance. Takes about five minutes.',
                    ),
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(children: rows),
                    ),
                    const SizedBox(height: 18),
                    LabeledField(
                      label: 'What changed this month? (optional)',
                      child: TextField(
                        controller: _noteCtl,
                        maxLength: 140,
                        onChanged: (_) => _saveDraft(),
                        decoration: inputDeco(
                          context,
                          hint:
                              'e.g. Diwali bonus, paid extra on the home loan…',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _footer(context, projected, ch),
      ],
    );
  }

  Widget _ciRow(BuildContext context, Account acc) {
    final c = context.c;
    final cat = CATS[acc.category]!;
    final v = _values[acc.id] ?? acc.currentValue;
    final d = v - acc.currentValue;
    final narrow = MediaQuery.of(context).size.width < 560;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          CatDot(
            cat.color,
            size: 26,
            inner: 9,
            radius: BorderRadius.circular(8),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  acc.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  cat.label,
                  style: TextStyle(fontSize: 12.5, color: c.text3),
                ),
              ],
            ),
          ),
          if (!narrow) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('was', style: TextStyle(fontSize: 12, color: c.text3)),
                Text(
                  money(acc.currentValue),
                  style: TextStyle(
                    fontSize: 12,
                    color: c.text3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
          ],
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: narrow ? 130 : 160,
                child: TextField(
                  controller: _ctls[acc.id],
                  focusNode: _nodes[acc.id],
                  textAlign: TextAlign.right,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
                  ],
                  textInputAction: TextInputAction.next,
                  onChanged: (t) => setState(() {
                    _values[acc.id] = parseNum(t);
                    _saveDraft();
                  }),
                  onSubmitted: (_) {
                    final idx = _ordered.indexOf(acc);
                    if (idx + 1 < _ordered.length) {
                      _nodes[_ordered[idx + 1].id]?.requestFocus();
                    } else {
                      _nodes[acc.id]?.unfocus();
                    }
                  },
                  onTap: () => _ctls[acc.id]!.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _ctls[acc.id]!.text.length,
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: c.bg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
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
              if (d.abs() >= 1)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    '${d > 0 ? '+' : '−'}${money(d.abs())}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: (d > 0) != (acc.type == 'liability')
                          ? c.gain
                          : c.decline,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, double projected, double ch) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.divider)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        18,
        22,
        18 + MediaQuery.of(context).padding.bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kMaxWidth),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 12,
            spacing: 18,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Projected net worth',
                    style: TextStyle(fontSize: 12.5, color: c.text2),
                  ),
                  Text(
                    money(projected),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (ch.abs() < 1)
                const StatChip(dir: 'flat', label: 'No change')
              else
                StatChip(dir: ch > 0 ? 'up' : 'down', label: money(ch.abs())),
              AppButton(
                label: 'Save check-in',
                icon: const Icon(Icons.check),
                variant: BtnVariant.primary,
                large: true,
                onTap: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
