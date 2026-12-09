// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/domain/money.dart';

final _t0 = DateTime(2026, 5, 1);

Budget _budget({
  String id = 'b1',
  DateTime? start,
  DateTime? end,
  int income = 300000,
  BudgetStatus status = BudgetStatus.active,
}) => Budget(
  id: id,
  name: 'May 2026',
  periodType: PeriodType.monthly,
  startDate: start ?? DateTime(2026, 5, 1),
  endDate: end ?? DateTime(2026, 5, 31),
  currency: 'USD',
  expectedIncome: income,
  status: status,
  createdAt: _t0,
);

BudgetItem _item(
  String id,
  int amount, {
  String budgetId = 'b1',
  ItemFrequency freq = ItemFrequency.monthly,
  int? dueDay,
  bool active = true,
}) => BudgetItem(
  id: id,
  budgetId: budgetId,
  spec: ItemSpec(
    name: id,
    categoryId: 'c',
    plannedAmount: amount,
    frequency: freq,
    dueDay: dueDay,
    isActive: active,
  ),
  createdAt: _t0,
);

FinanceTransaction _tx(
  String id,
  int amount,
  DateTime date, {
  String? item,
  String? debt,
  DebtEffect? effect,
  int? capital,
  String? savings,
}) => FinanceTransaction(
  id: id,
  amount: amount,
  currency: 'USD',
  date: date,
  categoryId: 'c',
  budgetItemId: item,
  debtId: debt,
  debtEffect: effect,
  capitalPart: capital,
  savingsId: savings,
  createdAt: _t0,
);

