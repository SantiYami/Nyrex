// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Finance entities (`modules/finance.md` §2). Every user field lives in the
/// encrypted payload; amounts are integer minor units, rates basis points
/// (D-040).
library;

import 'package:flutter/foundation.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart'
    show dateOnly, formatDate, parseDate;

/// Common shape of every record stored in `finance_records`.
abstract class FinanceEntity {
  String get id;

  /// Entity type stored in clear (type name only, never user content).
  String get entityType;
  DateTime get createdAt;
  Map<String, Object?> toPayload();
}

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

DateTime? _date(Object? s) => s is String ? parseDate(s) : null;
String? _fmt(DateTime? d) => d == null ? null : formatDate(d);
int? _int(Object? v) => v is int ? v : null;

// ── Category ────────────────────────────────────────────────────────────

enum CategoryKind { expense, income }

@immutable
class FinanceCategory implements FinanceEntity {
  const FinanceCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorIndex,
    required this.kind,
    required this.createdAt,
  });

  @override
  final String id;
  final String name;

  /// Icon key (`home`, `food`…), mapped to an icon in the presentation.
  final String icon;
  final int colorIndex;
  final CategoryKind kind;
  @override
  final DateTime createdAt;

  @override
  String get entityType => 'category';

  @override
  Map<String, Object?> toPayload() => {
    'name': name,
    'icon': icon,
    'color': colorIndex,
    'kind': kind.name,
  };

  factory FinanceCategory.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => FinanceCategory(
    id: id,
    name: p['name']! as String,
    icon: (p['icon'] as String?) ?? 'other',
    colorIndex: _int(p['color']) ?? 0,
    kind: _enum(CategoryKind.values, p['kind'], CategoryKind.expense),
    createdAt: createdAt,
  );
}

/// Seeded categories (`modules/finance.md` §2): (name, icon, kind).
const kSeedCategories = [
  ('Housing', 'home', CategoryKind.expense),
  ('Food', 'food', CategoryKind.expense),
  ('Transport', 'transport', CategoryKind.expense),
  ('SaaS', 'saas', CategoryKind.expense),
  ('Entertainment', 'entertainment', CategoryKind.expense),
  ('Health', 'health', CategoryKind.expense),
  ('Other', 'other', CategoryKind.expense),
  ('Salary', 'salary', CategoryKind.income),
];

// ── Budget ──────────────────────────────────────────────────────────────

enum PeriodType {
  monthly('Monthly'),
  biweekly('Bi-weekly'),
  custom('Custom');

  const PeriodType(this.label);
  final String label;
}

enum BudgetStatus { active, closed }

@immutable
class Budget implements FinanceEntity {
  const Budget({
    required this.id,
    required this.name,
    required this.periodType,
    required this.startDate,
    required this.endDate,
    required this.currency,
    required this.expectedIncome,
    this.incomeSource,
    this.status = BudgetStatus.active,
    this.templateId,
    required this.createdAt,
  });

  @override
  final String id;
  final String name;
  final PeriodType periodType;
  final DateTime startDate;

  /// Inclusive.
  final DateTime endDate;
  final String currency;
  final int expectedIncome;
  final String? incomeSource;
  final BudgetStatus status;
  final String? templateId;
  @override
  final DateTime createdAt;

  @override
  String get entityType => 'budget';

  bool get isActive => status == BudgetStatus.active;

  /// Days in the period, both ends included.
  int get days => dateOnly(endDate).difference(dateOnly(startDate)).inDays + 1;

  bool contains(DateTime d) {
    final day = dateOnly(d);
    return !day.isBefore(dateOnly(startDate)) && !day.isAfter(endDate);
  }

  bool overlaps(Budget other) =>
      !other.endDate.isBefore(startDate) && !other.startDate.isAfter(endDate);

  Budget copyWith({
    String? name,
    BudgetStatus? status,
    int? expectedIncome,
    String? Function()? incomeSource,
  }) => Budget(
    id: id,
    name: name ?? this.name,
    periodType: periodType,
    startDate: startDate,
    endDate: endDate,
    currency: currency,
    expectedIncome: expectedIncome ?? this.expectedIncome,
    incomeSource: incomeSource != null ? incomeSource() : this.incomeSource,
    status: status ?? this.status,
    templateId: templateId,
    createdAt: createdAt,
  );

