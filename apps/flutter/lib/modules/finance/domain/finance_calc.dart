// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Finance calculations (`modules/finance.md` §4, D-036..D-040). Pure Dart,
/// integer arithmetic only.
library;

import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart'
    show dateOnly;

/// `day` clamped to the length of `year-month`.
DateTime clampedDate(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day.clamp(1, last));
}

/// [months] after [d], keeping its day when possible (Jan 31 + 1 → Feb 28).
DateTime addMonths(DateTime d, int months) {
  final m = d.month - 1 + months;
  return clampedDate(d.year + m ~/ 12, m % 12 + 1, d.day);
}

// ── Periods ─────────────────────────────────────────────────────────────

typedef Period = ({DateTime start, DateTime end});

/// Monthly period containing [d].
Period monthlyPeriod(DateTime d) =>
    (start: DateTime(d.year, d.month), end: DateTime(d.year, d.month + 1, 0));

/// Bi-weekly period starting on [start] (14 days).
Period biweeklyPeriod(DateTime start) {
  final s = dateOnly(start);
  return (start: s, end: DateTime(s.year, s.month, s.day + 13));
}

/// Budget to show: [selectedId] when it exists, else the active budget whose
/// period contains [today], else the most recent active one (D-036).
Budget? currentBudget(FinanceData d, DateTime today, {String? selectedId}) {
  if (selectedId != null) {
    final s = d.budget(selectedId);
    if (s != null) return s;
  }
  final active = [
    for (final b in d.budgets)
      if (b.isActive) b,
  ];
  return active.where((b) => b.contains(today)).firstOrNull ??
      active.firstOrNull;
}

/// Active budgets that [budget] closes when it becomes active (D-036).
List<Budget> budgetsClosedBy(FinanceData d, Budget budget) => [
  for (final b in d.budgets)
    if (b.id != budget.id && b.isActive && b.overlaps(budget)) b,
];

// ── Items (D-038) ───────────────────────────────────────────────────────

/// Dates of the occurrences of [spec] inside [b]; `null` for an occurrence
/// without a date (monthly / one-time without `due_day`).
List<DateTime?> occurrenceDates(ItemSpec spec, Budget b) {
  final start = dateOnly(b.startDate);
  final end = dateOnly(b.endDate);
  switch (spec.frequency) {
    case ItemFrequency.weekly:
      final n = (b.days + 6) ~/ 7;
      return [
        for (var i = 0; i < n; i++)
          DateTime(start.year, start.month, start.day + 7 * i),
      ];
    case ItemFrequency.monthly:
      final day = spec.dueDay;
      if (day == null) return const [null];
      final out = <DateTime?>[];
      var cursor = DateTime(start.year, start.month);
      while (!cursor.isAfter(end)) {
        final date = clampedDate(cursor.year, cursor.month, day);
        if (!date.isBefore(start) && !date.isAfter(end)) out.add(date);
        cursor = DateTime(cursor.year, cursor.month + 1);
      }
      return out;
    case ItemFrequency.oneTime:
      final day = spec.dueDay;
      if (day == null) return const [null];
      var cursor = DateTime(start.year, start.month);
      while (!cursor.isAfter(end)) {
        final date = clampedDate(cursor.year, cursor.month, day);
        if (!date.isBefore(start) && !date.isAfter(end)) return [date];
        cursor = DateTime(cursor.year, cursor.month + 1);
      }
      return const [null];
  }
}

/// Planned total of [spec] in [b]: amount × occurrences (D-038).
int periodPlanned(ItemSpec spec, Budget b) =>
    spec.plannedAmount * occurrenceDates(spec, b).length;

/// Spent on [item] in its budget period (§4.1): expenses minus refunds.
int itemSpent(FinanceData d, BudgetItem item, Budget b) {
  var sum = 0;
  for (final t in d.transactions) {
    if (t.budgetItemId == item.id && b.contains(t.date)) sum -= t.amount;
  }
  return sum;
}

/// Sum of the period totals of the active items of [b].
int budgetPlanned(FinanceData d, Budget b) {
  var sum = 0;
  for (final i in d.itemsOf(b.id)) {
    if (i.isActive) sum += periodPlanned(i.spec, b);
  }
  return sum;
}