void main() {
  group('money', () {
    test('parses user input into minor units', () {
      expect(parseMinor('45', 'USD'), 4500);
      expect(parseMinor('45.5', 'USD'), 4550);
      expect(parseMinor('45,50', 'USD'), 4550);
      expect(parseMinor('1,234.56', 'USD'), 123456);
      expect(parseMinor('1.234,56', 'EUR'), 123456);
      expect(parseMinor('1,234', 'USD'), 123400);
      expect(parseMinor(r'$12', 'USD'), 1200);
      expect(parseMinor('1000', 'JPY'), 1000);
      expect(parseMinor('abc', 'USD'), isNull);
      expect(parseMinor('1.2345', 'USD'), isNull);
      expect(parseMinor('', 'USD'), isNull);
    });

    test('formats minor units without floating point', () {
      expect(formatMinor(123456, 'USD', locale: 'en'), r'$1,234.56');
      expect(formatMinor(-4500, 'USD', locale: 'en'), r'-$45.00');
      expect(formatMinor(1000, 'USD', signed: true, locale: 'en'), r'+$10.00');
      expect(formatMinor(5000, 'USD', compact: true, locale: 'en'), r'$50');
      expect(formatMinor(1500, 'JPY', locale: 'en'), '¥1,500');
      expect(minorToInput(4505, 'USD'), '45.05');
    });

    test('percent and basis points', () {
      expect(percentOf(62, 100), 62);
      expect(percentOf(1, 3), 33);
      expect(parseBp('12.5'), 1250);
      expect(parseBp('0'), 0);
      expect(parseBp('x'), isNull);
      expect(formatBp(1250), '12.5%');
      expect(formatBp(2400), '24%');
    });

    test('payment method labels keep the last 4 digits only', () {
      expect(sanitizeMethodLabel('Visa 4111 1111 1111 4521'), 'Visa 4521');
      expect(sanitizeMethodLabel('Debit Card · 4521'), 'Debit Card · 4521');
    });
  });

  group('health §4.3 edges', () {
    // income 10000 → 89.99 % = 8999, 90 % = 9000, 100 % = 10000,
    // 100.01 % = 10001.
    test('89.99 % is healthy', () {
      expect(budgetHealth(8999, 10000), BudgetHealth.healthy);
    });
    test('90 % is tight', () {
      expect(budgetHealth(9000, 10000), BudgetHealth.tight);
    });
    test('100 % is tight', () {
      expect(budgetHealth(10000, 10000), BudgetHealth.tight);
    });
    test('100.01 % is a deficit', () {
      expect(budgetHealth(10001, 10000), BudgetHealth.deficit);
    });
    test('item progress §4.2', () {
      expect(itemProgress(79, 100), ProgressLevel.ok);
      expect(itemProgress(80, 100), ProgressLevel.warning);
      expect(itemProgress(100, 100), ProgressLevel.warning);
      expect(itemProgress(101, 100), ProgressLevel.over);
    });
  });

  group('occurrences D-038', () {
    final may = _budget();
    test('weekly = ceil(days / 7)', () {
      final spec = _item('w', 5000, freq: ItemFrequency.weekly).spec;
      expect(occurrenceDates(spec, may), hasLength(5));
      expect(periodPlanned(spec, may), 25000);
    });
    test('monthly counts each due day in the period', () {
      final twoMonths = _budget(
        start: DateTime(2026, 5, 10),
        end: DateTime(2026, 7, 5),
      );
      final spec = _item('m', 100, dueDay: 15).spec;
      expect(occurrenceDates(spec, twoMonths), [
        DateTime(2026, 5, 15),
        DateTime(2026, 6, 15),
      ]);
      expect(periodPlanned(_item('m', 100).spec, twoMonths), 100);
    });
    test('due day 31 is clamped to short months', () {
      final feb = _budget(
        start: DateTime(2026, 2, 1),
        end: DateTime(2026, 2, 28),
      );
      expect(occurrenceDates(_item('r', 1, dueDay: 31).spec, feb), [
        DateTime(2026, 2, 28),
      ]);
    });
    test('bi-weekly period skips a monthly item outside it', () {
      final bw = _budget(
        start: DateTime(2026, 5, 1),
        end: DateTime(2026, 5, 14),
      );
      expect(occurrenceDates(_item('r', 1, dueDay: 20).spec, bw), isEmpty);
      expect(periodPlanned(_item('r', 1, dueDay: 20).spec, bw), 0);
    });
  });

  group('budget totals', () {
    test('spent, planned, pending and next due', () {
      final b = _budget();
      final data = FinanceData.of([
        b,
        _item('rent', 120000, dueDay: 5),
        _item('food', 60000),
        _item('gym', 3000, dueDay: 20, active: false),
        _tx('t1', -45000, DateTime(2026, 5, 3), item: 'food'),
        _tx('t2', -2000, DateTime(2026, 4, 30), item: 'food'), // outside
        _tx('t3', 250000, DateTime(2026, 5, 1)), // income
      ]);
      expect(itemSpent(data, data.item('food')!, b), 45000);
      expect(budgetSpent(data, b), 45000);
      expect(budgetPlanned(data, b), 180000);
      final pending = pendingItems(data, b, DateTime(2026, 5, 2));
      expect(pending.map((p) => p.item.id), ['rent']);
      expect(nextDue(data, b, DateTime(2026, 5, 2))!.due, DateTime(2026, 5, 5));
      // Paid rent disappears.
      final paid = data.upsert([
        _tx('t4', -120000, DateTime(2026, 5, 5), item: 'rent'),
      ]);
      expect(pendingItems(paid, b, DateTime(2026, 5, 2)), isEmpty);
    });

    test('overdue occurrences inside the period stay pending', () {
      final b = _budget();
      final data = FinanceData.of([b, _item('rent', 100, dueDay: 5)]);
      final p = pendingItems(data, b, DateTime(2026, 5, 20)).single;
      expect(p.due, DateTime(2026, 5, 5));
      expect(p.remaining, 100);
    });

    test('current budget and overlap closing D-036', () {
      final may = _budget();
      final june = _budget(
        id: 'b2',
        start: DateTime(2026, 6, 1),
        end: DateTime(2026, 6, 30),
      );
      final data = FinanceData.of([may, june]);
      expect(currentBudget(data, DateTime(2026, 6, 3))!.id, 'b2');
      expect(currentBudget(data, DateTime(2026, 5, 3))!.id, 'b1');
      expect(
        currentBudget(data, DateTime(2026, 6, 3), selectedId: 'b1')!.id,
        'b1',
      );
      final mid = _budget(
        id: 'b3',
        start: DateTime(2026, 5, 15),
        end: DateTime(2026, 6, 14),
      );
      expect(budgetsClosedBy(data, mid).map((b) => b.id), {'b1', 'b2'});
    });
  });

  group('amortization §4.4', () {
    test('matches the reference French schedule', () {
      // 10,000.00 at 12 % for 12 months → 888.49 / month.
      final rows = amortization(1000000, 1200, 12);
      expect(frenchInstallment(1000000, 1200, 12), 88849);
      expect(rows, hasLength(12));
      expect(rows.first.interest, 10000);
      expect(rows.first.capital, 78849);
      expect(rows.first.balance, 921151);
      expect(rows[1].interest, 9212);
      expect(rows.last.balance, 0);
      final capital = rows.fold<int>(0, (s, r) => s + r.capital);
      expect(capital, 1000000);
      expect((rows.last.payment - 88849).abs(), lessThan(12));
    });

    test('zero interest splits evenly', () {
      final rows = amortization(100000, 0, 3);
      expect(rows.map((r) => r.payment), [33334, 33334, 33332]);
    });

    test('loan progress counts payments', () {
      final loan = Debt(
        id: 'l',
        name: 'Car',
        kind: DebtKind.bankLoan,
        currency: 'USD',
        createdAt: _t0,
        originalAmount: 1000000,
        interestBp: 1200,
        totalInstallments: 12,
        originationDate: DateTime(2026, 1, 10),
      );
      final data = FinanceData.of([
        loan,
        _tx(
          'p1',
          -88849,
          DateTime(2026, 2, 10),
          debt: 'l',
          effect: DebtEffect.payment,
          capital: 78849,
        ),
      ]);
      final p = loanProgress(data, loan);
      expect(p.paid, 1);
      expect(p.next!.index, 2);
      expect(p.next!.date, DateTime(2026, 3, 10));
      expect(debtBalance(data, loan), 921151);
      final inst = debtInstallments(data, (
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31),
      ));
      expect(inst.single.capital, 79637);
      expect(inst.single.dueDay, 10);
    });
  });

  group('debts', () {
    test('credit card balance = opening + charges − payments D-037', () {
      final card = Debt(
        id: 'cc',
        name: 'Visa',
        kind: DebtKind.creditCard,
        currency: 'USD',
        createdAt: _t0,
        creditLimit: 1000000,
        openingBalance: 300000,
        cutoffDay: 25,
        dueDay: 10,
        minPayment: 5000,
      );
      final data = FinanceData.of([
        card,
        _tx('c1', -4000, _t0, debt: 'cc', effect: DebtEffect.charge),
        _tx('p1', -24000, _t0, debt: 'cc', effect: DebtEffect.payment),
      ]);
      expect(debtBalance(data, card), 280000);
      expect(utilizationLevel(280000, 1000000), ProgressLevel.ok);
      expect(utilizationLevel(300000, 1000000), ProgressLevel.warning);
      expect(utilizationLevel(700001, 1000000), ProgressLevel.over);
      final dates = cardDates(card, DateTime(2026, 5, 26))!;
      expect(dates.cutoff, DateTime(2026, 6, 25));
      expect(dates.due, DateTime(2026, 7, 10));
      expect(
        debtInstallments(data, (
          start: DateTime(2026, 5, 1),
          end: DateTime(2026, 5, 31),
        )).single.amount,
        5000,
      );
    });

    test('personal loans are never pre-loaded', () {
      final loan = Debt(
        id: 'p',
        name: 'Ana',
        kind: DebtKind.personalLoan,
        currency: 'USD',
        createdAt: _t0,
        originalAmount: 50000,
      );
      final data = FinanceData.of([
        loan,
        _tx('x', -20000, _t0, debt: 'p', effect: DebtEffect.payment),
      ]);
      expect(debtBalance(data, loan), 30000);
      expect(
        debtInstallments(data, (start: _t0, end: DateTime(2026, 5, 31))),
        isEmpty,
      );
    });
  });

  group('savings and wizard', () {
    test('goal estimate', () {
      final s = SavingsAccount(
        id: 's',
        name: 'Emergency',
        currency: 'USD',
        goalAmount: 100000,
        monthlyContribution: 15000,
        createdAt: _t0,
      );
      final data = FinanceData.of([s, _tx('c', -10000, _t0, savings: 's')]);
      expect(savingsBalance(data, s), 10000);
      expect(monthsToGoal(s, 10000), 6);
      expect(monthsToGoal(s, 100000), 0);
      expect(savingsItems(data, 'other').single.savingsId, 's');
    });

    test('duplicate adjusts amounts and badges mark history', () {
      final april = _budget(
        id: 'a',
        start: DateTime(2026, 4, 1),
        end: DateTime(2026, 4, 30),
      );
      final may = _budget();
      final data = FinanceData.of([
        april,
        may,
        _item('Rent', 100000, budgetId: 'a'),
        _item('Rent2', 100000),
        BudgetItem(
          id: 'r2',
          budgetId: 'b1',
          spec: const ItemSpec(
            name: 'rent',
            categoryId: 'c',
            plannedAmount: 100000,
          ),
          createdAt: _t0,
        ),
        _tx('t', -1000, DateTime(2026, 4, 2), item: 'Rent'),
      ]);
      final dup = duplicateItems(data, april, pct: 3);
      expect(dup.single.plannedAmount, 103000);
      expect(itemBadges(data, dup.single), {
        ItemBadge.suggested,
        ItemBadge.recurring,
      });
      expect(adjustAmount(999, 3), 1029);
    });
  });
}
