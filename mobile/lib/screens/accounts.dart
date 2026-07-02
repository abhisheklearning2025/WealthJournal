import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appControllerProvider);
    final eng = ref.read(appControllerProvider.notifier).engine;
    final st = eng.state;

    if (st.accounts.isEmpty) {
      return PageBody(
        children: [
          const ViewTitle(
            'Accounts',
            sub: 'What you own and owe — updated by hand, at your pace.',
          ),
          EmptyState(
            title: 'Add your first account',
            body:
                'Start with a savings account or a loan. You can add the rest later.',
            cta: 'Add account',
            onCta: () => openAccountModal(context, ref),
          ),
        ],
      );
    }

    final children = <Widget>[
      const ViewTitle(
        'Accounts',
        sub: 'What you own and owe — updated by hand, at your pace.',
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: AppButton(
          label: 'Add account',
          icon: const Icon(Icons.add),
          variant: BtnVariant.primary,
          onTap: () => openAccountModal(context, ref),
        ),
      ),
    ];
    children.addAll(_groups(context, ref, eng, 'asset'));
    children.addAll(_groups(context, ref, eng, 'liability'));

    return PageBody(children: children);
  }

  List<Widget> _groups(
    BuildContext context,
    WidgetRef ref,
    Engine eng,
    String type,
  ) {
    final c = context.c;
    final st = eng.state;
    final cats = type == 'asset' ? ASSET_CATS : LIAB_CATS;
    final present = cats
        .where((cat) => st.accounts.any((a) => a.category == cat))
        .toList();
    final derivedAmt = type == 'asset'
        ? eng.derivedReceivable()
        : eng.derivedPayable();
    final derivedCat = type == 'asset' ? 'receivable' : 'payable';
    if (present.isEmpty && derivedAmt <= 0) return [];

    final out = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 26, 4, 9),
        child: Text(
          type == 'asset' ? 'ASSETS' : 'LIABILITIES',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: c.text2,
          ),
        ),
      ),
    ];
    for (final cat in present) {
      out.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CATS[cat]!.color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: CATS[cat]!.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                CATS[cat]!.label.toUpperCase(),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: c.text3,
                ),
              ),
            ],
          ),
        ),
      );
      for (final a in st.accounts.where((a) => a.category == cat)) {
        out.add(_AcctRow(account: a));
      }
    }
    if (derivedAmt > 0) {
      final n = st.loans
          .where(
            (l) =>
                (derivedCat == 'receivable'
                    ? l.direction == 'lent'
                    : l.direction == 'borrowed') &&
                loanOutstandingAt(l) > 0,
          )
          .length;
      out.add(_derivedRow(context, ref, derivedCat, derivedAmt, n));
    }
    return out;
  }

  Widget _derivedRow(
    BuildContext context,
    WidgetRef ref,
    String cat,
    double amt,
    int n,
  ) {
    final c = context.c;
    final cc = CATS[cat]!;
    return DashedRRect(
      color: c.divider2,
      radius: Radii.sm,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Row(
          children: [
            CatDot(cc.color, size: 30, inner: 11),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cc.label,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Auto-derived from your ledger · $n open ${n == 1 ? 'item' : 'items'}',
                    style: TextStyle(fontSize: 12.5, color: c.text3),
                  ),
                ],
              ),
            ),
            Text(
              money(amt),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => ref.read(viewProvider.notifier).state = 'txns',
              child: Text(
                'Ledger →',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AcctRow extends ConsumerStatefulWidget {
  final Account account;
  const _AcctRow({required this.account});
  @override
  ConsumerState<_AcctRow> createState() => _AcctRowState();
}

class _AcctRowState extends ConsumerState<_AcctRow> {
  late final TextEditingController _ctl;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: fmt(widget.account.currentValue));
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      _ctl.text = widget.account.currentValue.toStringAsFixed(0);
      _ctl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _ctl.text.length,
      );
    } else {
      final changed = ref
          .read(appControllerProvider.notifier)
          .commitInlineValue(widget.account.id, _ctl.text);
      _ctl.text = fmt(widget.account.currentValue);
      if (changed) showToast(context, 'Saved');
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final a = widget.account;
    final eng = ref.read(appControllerProvider.notifier).engine;
    final stale = eng.isStale(a);
    final cat = CATS[a.category]!;
    // keep display in sync when not focused
    if (!_focus.hasFocus) _ctl.text = fmt(a.currentValue);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(color: c.divider),
      ),
      child: Row(
        children: [
          CatDot(cat.color, size: 30, inner: 11),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Updated ${relDate(a.lastUpdated)}',
                      style: TextStyle(fontSize: 12.5, color: c.text3),
                    ),
                    if (a.institution.isNotEmpty)
                      Text(
                        '· ${a.institution}',
                        style: TextStyle(fontSize: 12.5, color: c.text3),
                      ),
                    if (stale)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: c.surface2,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Stale',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                            color: c.text2,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            width: 120,
            child: TextField(
              controller: _ctl,
              focusNode: _focus,
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
              ],
              onSubmitted: (_) => _focus.unfocus(),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                isDense: true,
                suffixIcon: Icon(Icons.edit_outlined, size: 13, color: c.text3),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 22,
                  minHeight: 22,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: c.divider2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: c.divider2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: c.accent),
                ),
              ),
            ),
          ),
          if (stale)
            TextButton(
              onPressed: () {
                ref.read(appControllerProvider.notifier).markUpdated(a.id);
                showToast(context, 'Marked as updated');
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                'Mark updated',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.accent,
                ),
              ),
            ),
          Tooltip(
            message: 'Edit ${a.name}',
            child: IconButton(
              onPressed: () => openAccountModal(context, ref, id: a.id),
              icon: Icon(Icons.edit_outlined, size: 16, color: c.text3),
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            ),
          ),
        ],
      ),
    );
  }
}