/// Expenses dated inside the period, in the budget currency (D-040).
int budgetSpent(FinanceData d, Budget b) {
  var sum = 0;
  for (final t in d.transactions) {
    if (t.isExpense && t.currency == b.currency && b.contains(t.date)) {
      sum -= t.amount;
    }
  }
  return sum;
}

// ── Health (§4.3) and progress (§4.2) ───────────────────────────────────

enum BudgetHealth {
  healthy('Healthy', 'Budget is sustainable.'),
  tight('Tight', 'Tight budget. Consider reducing non-essential items.'),
  deficit('Deficit', 'Allocations exceed expected income.');

  const BudgetHealth(this.label, this.message);
  final String label;
  final String message;
}

/// `planned / income`: <90 % healthy · 90–100 % tight · >100 % deficit.
BudgetHealth budgetHealth(int planned, int income) {
  if (planned * 10 < income * 9) return BudgetHealth.healthy;
  if (planned <= income) return BudgetHealth.tight;
  return BudgetHealth.deficit;
}

enum ProgressLevel { ok, warning, over }

/// `spent / planned`: <80 % ok · 80–100 % warning · >100 % over.
ProgressLevel itemProgress(int spent, int planned) {
  if (planned <= 0) return spent > 0 ? ProgressLevel.over : ProgressLevel.ok;
  if (spent * 10 < planned * 8) return ProgressLevel.ok;
  if (spent <= planned) return ProgressLevel.warning;
  return ProgressLevel.over;
}

/// Hero color (§3.2): the health of the plan, or deficit once spending
/// exceeds the expected income.
BudgetHealth heroHealth(FinanceData d, Budget b) {
  if (budgetSpent(d, b) > b.expectedIncome) return BudgetHealth.deficit;
  return budgetHealth(budgetPlanned(d, b), b.expectedIncome);
}

// ── Debts ───────────────────────────────────────────────────────────────

/// Outstanding balance (§4.1, D-037).
int debtBalance(FinanceData d, Debt debt) {
  var balance = switch (debt.kind) {
    DebtKind.creditCard => debt.openingBalance ?? 0,
    _ => debt.originalAmount ?? 0,
  };
  for (final t in d.transactionsOfDebt(debt.id)) {
    final abs = t.amount.abs();
    if (t.debtEffect == DebtEffect.charge) {
      balance += abs;
    } else {
      balance -= debt.kind == DebtKind.bankLoan ? (t.capitalPart ?? abs) : abs;
    }
  }
  return balance < 0 ? 0 : balance;
}

/// Payments of [debt], newest first.
List<FinanceTransaction> debtPayments(FinanceData d, Debt debt) => [
  for (final t in d.transactionsOfDebt(debt.id))
    if (t.debtEffect != DebtEffect.charge) t,
];

/// Credit utilization color (§3.5): <30 % ok · 30–70 % warning · >70 % over.
ProgressLevel utilizationLevel(int balance, int limit) {
  if (limit <= 0) return balance > 0 ? ProgressLevel.over : ProgressLevel.ok;
  if (balance * 10 < limit * 3) return ProgressLevel.ok;
  if (balance * 10 <= limit * 7) return ProgressLevel.warning;
  return ProgressLevel.over;
}

/// First date on or after [from] whose day of month is [day] (clamped).
DateTime nextDayOfMonth(int day, DateTime from) {
  final f = dateOnly(from);
  final thisMonth = clampedDate(f.year, f.month, day);
  return thisMonth.isBefore(f)
      ? clampedDate(f.year, f.month + 1, day)
      : thisMonth;
}

/// Next statement cut-off and the payment due date that follows it.
({DateTime cutoff, DateTime due})? cardDates(Debt card, DateTime today) {
  final cutoffDay = card.cutoffDay;
  final dueDay = card.dueDay;
  if (cutoffDay == null || dueDay == null) return null;
  final cutoff = nextDayOfMonth(cutoffDay, today);
  return (cutoff: cutoff, due: nextDayOfMonth(dueDay, cutoff));
}

// ── Amortization (§4.4, French method) ──────────────────────────────────

typedef AmortRow = ({
  int index,
  DateTime? date,
  int payment,
  int interest,
  int capital,
  int balance,
});

/// One month of interest on [balance] at an annual rate of [rateBp],
/// rounded half up.
int monthlyInterest(int balance, int rateBp) =>
    (balance * rateBp + 60000) ~/ 120000;

