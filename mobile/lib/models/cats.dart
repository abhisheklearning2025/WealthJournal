import 'package:flutter/material.dart';

/// Asset / liability category definition (CATS in bundle).
class Cat {
  final String label;
  final String type; // "asset" | "liability"
  final String cadence;
  final Color color;
  final bool illiquid;
  final bool exHome;
  final bool derived;
  const Cat(
    this.label,
    this.type,
    this.cadence,
    this.color, {
    this.illiquid = false,
    this.exHome = false,
    this.derived = false,
  });
}

const Map<String, Cat> CATS = {
  'cash': Cat('Cash & Bank', 'asset', 'monthly', Color(0xFF3F8E81)),
  'fd': Cat('Fixed / Recurring Deposit', 'asset', 'monthly', Color(0xFF5E84B0)),
  'ppf': Cat('PPF', 'asset', 'annual', Color(0xFF7C84A8)),
  'epf': Cat('EPF / EPFO', 'asset', 'annual', Color(0xFF6E93A6)),
  'nps': Cat('NPS', 'asset', 'quarterly', Color(0xFF5BA0A0)),
  'mf': Cat('Mutual Funds / SIPs', 'asset', 'monthly', Color(0xFF8C7AA8)),
  'equity': Cat('Direct Equity', 'asset', 'monthly', Color(0xFFA86F8E)),
  'gold': Cat(
    'Gold (Physical/SGB/Digital)',
    'asset',
    'quarterly',
    Color(0xFFBE954C),
  ),
  'realestate': Cat(
    'Real Estate / Property',
    'asset',
    'annual',
    Color(0xFF9A8E6B),
    illiquid: true,
    exHome: true,
  ),
  'vehicle': Cat(
    'Vehicles',
    'asset',
    'annual',
    Color(0xFF8A9270),
    illiquid: true,
  ),
  'business': Cat(
    'Business Equity',
    'asset',
    'quarterly',
    Color(0xFF6F9277),
    illiquid: true,
  ),
  'other_a': Cat('Other', 'asset', 'quarterly', Color(0xFF9AA0A6)),
  'homeloan': Cat('Home Loan', 'liability', 'monthly', Color(0xFFB07C6F)),
  'personal': Cat('Personal Loan', 'liability', 'monthly', Color(0xFFA8746F)),
  'carloan': Cat('Car Loan', 'liability', 'monthly', Color(0xFFB0856F)),
  'creditcard': Cat('Credit Card', 'liability', 'monthly', Color(0xFFA86F73)),
  'bnpl': Cat('BNPL', 'liability', 'monthly', Color(0xFF9C7088)),
  'education': Cat('Education Loan', 'liability', 'monthly', Color(0xFF7E7CA0)),
  'other_l': Cat('Other', 'liability', 'monthly', Color(0xFF9AA0A6)),
  'receivable': Cat(
    'Money Lent (Receivable)',
    'asset',
    'monthly',
    Color(0xFF5E9CA8),
    derived: true,
  ),
  'payable': Cat(
    'Money Borrowed (Payable)',
    'liability',
    'monthly',
    Color(0xFFA88A6F),
    derived: true,
  ),
};

final List<String> ASSET_CATS = CATS.keys
    .where((k) => CATS[k]!.type == 'asset' && !CATS[k]!.derived)
    .toList();
final List<String> LIAB_CATS = CATS.keys
    .where((k) => CATS[k]!.type == 'liability' && !CATS[k]!.derived)
    .toList();

const Map<String, int> CADENCE_DAYS = {
  'monthly': 31,
  'quarterly': 92,
  'biannual': 183,
  'annual': 366,
};
const Map<String, String> CADENCE_LABEL = {
  'monthly': 'Monthly',
  'quarterly': 'Quarterly',
  'biannual': 'Twice a year',
  'annual': 'Yearly',
};

/// Transaction category.
class TxCat {
  final String label;
  final String kind; // "expense" | "income"
  const TxCat(this.label, this.kind);
}

const List<Color> TX_PALETTE = [
  Color(0xFF3F8E81),
  Color(0xFF5E84B0),
  Color(0xFF8C7AA8),
  Color(0xFFA86F8E),
  Color(0xFFBE954C),
  Color(0xFF6F9277),
  Color(0xFF5BA0A0),
  Color(0xFF9A8E6B),
  Color(0xFFA8746F),
  Color(0xFF7E7CA0),
  Color(0xFFB0856F),
  Color(0xFF5E9CA8),
];

const Map<String, TxCat> TXCAT = {
  'groceries': TxCat('Groceries', 'expense'),
  'dining': TxCat('Dining / Eating out', 'expense'),
  'rent': TxCat('Rent', 'expense'),
  'emi': TxCat('EMI / Loan payment', 'expense'),
  'utilities': TxCat('Utilities', 'expense'),
  'fuel': TxCat('Fuel / Transport', 'expense'),
  'shopping': TxCat('Shopping', 'expense'),
  'health': TxCat('Health / Medical', 'expense'),
  'education': TxCat('Education', 'expense'),
  'subscriptions': TxCat('Subscriptions', 'expense'),
  'domestic_help': TxCat('Domestic help', 'expense'),
  'travel': TxCat('Travel', 'expense'),
  'gifts': TxCat('Gifts / Donations', 'expense'),
  'entertainment': TxCat('Entertainment', 'expense'),
  'insurance': TxCat('Insurance premium', 'expense'),
  'misc': TxCat('Miscellaneous', 'expense'),
  'salary': TxCat('Salary', 'income'),
  'freelance': TxCat('Freelance', 'income'),
  'interest': TxCat('Interest / Dividend', 'income'),
  'rent_received': TxCat('Rent received', 'income'),
  'refund': TxCat('Refund', 'income'),
  'gift_received': TxCat('Gift received', 'income'),
  'other_income': TxCat('Other', 'income'),
};

final List<String> EXPENSE_CATS = TXCAT.keys
    .where((k) => TXCAT[k]!.kind == 'expense')
    .toList();
final List<String> INCOME_CATS = TXCAT.keys
    .where((k) => TXCAT[k]!.kind == 'income')
    .toList();

String txCatLabel(String? k) =>
    TXCAT[k]?.label ?? (k == null || k.isEmpty ? 'Uncategorised' : k);

Color txCatColor(String? k) {
  int h = 0;
  final s = (k == null || k.isEmpty) ? 'x' : k;
  for (int i = 0; i < s.length; i++) {
    h = (h * 31 + s.codeUnitAt(i)) & 0xFFFFFFFF;
  }
  return TX_PALETTE[h % TX_PALETTE.length];
}