  @override
  Map<String, Object?> toPayload() => {
    'name': name,
    'period_type': periodType.name,
    'start_date': formatDate(startDate),
    'end_date': formatDate(endDate),
    'currency': currency,
    'expected_income': expectedIncome,
    'income_source': incomeSource,
    'status': status.name,
    'template_id': templateId,
  };

  factory Budget.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => Budget(
    id: id,
    name: p['name']! as String,
    periodType: _enum(PeriodType.values, p['period_type'], PeriodType.monthly),
    startDate: parseDate(p['start_date']! as String),
    endDate: parseDate(p['end_date']! as String),
    currency: p['currency']! as String,
    expectedIncome: _int(p['expected_income']) ?? 0,
    incomeSource: p['income_source'] as String?,
    status: _enum(BudgetStatus.values, p['status'], BudgetStatus.active),
    templateId: p['template_id'] as String?,
    createdAt: createdAt,
  );
}

// ── Budget item ─────────────────────────────────────────────────────────

enum ItemFrequency {
  monthly('Monthly'),
  weekly('Weekly'),
  oneTime('One-time');

  const ItemFrequency(this.label);
  final String label;
}

/// Item fields shared by budget items, wizard drafts and template items.
@immutable
class ItemSpec {
  const ItemSpec({
    required this.name,
    required this.categoryId,
    required this.plannedAmount,
    this.frequency = ItemFrequency.monthly,
    this.dueDay,
    this.isActive = true,
    this.defaultPaymentMethodId,
    this.debtId,
    this.savingsId,
  });

  final String name;
  final String categoryId;

  /// Amount of one occurrence (D-038).
  final int plannedAmount;
  final ItemFrequency frequency;
  final int? dueDay;
  final bool isActive;
  final String? defaultPaymentMethodId;
  final String? debtId;
  final String? savingsId;

  ItemSpec copyWith({
    String? name,
    String? categoryId,
    int? plannedAmount,
    ItemFrequency? frequency,
    int? Function()? dueDay,
    bool? isActive,
    String? Function()? defaultPaymentMethodId,
  }) => ItemSpec(
    name: name ?? this.name,
    categoryId: categoryId ?? this.categoryId,
    plannedAmount: plannedAmount ?? this.plannedAmount,
    frequency: frequency ?? this.frequency,
    dueDay: dueDay != null ? dueDay() : this.dueDay,
    isActive: isActive ?? this.isActive,
    defaultPaymentMethodId: defaultPaymentMethodId != null
        ? defaultPaymentMethodId()
        : this.defaultPaymentMethodId,
    debtId: debtId,
    savingsId: savingsId,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'category_id': categoryId,
    'planned_amount': plannedAmount,
    'frequency': frequency.name,
    'due_day': dueDay,
    'is_active': isActive,
    'default_payment_method': defaultPaymentMethodId,
    'debt_id': debtId,
    'savings_id': savingsId,
  };

  factory ItemSpec.fromJson(Map<String, Object?> p) => ItemSpec(
    name: p['name']! as String,
    categoryId: p['category_id']! as String,
    plannedAmount: _int(p['planned_amount']) ?? 0,
    frequency: _enum(
      ItemFrequency.values,
      p['frequency'],
      ItemFrequency.monthly,
    ),
    dueDay: _int(p['due_day']),
    isActive: p['is_active'] as bool? ?? true,
    defaultPaymentMethodId: p['default_payment_method'] as String?,
    debtId: p['debt_id'] as String?,
    savingsId: p['savings_id'] as String?,
  );
}

@immutable
class BudgetItem implements FinanceEntity {
  const BudgetItem({
    required this.id,
    required this.budgetId,
    required this.spec,
    this.sortOrder = 0,
    required this.createdAt,
  });

  @override
  final String id;
  final String budgetId;
  final ItemSpec spec;
  final int sortOrder;
  @override
  final DateTime createdAt;

  String get name => spec.name;
  String get categoryId => spec.categoryId;
  int get plannedAmount => spec.plannedAmount;
  ItemFrequency get frequency => spec.frequency;
  int? get dueDay => spec.dueDay;
  bool get isActive => spec.isActive;

  @override
  String get entityType => 'budget_item';

  BudgetItem withSpec(ItemSpec spec) => BudgetItem(
    id: id,
    budgetId: budgetId,
    spec: spec,
    sortOrder: sortOrder,
    createdAt: createdAt,
  );