int _remainingAfter(int principal, int rateBp, int n, int payment) {
  var balance = principal;
  for (var i = 0; i < n && balance > 0; i++) {
    balance += monthlyInterest(balance, rateBp) - payment;
  }
  return balance;
}

/// Smallest fixed installment that repays [principal] in [n] months.
int frenchInstallment(int principal, int rateBp, int n) {
  if (n <= 0 || principal <= 0) return 0;
  if (rateBp <= 0) return (principal + n - 1) ~/ n;
  var lo = (principal + n - 1) ~/ n;
  var hi = principal + monthlyInterest(principal, rateBp);
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (_remainingAfter(principal, rateBp, n, mid) <= 0) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  return lo;
}

/// Full schedule; the last row absorbs the rounding difference.
/// Dates are [start] + k months when given (origination date).
List<AmortRow> amortization(
  int principal,
  int rateBp,
  int n, {
  DateTime? start,
}) {
  final payment = frenchInstallment(principal, rateBp, n);
  final rows = <AmortRow>[];
  var balance = principal;
  for (var k = 1; k <= n && balance > 0; k++) {
    final interest = monthlyInterest(balance, rateBp);
    var capital = payment - interest;
    if (k == n || capital > balance) capital = balance;
    balance -= capital;
    rows.add((
      index: k,
      date: start == null ? null : addMonths(start, k),
      payment: capital + interest,
      interest: interest,
      capital: capital,
      balance: balance,
    ));
  }
  return rows;
}

/// Schedule of a bank loan, or empty when its terms are incomplete.
List<AmortRow> loanSchedule(Debt loan) {
  final p = loan.originalAmount;
  final n = loan.totalInstallments;
  if (p == null || n == null || n <= 0) return const [];
  return amortization(p, loan.interestBp ?? 0, n, start: loan.originationDate);
}

/// Bank loan progress: installments paid, next row, payoff estimate.
typedef LoanProgress = ({
  int paid,
  int total,
  AmortRow? next,
  DateTime? payoff,
});

LoanProgress loanProgress(FinanceData d, Debt loan) {
  final schedule = loanSchedule(loan);
  final paid = debtPayments(d, loan).length.clamp(0, schedule.length);
  return (
    paid: paid,
    total: schedule.length,
    next: paid < schedule.length ? schedule[paid] : null,
    payoff: schedule.isEmpty ? null : schedule.last.date,
  );
}

// ── Savings ─────────────────────────────────────────────────────────────

/// Contributions (expenses with `savings_id`) minus withdrawals.
int savingsBalance(FinanceData d, SavingsAccount s) {
  var sum = 0;
  for (final t in d.transactionsOfSavings(s.id)) {
    sum -= t.amount;
  }
  return sum;
}

/// Months until the goal at the monthly contribution; `0` when reached,
/// `null` without a contribution.
int? monthsToGoal(SavingsAccount s, int balance) {
  final left = s.goalAmount - balance;
  if (left <= 0) return 0;
  final m = s.monthlyContribution;
  if (m == null || m <= 0) return null;
  return (left + m - 1) ~/ m;
}

// ── Pending operations (D-039) ──────────────────────────────────────────

typedef PendingItem = ({BudgetItem item, DateTime due, int remaining});

/// The earliest unpaid occurrence of each active item of [b], when it is
/// overdue (inside the period) or due within [days] days of [today].
List<PendingItem> pendingItems(
  FinanceData d,
  Budget b,
  DateTime today, {
  int days = 7,
}) {
  final t = dateOnly(today);
  final horizon = DateTime(t.year, t.month, t.day + days);
  final out = <PendingItem>[];
  for (final item in d.itemsOf(b.id)) {
    if (!item.isActive) continue;
    final dates = occurrenceDates(item.spec, b);
    final spent = itemSpent(d, item, b);
    for (var k = 0; k < dates.length; k++) {
      final due = dates[k];
      final covered = item.plannedAmount * (k + 1);
      if (spent >= covered) continue;
      if (due != null && !due.isAfter(horizon)) {
        out.add((item: item, due: due, remaining: covered - spent));
      }
      break;
    }
  }
  out.sort((a, b) => a.due.compareTo(b.due));
  return out;
}

