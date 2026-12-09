// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Decrypted in-memory snapshot of every Finance record.
library;

import 'package:flutter/foundation.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';

@immutable
class FinanceData {
  const FinanceData({
    this.categories = const [],
    this.budgets = const [],
    this.items = const [],
    this.transactions = const [],
    this.debts = const [],
    this.savings = const [],
    this.methods = const [],
    this.templates = const [],
  });

  factory FinanceData.of(Iterable<FinanceEntity> records) {
    final categories = <FinanceCategory>[];
    final budgets = <Budget>[];
    final items = <BudgetItem>[];
    final transactions = <FinanceTransaction>[];
    final debts = <Debt>[];
    final savings = <SavingsAccount>[];
    final methods = <PaymentMethod>[];
    final templates = <BudgetTemplate>[];
    for (final r in records) {
      switch (r) {
        case FinanceCategory():
          categories.add(r);
        case Budget():
          budgets.add(r);
        case BudgetItem():
          items.add(r);
        case FinanceTransaction():
          transactions.add(r);
        case Debt():
          debts.add(r);
        case SavingsAccount():
          savings.add(r);
        case PaymentMethod():
          methods.add(r);
        case BudgetTemplate():
          templates.add(r);
      }
    }
    int byCreated(FinanceEntity a, FinanceEntity b) =>
        a.createdAt.compareTo(b.createdAt);
    categories.sort(byCreated);
    budgets.sort((a, b) => b.startDate.compareTo(a.startDate));
    items.sort((a, b) {
      final o = a.sortOrder.compareTo(b.sortOrder);
      return o != 0 ? o : byCreated(a, b);
    });
    transactions.sort((a, b) {
      final d = b.date.compareTo(a.date);
      return d != 0 ? d : b.createdAt.compareTo(a.createdAt);
    });
    debts.sort(byCreated);
    savings.sort(byCreated);
    methods.sort(byCreated);
    templates.sort(byCreated);
    return FinanceData(
      categories: categories,
      budgets: budgets,
      items: items,
      transactions: transactions,
      debts: debts,
      savings: savings,
      methods: methods,
      templates: templates,
    );
  }

  final List<FinanceCategory> categories;

  /// Newest period first.
  final List<Budget> budgets;
  final List<BudgetItem> items;

  /// Newest date first.
  final List<FinanceTransaction> transactions;
  final List<Debt> debts;
  final List<SavingsAccount> savings;
  final List<PaymentMethod> methods;
  final List<BudgetTemplate> templates;

  bool get isEmpty =>
      budgets.isEmpty &&
      transactions.isEmpty &&
      debts.isEmpty &&
      savings.isEmpty;

  List<FinanceEntity> get all => [
    ...categories,
    ...budgets,
    ...items,
    ...transactions,
    ...debts,
    ...savings,
    ...methods,
    ...templates,
  ];

  FinanceData upsert(Iterable<FinanceEntity> changed) {
    final byId = {for (final r in all) r.id: r};
    for (final r in changed) {
      byId[r.id] = r;
    }
    return FinanceData.of(byId.values);
  }

  FinanceData remove(Iterable<String> ids) {
    final gone = ids.toSet();
    return FinanceData.of(all.where((r) => !gone.contains(r.id)));
  }

  FinanceCategory? category(String id) =>
      categories.where((c) => c.id == id).firstOrNull;
  FinanceCategory? categoryNamed(String name) => categories
      .where((c) => c.name.toLowerCase() == name.trim().toLowerCase())
      .firstOrNull;
  Budget? budget(String id) => budgets.where((b) => b.id == id).firstOrNull;
  BudgetItem? item(String id) => items.where((i) => i.id == id).firstOrNull;
  FinanceTransaction? transaction(String id) =>
      transactions.where((t) => t.id == id).firstOrNull;
  Debt? debt(String id) => debts.where((d) => d.id == id).firstOrNull;
  SavingsAccount? savingsAccount(String id) =>
      savings.where((s) => s.id == id).firstOrNull;
  PaymentMethod? method(String id) =>
      methods.where((m) => m.id == id).firstOrNull;

  List<BudgetItem> itemsOf(String budgetId) => [
    for (final i in items)
      if (i.budgetId == budgetId) i,
  ];

  List<FinanceTransaction> transactionsOfDebt(String debtId) => [
    for (final t in transactions)
      if (t.debtId == debtId) t,
  ];

  List<FinanceTransaction> transactionsOfSavings(String savingsId) => [
    for (final t in transactions)
      if (t.savingsId == savingsId) t,
  ];
}