  @override
  Map<String, Object?> toPayload() => {
    ...spec.toJson(),
    'budget_id': budgetId,
    'sort_order': sortOrder,
  };

  factory BudgetItem.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => BudgetItem(
    id: id,
    budgetId: p['budget_id']! as String,
    spec: ItemSpec.fromJson(p),
    sortOrder: _int(p['sort_order']) ?? 0,
    createdAt: createdAt,
  );
}

// ── Transaction ─────────────────────────────────────────────────────────

/// Effect of a transaction on a linked debt (D-037).
enum DebtEffect { charge, payment }

@immutable
class FinanceTransaction implements FinanceEntity {
  const FinanceTransaction({
    required this.id,
    required this.amount,
    required this.currency,
    required this.date,
    required this.categoryId,
    this.budgetItemId,
    this.paymentMethodId,
    this.note,
    this.debtId,
    this.debtEffect,
    this.capitalPart,
    this.interestPart,
    this.savingsId,
    required this.createdAt,
  });

  @override
  final String id;

  /// Negative = expense.
  final int amount;
  final String currency;
  final DateTime date;
  final String categoryId;
  final String? budgetItemId;
  final String? paymentMethodId;
  final String? note;
  final String? debtId;
  final DebtEffect? debtEffect;
  final int? capitalPart;
  final int? interestPart;
  final String? savingsId;
  @override
  final DateTime createdAt;

  @override
  String get entityType => 'transaction';

  bool get isExpense => amount < 0;

  FinanceTransaction copyWith({
    int? amount,
    DateTime? date,
    String? categoryId,
    String? Function()? budgetItemId,
    String? Function()? paymentMethodId,
    String? Function()? note,
  }) => FinanceTransaction(
    id: id,
    amount: amount ?? this.amount,
    currency: currency,
    date: date ?? this.date,
    categoryId: categoryId ?? this.categoryId,
    budgetItemId: budgetItemId != null ? budgetItemId() : this.budgetItemId,
    paymentMethodId: paymentMethodId != null
        ? paymentMethodId()
        : this.paymentMethodId,
    note: note != null ? note() : this.note,
    debtId: debtId,
    debtEffect: debtEffect,
    capitalPart: capitalPart,
    interestPart: interestPart,
    savingsId: savingsId,
    createdAt: createdAt,
  );

  @override
  Map<String, Object?> toPayload() => {
    'amount': amount,
    'currency': currency,
    'date': formatDate(date),
    'category_id': categoryId,
    'budget_item_id': budgetItemId,
    'payment_method': paymentMethodId,
    'note': note,
    'debt_id': debtId,
    'debt_effect': debtEffect?.name,
    'capital_part': capitalPart,
    'interest_part': interestPart,
    'savings_id': savingsId,
  };

  factory FinanceTransaction.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => FinanceTransaction(
    id: id,
    amount: _int(p['amount']) ?? 0,
    currency: p['currency']! as String,
    date: parseDate(p['date']! as String),
    categoryId: p['category_id']! as String,
    budgetItemId: p['budget_item_id'] as String?,
    paymentMethodId: p['payment_method'] as String?,
    note: p['note'] as String?,
    debtId: p['debt_id'] as String?,
    debtEffect: p['debt_effect'] == null
        ? null
        : _enum(DebtEffect.values, p['debt_effect'], DebtEffect.payment),
    capitalPart: _int(p['capital_part']),
    interestPart: _int(p['interest_part']),
    savingsId: p['savings_id'] as String?,
    createdAt: createdAt,
  );
}

// ── Debt ────────────────────────────────────────────────────────────────

enum DebtKind {
  creditCard('Credit Card'),
  bankLoan('Bank Loan'),
  personalLoan('Personal Loan');

  const DebtKind(this.label);
  final String label;
}

enum DebtStatus { active, paid, archived }

enum LoanType {
  auto('Auto'),
  personal('Personal'),
  mortgage('Mortgage'),
  other('Other');

  const LoanType(this.label);
  final String label;
}

/// A dated note of a personal loan.
typedef DebtLogEntry = ({DateTime date, String text});

@immutable
class Debt implements FinanceEntity {
  const Debt({
    required this.id,
    required this.name,
    required this.kind,
    required this.currency,
    this.status = DebtStatus.active,
    required this.createdAt,
    this.creditLimit,
    this.aprBp,
    this.cashAdvanceBp,
    this.graceDays,
    this.cutoffDay,
    this.dueDay,
    this.minPayment,
    this.openingBalance,
    this.loanType,
    this.originalAmount,
    this.interestBp,
    this.installmentAmount,
    this.totalInstallments,
    this.originationDate,
    this.lender,
    this.accountLast4,
    this.agreementNote,
    this.log = const [],
  });