/// Next unpaid dated occurrence on or after [today] (`Next: Rent · May 15`).
PendingItem? nextDue(FinanceData d, Budget b, DateTime today) {
  final t = dateOnly(today);
  final all = pendingItems(d, b, today, days: b.days + 31);
  return all.where((p) => !p.due.isBefore(t)).firstOrNull;
}

// ── Wizard (§3.3) ───────────────────────────────────────────────────────

enum ItemBadge {
  suggested('Suggested'),
  recurring('Recurring'),
  linked('Linked');

  const ItemBadge(this.label);
  final String label;
}

String _norm(String s) => s.trim().toLowerCase();

/// Badges of a wizard item: `Suggested` when its name is in 2+ of the 3
/// most recent budgets, `Recurring` when an item with that name has
/// transactions, `Linked` when tied to a debt or savings account.
Set<ItemBadge> itemBadges(FinanceData d, ItemSpec spec) {
  final name = _norm(spec.name);
  final recent = d.budgets.take(3);
  var seen = 0;
  for (final b in recent) {
    if (d.itemsOf(b.id).any((i) => _norm(i.name) == name)) seen++;
  }
  final withTx = {
    for (final t in d.transactions)
      if (t.budgetItemId != null) t.budgetItemId!,
  };
  final recurring = d.items.any(
    (i) => _norm(i.name) == name && withTx.contains(i.id),
  );
  return {
    if (seen >= 2) ItemBadge.suggested,
    if (recurring) ItemBadge.recurring,
    if (spec.debtId != null || spec.savingsId != null) ItemBadge.linked,
  };
}

/// `amount × (100 + pct) / 100`, rounded half up.
int adjustAmount(int amount, int pct) => (amount * (100 + pct) + 50) ~/ 100;

/// Items of [source] for a duplicate, amounts adjusted by [pct] %. Debt
/// installments are left out (step 4 recomputes them).
List<ItemSpec> duplicateItems(FinanceData d, Budget source, {int pct = 0}) => [
  for (final i in d.itemsOf(source.id))
    if (i.spec.debtId == null)
      i.spec.copyWith(plannedAmount: adjustAmount(i.plannedAmount, pct)),
];

/// Savings accounts with a monthly contribution as `Linked` items (D-040).
List<ItemSpec> savingsItems(FinanceData d, String categoryId) => [
  for (final s in d.savings)
    if ((s.monthlyContribution ?? 0) > 0)
      ItemSpec(
        name: s.name,
        categoryId: categoryId,
        plannedAmount: s.monthlyContribution!,
        savingsId: s.id,
      ),
];

/// A debt installment due in the period (wizard step 4).
typedef DebtInstallment = ({
  Debt debt,
  int amount,
  int? dueDay,
  int? capital,
  int? interest,
  int balance,
});

/// Installments of active debts due in [period] (D-040): credit cards
/// (minimum payment) and bank loans (next schedule row). Personal loans are
/// informal and never listed.
List<DebtInstallment> debtInstallments(FinanceData d, Period period) {
  final out = <DebtInstallment>[];
  for (final debt in d.debts) {
    if (!debt.isActive) continue;
    final balance = debtBalance(d, debt);
    if (balance <= 0) continue;
    switch (debt.kind) {
      case DebtKind.creditCard:
        final day = debt.dueDay;
        final min = debt.minPayment ?? 0;
        if (day == null || min <= 0) continue;
        final due = nextDayOfMonth(day, period.start);
        if (due.isAfter(period.end)) continue;
        out.add((
          debt: debt,
          amount: min > balance ? balance : min,
          dueDay: day,
          capital: null,
          interest: null,
          balance: balance,
        ));
      case DebtKind.bankLoan:
        final next = loanProgress(d, debt).next;
        if (next == null) continue;
        out.add((
          debt: debt,
          amount: next.payment,
          dueDay: debt.originationDate?.day,
          capital: next.capital,
          interest: next.interest,
          balance: balance,
        ));
      case DebtKind.personalLoan:
        continue;
    }
  }
  return out;
}

/// Planned total per category (Review step, allocation bars).
Map<String, int> allocationByCategory(Iterable<ItemSpec> specs, Budget b) {
  final out = <String, int>{};
  for (final s in specs) {
    if (!s.isActive) continue;
    out[s.categoryId] = (out[s.categoryId] ?? 0) + periodPlanned(s, b);
  }
  return out;
}
