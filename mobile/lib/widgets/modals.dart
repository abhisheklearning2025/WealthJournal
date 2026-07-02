import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/app_theme.dart';
import '../models/cats.dart';
import '../models/models.dart';
import '../services/engine.dart';
import '../services/formatters.dart';
import '../state/providers.dart';
import 'common.dart';
import 'toast.dart';

Future<void> showAppModal(BuildContext context, WidgetBuilder builder) {
  final wide = MediaQuery.of(context).size.width >= 560;
  if (wide) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: builder(ctx),
        ),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: builder(ctx),
    ),
  );
}

class ModalFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final bool bottomSheet;
  const ModalFrame({
    super.key,
    required this.title,
    required this.children,
    this.bottomSheet = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final wide = MediaQuery.of(context).size.width >= 560;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: wide
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

// ---- shared field helpers ----
Widget fieldLabel(BuildContext context, String text) {
  final c = context.c;
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: c.text2,
      ),
    ),
  );
}

InputDecoration inputDeco(
  BuildContext context, {
  String? hint,
  bool invalid = false,
}) {
  final c = context.c;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Radii.input),
    borderSide: BorderSide(color: invalid ? c.decline : c.divider2),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: c.text3),
    isDense: true,
    filled: true,
    fillColor: c.bg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: border,
    enabledBorder: border,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.input),
      borderSide: BorderSide(color: invalid ? c.decline : c.accent),
    ),
  );
}