  @override
  final String id;
  final String name;
  final DebtKind kind;
  final String currency;
  final DebtStatus status;
  @override
  final DateTime createdAt;

  // credit_card
  final int? creditLimit;
  final int? aprBp;
  final int? cashAdvanceBp;
  final int? graceDays;
  final int? cutoffDay;
  final int? dueDay;
  final int? minPayment;

  /// Balance when the card was added (D-037).
  final int? openingBalance;

  // bank_loan
  final LoanType? loanType;
  final int? originalAmount;
  final int? interestBp;
  final int? installmentAmount;
  final int? totalInstallments;
  final DateTime? originationDate;
  final String? lender;
  final String? accountLast4;

  // personal_loan
  final String? agreementNote;
  final List<DebtLogEntry> log;

  @override
  String get entityType => 'debt';

  bool get isActive => status == DebtStatus.active;

  Debt copyWith({DebtStatus? status, List<DebtLogEntry>? log}) => Debt(
    id: id,
    name: name,
    kind: kind,
    currency: currency,
    status: status ?? this.status,
    createdAt: createdAt,
    creditLimit: creditLimit,
    aprBp: aprBp,
    cashAdvanceBp: cashAdvanceBp,
    graceDays: graceDays,
    cutoffDay: cutoffDay,
    dueDay: dueDay,
    minPayment: minPayment,
    openingBalance: openingBalance,
    loanType: loanType,
    originalAmount: originalAmount,
    interestBp: interestBp,
    installmentAmount: installmentAmount,
    totalInstallments: totalInstallments,
    originationDate: originationDate,
    lender: lender,
    accountLast4: accountLast4,
    agreementNote: agreementNote,
    log: log ?? this.log,
  );

  @override
  Map<String, Object?> toPayload() => {
    'name': name,
    'kind': kind.name,
    'currency': currency,
    'status': status.name,
    'credit_limit': creditLimit,
    'apr_bp': aprBp,
    'cash_advance_bp': cashAdvanceBp,
    'grace_days': graceDays,
    'cutoff_day': cutoffDay,
    'due_day': dueDay,
    'min_payment': minPayment,
    'opening_balance': openingBalance,
    'loan_type': loanType?.name,
    'original_amount': originalAmount,
    'interest_bp': interestBp,
    'installment_amount': installmentAmount,
    'total_installments': totalInstallments,
    'origination_date': _fmt(originationDate),
    'lender': lender,
    'account_last4': accountLast4,
    'agreement_note': agreementNote,
    'log': [
      for (final e in log) {'date': formatDate(e.date), 'text': e.text},
    ],
  };

  factory Debt.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => Debt(
    id: id,
    name: p['name']! as String,
    kind: _enum(DebtKind.values, p['kind'], DebtKind.personalLoan),
    currency: p['currency']! as String,
    status: _enum(DebtStatus.values, p['status'], DebtStatus.active),
    createdAt: createdAt,
    creditLimit: _int(p['credit_limit']),
    aprBp: _int(p['apr_bp']),
    cashAdvanceBp: _int(p['cash_advance_bp']),
    graceDays: _int(p['grace_days']),
    cutoffDay: _int(p['cutoff_day']),
    dueDay: _int(p['due_day']),
    minPayment: _int(p['min_payment']),
    openingBalance: _int(p['opening_balance']),
    loanType: p['loan_type'] == null
        ? null
        : _enum(LoanType.values, p['loan_type'], LoanType.other),
    originalAmount: _int(p['original_amount']),
    interestBp: _int(p['interest_bp']),
    installmentAmount: _int(p['installment_amount']),
    totalInstallments: _int(p['total_installments']),
    originationDate: _date(p['origination_date']),
    lender: p['lender'] as String?,
    accountLast4: p['account_last4'] as String?,
    agreementNote: p['agreement_note'] as String?,
    log: [
      for (final e in (p['log'] as List<Object?>?) ?? const [])
        if (e is Map<String, Object?>)
          (date: parseDate(e['date']! as String), text: e['text']! as String),
    ],
  );
}

// ── Savings ─────────────────────────────────────────────────────────────