class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  final String? hint;
  final String? error;
  const LabeledField({
    super.key,
    required this.label,
    required this.child,
    this.hint,
    this.error,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          fieldLabel(context, label),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                error!,
                style: TextStyle(fontSize: 12, color: c.decline),
              ),
            ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                hint!,
                style: TextStyle(fontSize: 12, color: c.text3),
              ),
            ),
        ],
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  final String label;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool topBorder;
  const ToggleRow({
    super.key,
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.topBorder = true,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: topBorder ? Border(top: BorderSide(color: c.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 12, color: c.text3)),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: c.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// A date field showing YYYY-MM-DD, tapping opens a picker.
class DateField extends StatefulWidget {
  final String initial;
  final ValueChanged<String> onChanged;
  const DateField({super.key, required this.initial, required this.onChanged});
  @override
  State<DateField> createState() => _DateFieldState();
}

class _DateFieldState extends State<DateField> {
  late String value;
  @override
  void initState() {
    super.initState();
    value = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: () async {
        final parts = value.split('-');
        final init = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
        final picked = await showDatePicker(
          context: context,
          initialDate: init,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          setState(
            () => value =
                '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}',
          );
          widget.onChanged(value);
        }
      },
      child: InputDecorator(
        decoration: inputDeco(context),
        child: Text(value, style: TextStyle(color: c.text)),
      ),
    );
  }
}

// ============================ Account modal ============================
void openAccountModal(BuildContext context, WidgetRef ref, {String? id}) {
  showAppModal(context, (ctx) => _AccountModal(id: id, ref: ref));
}

class _AccountModal extends StatefulWidget {
  final String? id;
  final WidgetRef ref;
  const _AccountModal({this.id, required this.ref});
  @override
  State<_AccountModal> createState() => _AccountModalState();
}

class _AccountModalState extends State<_AccountModal> {
  final nameCtl = TextEditingController();
  final valCtl = TextEditingController();
  final instCtl = TextEditingController();
  final notesCtl = TextEditingController();
  String type = 'asset';
  late String category;
  late String cadence;
  bool illiquid = false;
  bool exliq = false;
  bool nameErr = false;
  bool valErr = false;
  Account? existing;

  @override
  void initState() {
    super.initState();
    final eng = widget.ref.read(appControllerProvider.notifier).engine;
    existing = widget.id != null ? eng.findAcc(widget.id!) : null;
    final a = existing;
    if (a != null) {
      nameCtl.text = a.name;
      valCtl.text = a.currentValue.toStringAsFixed(0);
      instCtl.text = a.institution;
      notesCtl.text = a.notes;
      type = a.type;
      category = a.category;
      cadence = a.updateCadence;
      illiquid = a.isIlliquid;
      exliq = a.excludeFromLiquid;
    } else {
      category = 'cash';
      cadence = CATS['cash']!.cadence;
    }
  }

  @override
  void dispose() {
    nameCtl.dispose();
    valCtl.dispose();
    instCtl.dispose();
    notesCtl.dispose();
    super.dispose();
  }

  List<String> get cats => type == 'asset' ? ASSET_CATS : LIAB_CATS;

  void _syncFromCat() {
    final c = CATS[category];
    if (c == null) return;
    cadence = c.cadence;
    if (existing == null) {
      illiquid = c.illiquid;
      exliq = c.illiquid;
    }
  }

  void _save() {
    final name = nameCtl.text.trim();
    final valRaw = valCtl.text.trim();
    final parsed = valRaw.isEmpty ? null : double.tryParse(valRaw);
    setState(() {
      nameErr = name.isEmpty;
      valErr = parsed == null || parsed < 0;
    });
    if (nameErr || valErr) return;
    final value = parsed!;
    final ctl = widget.ref.read(appControllerProvider.notifier);
    if (existing != null) {
      ctl.updateAccount(
        existing!.id,
        name: name,
        type: type,
        category: category,
        value: value,
        institution: instCtl.text.trim(),
        notes: notesCtl.text.trim(),
        cadence: cadence,
        illiquid: illiquid,
        excludeFromLiquid: exliq,
      );
      showToast(context, 'Account updated');
    } else {
      ctl.addAccount(
        name: name,
        type: type,
        category: category,
        value: value,
        institution: instCtl.text.trim(),
        notes: notesCtl.text.trim(),
        cadence: cadence,
        illiquid: illiquid,
        excludeFromLiquid: exliq,
      );
      showToast(context, 'Account added');
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final a = existing!;
    final ok = await showConfirm(
      context,
      'Delete "${a.name}"? This removes it and its history. (Snapshots already saved stay put.)',
    );
    if (!ok) return;
    widget.ref.read(appControllerProvider.notifier).deleteAccount(a.id);
    if (mounted) {
      showToast(context, 'Account deleted');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ModalFrame(
      title: existing != null ? 'Edit account' : 'Add account',
      children: [
        LabeledField(
          label: 'Name',
          error: nameErr ? 'Give the account a name.' : null,
          child: TextField(
            controller: nameCtl,
            decoration: inputDeco(context, invalid: nameErr),
          ),
        ),
        LabeledField(
          label: 'Kind',
          child: _dropdown<String>(
            context,
            value: type,
            items: const [
              ('asset', 'Asset — something you own'),
              ('liability', 'Liability — something you owe'),
            ],
            onChanged: (v) => setState(() {
              type = v!;
              category = cats.first;
              _syncFromCat();
            }),
          ),
        ),
        LabeledField(
          label: 'Category',
          child: _dropdown<String>(
            context,
            value: category,
            items: cats.map((k) => (k, CATS[k]!.label)).toList(),
            onChanged: (v) => setState(() {
              category = v!;
              _syncFromCat();
            }),
          ),
        ),
        LabeledField(
          label: 'Current value (₹)',
          error: valErr ? 'Enter a value of zero or more.' : null,
          child: TextField(
            controller: valCtl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: inputDeco(context, hint: '0', invalid: valErr),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'Institution (optional)',
                child: TextField(
                  controller: instCtl,
                  decoration: inputDeco(context),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabeledField(
                label: 'Update cadence',
                child: _dropdown<String>(
                  context,
                  value: cadence,
                  items: CADENCE_LABEL.entries
                      .map((e) => (e.key, e.value))
                      .toList(),
                  onChanged: (v) => setState(() => cadence = v!),
                ),
              ),
            ),
          ],
        ),
        LabeledField(
          label: 'Notes (optional)',
          child: TextField(
            controller: notesCtl,
            maxLines: 3,
            maxLength: 200,
            decoration: inputDeco(context),
          ),
        ),
        ToggleRow(
          label: 'Illiquid',
          sub: 'Not easily converted to cash (property, vehicles)',
          value: illiquid,
          onChanged: (v) => setState(() => illiquid = v),
        ),
        ToggleRow(
          label: 'Exclude from liquid net worth',
          sub: 'Leave out of the "liquid" view',
          value: exliq,
          onChanged: (v) => setState(() => exliq = v),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: existing != null
                  ? AppButton(
                      label: 'Delete',
                      variant: BtnVariant.danger,
                      onTap: _delete,
                    )
                  : AppButton(
                      label: 'Cancel',
                      onTap: () => Navigator.of(context).pop(),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: existing != null ? 'Save changes' : 'Add account',
                variant: BtnVariant.primary,
                onTap: _save,
              ),
            ),
          ],
        ),
        SizedBox(height: MediaQuery.of(context).viewInsets.bottom > 0 ? 0 : 4),
        Container(height: 0, color: c.surface),
      ],
    );
  }
}

Widget _dropdown<T>(
  BuildContext context, {
  required T value,
  required List<(T, String)> items,
  required ValueChanged<T?> onChanged,
}) {
  final c = context.c;
  return DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    decoration: inputDeco(context),
    dropdownColor: c.surface,
    items: items
        .map(
          (it) => DropdownMenuItem<T>(
            value: it.$1,
            child: Text(it.$2, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: onChanged,
  );
}

Future<bool> showConfirm(BuildContext context, String msg) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(msg),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  return res ?? false;
}

// ============================ Transaction modal ============================
const txTypes = [
  ('expense', 'Spent'),
  ('income', 'Received'),
  ('lent', 'Lent'),
  ('borrowed', 'Borrowed'),
  ('repayment', 'Repayment'),
];

void openTxModal(
  BuildContext context,
  WidgetRef ref,
  String type, {
  String? loanId,
  Tx? editing,
}) {
  showAppModal(
    context,
    (ctx) =>
        _TxModal(ref: ref, initialType: type, loanId: loanId, editing: editing),
  );
}

class _TxModal extends StatefulWidget {
  final WidgetRef ref;
  final String initialType;
  final String? loanId;
  final Tx? editing;
  const _TxModal({
    required this.ref,
    required this.initialType,
    this.loanId,
    this.editing,
  });
  @override
  State<_TxModal> createState() => _TxModalState();
}

class _TxModalState extends State<_TxModal> {
  late String type;
  final amountCtl = TextEditingController();
  final descCtl = TextEditingController();
  final partyCtl = TextEditingController();
  final reasonCtl = TextEditingController();
  final notesCtl = TextEditingController();
  final noteCtl = TextEditingController();
  final customCtl = TextEditingController();
  String date = todayISO();
  String category = '';
  String account = '';
  String? loanId;
  bool custom = false;
  String? err;

  bool get isEdit => widget.editing != null;

  @override
  void initState() {
    super.initState();
    type = widget.initialType;
    loanId = widget.loanId;
    _resetCategory();
    final e = widget.editing;
    if (e != null) {
      type = e.kind;
      date = e.date;
      amountCtl.text = e.amount == e.amount.roundToDouble()
          ? e.amount.toStringAsFixed(0)
          : e.amount.toString();
      descCtl.text = e.description;
      partyCtl.text = e.counterparty;
      notesCtl.text = e.notes;
      account = e.account;
      if (TXCAT.containsKey(e.category)) {
        category = e.category;
        custom = false;
      } else {
        custom = true;
        customCtl.text = e.category;
      }
    }
  }

  void _resetCategory() {
    if (type == 'expense') {
      category = EXPENSE_CATS.first;
    } else if (type == 'income') {
      category = INCOME_CATS.first;
    }
    custom = false;
  }

  @override
  void dispose() {
    amountCtl.dispose();
    descCtl.dispose();
    partyCtl.dispose();
    reasonCtl.dispose();
    notesCtl.dispose();
    noteCtl.dispose();
    customCtl.dispose();
    super.dispose();
  }

  Engine get engine => widget.ref.read(appControllerProvider.notifier).engine;

  void _save() {
    final ctl = widget.ref.read(appControllerProvider.notifier);
    if (type == 'repayment') {
      final open = engine.openLoans();
      if (open.isEmpty) {
        Navigator.of(context).pop();
        return;
      }
      final loan = engine.findLoan(loanId ?? open.first.id);
      if (loan == null) {
        setState(() => err = 'Pick a loan.');
        return;
      }
      final amount = parseNum(amountCtl.text);
      if (!(amount > 0)) {
        setState(() => err = 'Enter an amount greater than zero.');
        return;
      }
      final settled = ctl.addRepayment(
        loan.id,
        amount,
        date,
        noteCtl.text.trim(),
      );
      showToast(context, settled ? 'Loan settled' : 'Repayment recorded');
      Navigator.of(context).pop();
      return;
    }
    if (type == 'lent' || type == 'borrowed') {
      final party = partyCtl.text.trim();
      final amount = parseNum(amountCtl.text);
      if (party.isEmpty) {
        setState(() => err = 'Please enter a name.');
        return;
      }
      if (!(amount > 0)) {
        setState(() => err = 'Enter an amount greater than zero.');
        return;
      }
      ctl.addLoan(
        direction: type,
        counterparty: party,
        amount: amount,
        reason: reasonCtl.text.trim(),
        date: date,
        notes: notesCtl.text.trim(),
      );
      showToast(
        context,
        type == 'lent' ? 'Loan recorded' : 'Borrowing recorded',
      );
      Navigator.of(context).pop();
      return;
    }
    // expense / income
    final amount = parseNum(amountCtl.text);
    if (!(amount > 0)) {
      setState(() => err = 'Enter an amount greater than zero.');
      return;
    }
    var cat = category;
    if (custom) {
      cat = customCtl.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      if (cat.isEmpty) cat = 'misc';
    }
    if (isEdit) {
      ctl.updateTx(
        widget.editing!.id,
        date: date,
        kind: type,
        amount: amount,
        category: cat,
        description: descCtl.text.trim(),
        counterparty: partyCtl.text.trim(),
        account: account,
        notes: notesCtl.text.trim(),
      );
      showToast(context, 'Transaction updated');
      Navigator.of(context).pop();
      return;
    }
    ctl.addTx(
      date: date,
      kind: type,
      amount: amount,
      category: cat,
      description: descCtl.text.trim(),
      counterparty: partyCtl.text.trim(),
      account: account,
      notes: notesCtl.text.trim(),
    );
    showToast(context, type == 'expense' ? 'Expense logged' : 'Income logged');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ModalFrame(
      title: isEdit ? 'Edit transaction' : 'Quick add',
      children: [
        if (!isEdit)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: txTypes.map((t) {
              final active = t.$1 == type;
              return GestureDetector(
                onTap: () => setState(() {
                  type = t.$1;
                  err = null;
                  _resetCategory();
                }),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 74),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: active ? c.accent : c.surface,
                    border: Border.all(color: active ? c.accent : c.divider2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    t.$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: active ? Colors.white : c.text2,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        if (!isEdit) const SizedBox(height: 18),
        if (err != null)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: c.declineSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(err!, style: TextStyle(color: c.decline, fontSize: 13)),
          ),
        ..._body(context),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: isEdit ? 'Save changes' : 'Add',
                variant: BtnVariant.primary,
                enabled: !(type == 'repayment' && engine.openLoans().isEmpty),
                onTap: _save,
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _body(BuildContext context) {
    final c = context.c;
    if (type == 'expense' || type == 'income') {
      final cats = type == 'expense' ? EXPENSE_CATS : INCOME_CATS;
      final accts = engine.state.accounts;
      return [
        LabeledField(
          label: type == 'expense' ? 'Amount spent (₹)' : 'Amount received (₹)',
          child: TextField(
            controller: amountCtl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: inputDeco(context, hint: '0'),
          ),
        ),
        LabeledField(
          label: 'Category',
          child: _dropdown<String>(
            context,
            value: custom ? '__custom' : category,
            items: [
              ...cats.map((k) => (k, txCatLabel(k))),
              ('__custom', '+ Custom category…'),
            ],
            onChanged: (v) => setState(() {
              if (v == '__custom') {
                custom = true;
              } else {
                custom = false;
                category = v!;
              }
            }),
          ),
        ),
        if (custom)
          LabeledField(
            label: 'Custom category',
            child: TextField(
              controller: customCtl,
              decoration: inputDeco(context, hint: 'e.g. Festival, Pet care'),
            ),
          ),
        LabeledField(
          label: type == 'expense' ? 'What was it for?' : 'Source / reason',
          child: TextField(
            controller: descCtl,
            decoration: inputDeco(
              context,
              hint: type == 'expense'
                  ? 'e.g. Monthly groceries'
                  : 'e.g. October salary',
            ),
          ),
        ),
        LabeledField(
          label: 'Date',
          child: DateField(initial: date, onChanged: (v) => date = v),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'Counterparty (optional)',
                child: TextField(
                  controller: partyCtl,
                  decoration: inputDeco(context, hint: 'Who / where'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabeledField(
                label: 'Linked account (optional)',
                child: _dropdown<String>(
                  context,
                  value: account,
                  items: [
                    ('', '— none —'),
                    ...accts.map((a) => (a.id, a.name)),
                  ],
                  onChanged: (v) => setState(() => account = v ?? ''),
                ),
              ),
            ),
          ],
        ),
        LabeledField(
          label: 'Notes (optional)',
          child: TextField(
            controller: notesCtl,
            maxLines: 2,
            maxLength: 200,
            decoration: inputDeco(context),
          ),
        ),
        Text(
          "Informational only — this log doesn't change your account balances or net worth.",
          style: TextStyle(fontSize: 12.5, color: c.text3),
        ),
      ];
    }
    if (type == 'lent' || type == 'borrowed') {
      return [
        LabeledField(
          label: type == 'lent'
              ? 'Person you lent to'
              : 'Person you borrowed from',
          child: TextField(
            controller: partyCtl,
            decoration: inputDeco(context, hint: 'Name'),
          ),
        ),
        LabeledField(
          label: 'Amount (₹)',
          child: TextField(
            controller: amountCtl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: inputDeco(context, hint: '0'),
          ),
        ),
        LabeledField(
          label: 'Reason (optional)',
          child: TextField(
            controller: reasonCtl,
            decoration: inputDeco(
              context,
              hint: type == 'lent'
                  ? 'e.g. Emergency help'
                  : 'e.g. Car down payment',
            ),
          ),
        ),
        LabeledField(
          label: 'Date',
          child: DateField(initial: date, onChanged: (v) => date = v),
        ),
        LabeledField(
          label: 'Notes (optional)',
          child: TextField(
            controller: notesCtl,
            maxLines: 2,
            maxLength: 200,
            decoration: inputDeco(context),
          ),
        ),
        Text(
          type == 'lent'
              ? 'This adds to “Money Lent (Receivable)” inside your net worth, updated automatically.'
              : 'This adds to “Money Borrowed (Payable)” inside your net worth, updated automatically.',
          style: TextStyle(fontSize: 12.5, color: c.text3),
        ),
      ];
    }
    // repayment
    final open = engine.openLoans();
    if (open.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(
            'No open loans to record a repayment against. Lend or borrow something first.',
            style: TextStyle(color: c.text2),
          ),
        ),
      ];
    }
    loanId ??= open.first.id;
    final selLoan = engine.findLoan(loanId!) ?? open.first;
    final out = loanOutstandingAt(selLoan);
    return [
      LabeledField(
        label: 'Which loan?',
        child: _dropdown<String>(
          context,
          value: loanId!,
          items: open.map((l) {
            final o = loanOutstandingAt(l);
            return (
              l.id,
              '${l.direction == 'lent' ? 'From' : 'To'} ${l.counterparty} · ${money(o)} open',
            );
          }).toList(),
          onChanged: (v) => setState(() => loanId = v),
        ),
      ),
      LabeledField(
        label: 'Repayment amount (₹)',
        child: TextField(
          controller: amountCtl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          decoration: inputDeco(context, hint: fmt(out)),
        ),
      ),
      LabeledField(
        label: 'Date',
        child: DateField(initial: date, onChanged: (v) => date = v),
      ),
      LabeledField(
        label: 'Note (optional)',
        child: TextField(
          controller: noteCtl,
          decoration: inputDeco(context, hint: 'e.g. Second instalment'),
        ),
      ),
      Text(
        'Reduces the outstanding balance; the derived account updates on its own.',
        style: TextStyle(fontSize: 12.5, color: c.text3),
      ),
    ];
  }
}