@immutable
class SavingsAccount implements FinanceEntity {
  const SavingsAccount({
    required this.id,
    required this.name,
    required this.currency,
    required this.goalAmount,
    this.goalDate,
    this.monthlyContribution,
    required this.createdAt,
  });

  @override
  final String id;
  final String name;
  final String currency;
  final int goalAmount;
  final DateTime? goalDate;
  final int? monthlyContribution;
  @override
  final DateTime createdAt;

  @override
  String get entityType => 'savings';

  @override
  Map<String, Object?> toPayload() => {
    'name': name,
    'currency': currency,
    'goal_amount': goalAmount,
    'goal_date': _fmt(goalDate),
    'monthly_contribution': monthlyContribution,
  };

  factory SavingsAccount.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => SavingsAccount(
    id: id,
    name: p['name']! as String,
    currency: p['currency']! as String,
    goalAmount: _int(p['goal_amount']) ?? 0,
    goalDate: _date(p['goal_date']),
    monthlyContribution: _int(p['monthly_contribution']),
    createdAt: createdAt,
  );
}

// ── Payment method ──────────────────────────────────────────────────────

@immutable
class PaymentMethod implements FinanceEntity {
  const PaymentMethod({
    required this.id,
    required this.label,
    required this.createdAt,
  });

  @override
  final String id;

  /// e.g. `Debit Card · 4521` — last 4 digits only (§2).
  final String label;
  @override
  final DateTime createdAt;

  @override
  String get entityType => 'payment_method';

  @override
  Map<String, Object?> toPayload() => {'label': label};

  factory PaymentMethod.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) =>
      PaymentMethod(id: id, label: p['label']! as String, createdAt: createdAt);
}

/// Card numbers never reach Finance (§7.6): any run of 5+ digits in a
/// payment-method label is cut to its last 4.
String sanitizeMethodLabel(String raw) =>
    raw.trim().replaceAllMapped(RegExp(r'\d[\d -]{3,}\d'), (m) {
      final digits = m[0]!.replaceAll(RegExp(r'\D'), '');
      return digits.length <= 4 ? m[0]! : digits.substring(digits.length - 4);
    });

// ── Template ────────────────────────────────────────────────────────────

@immutable
class BudgetTemplate implements FinanceEntity {
  const BudgetTemplate({
    required this.id,
    required this.name,
    required this.currency,
    required this.periodType,
    required this.items,
    required this.createdAt,
  });

  @override
  final String id;
  final String name;
  final String currency;
  final PeriodType periodType;
  final List<ItemSpec> items;
  @override
  final DateTime createdAt;

  @override
  String get entityType => 'template';

  @override
  Map<String, Object?> toPayload() => {
    'name': name,
    'currency': currency,
    'period_type': periodType.name,
    'items': [for (final i in items) i.toJson()],
  };

  factory BudgetTemplate.fromPayload(
    Map<String, Object?> p, {
    required String id,
    required DateTime createdAt,
  }) => BudgetTemplate(
    id: id,
    name: p['name']! as String,
    currency: p['currency']! as String,
    periodType: _enum(PeriodType.values, p['period_type'], PeriodType.monthly),
    items: [
      for (final i in (p['items'] as List<Object?>?) ?? const [])
        if (i is Map<String, Object?>) ItemSpec.fromJson(i),
    ],
    createdAt: createdAt,
  );
}

/// Decodes a stored record by its entity type; `null` for unknown types.
FinanceEntity? decodeFinanceEntity(
  String type,
  Map<String, Object?> p, {
  required String id,
  required DateTime createdAt,
}) => switch (type) {
  'category' => FinanceCategory.fromPayload(p, id: id, createdAt: createdAt),
  'budget' => Budget.fromPayload(p, id: id, createdAt: createdAt),
  'budget_item' => BudgetItem.fromPayload(p, id: id, createdAt: createdAt),
  'transaction' => FinanceTransaction.fromPayload(
    p,
    id: id,
    createdAt: createdAt,
  ),
  'debt' => Debt.fromPayload(p, id: id, createdAt: createdAt),
  'savings' => SavingsAccount.fromPayload(p, id: id, createdAt: createdAt),
  'payment_method' => PaymentMethod.fromPayload(
    p,
    id: id,
    createdAt: createdAt,
  ),
  'template' => BudgetTemplate.fromPayload(p, id: id, createdAt: createdAt),
  _ => null,
};
