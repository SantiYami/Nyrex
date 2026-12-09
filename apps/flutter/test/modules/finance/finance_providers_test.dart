// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/finance/data/finance_repository.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;
  final now = DateTime(2026, 5, 7, 10);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        financeClockProvider.overrideWithValue(() => now),
      ],
    );
    await container
        .read(workspaceLockStateProvider.notifier)
        .setup('correct horse battery');
    await container.read(financeStateProvider.future);
    await container.read(taskLinksProvider.future);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  FinanceState finance() => container.read(financeStateProvider.notifier);

  Budget draft({
    String id = 'b-may',
    DateTime? start,
    DateTime? end,
    int income = 300000,
  }) => Budget(
    id: id,
    name: 'May 2026',
    periodType: PeriodType.monthly,
    startDate: start ?? DateTime(2026, 5, 1),
    endDate: end ?? DateTime(2026, 5, 31),
    currency: 'USD',
    expectedIncome: income,
    createdAt: now,
  );

  String cat(String name) => finance().data.categoryNamed(name)!.id;

  test('categories are seeded once', () async {
    expect(finance().data.categories.map((c) => c.name), [
      'Housing',
      'Food',
      'Transport',
      'SaaS',
      'Entertainment',
      'Health',
      'Other',
      'Salary',
    ]);
    container.invalidate(financeStateProvider);
    await container.read(financeStateProvider.future);
    expect(finance().data.categories, hasLength(8));
  });

  test('wizard writes budget + items atomically; nothing before', () async {
    final before = await db.getActiveFinanceRecords();
    final b = await finance().createBudget(draft(), [
      ItemSpec(name: 'Rent', categoryId: cat('Housing'), plannedAmount: 120000),
      ItemSpec(
        name: 'Gym',
        categoryId: cat('Health'),
        plannedAmount: 3000,
        isActive: false,
      ),
      ItemSpec(name: '  ', categoryId: cat('Other'), plannedAmount: 1),
    ], saveAsTemplate: true);
    final after = await db.getActiveFinanceRecords();
    // budget + 2 items + template (blank names are dropped).
    expect(after.length - before.length, 4);
    expect(finance().data.itemsOf(b.id).map((i) => i.name), ['Rent', 'Gym']);
    expect(finance().data.templates.single.items, hasLength(2));
    expect(container.read(currentBudgetOfProvider)!.id, b.id);
    expect(budgetPlanned(finance().data, b), 120000);
  });

  test('no finance content is readable in SQLite (§7.6, D-040)', () async {
    final b = await finance().createBudget(draft(), [
      ItemSpec(
        name: 'Secret Rent',
        categoryId: cat('Housing'),
        plannedAmount: 1,
      ),
    ]);
    await finance().addPaymentMethod('Visa 4111 1111 1111 4521');
    for (final row in await db.getActiveFinanceRecords()) {
      final text = utf8.decode(row.payload, allowMalformed: true);
      expect(text, isNot(contains('Secret')));
      expect(text, isNot(contains('May 2026')));
      expect(text, isNot(contains('4521')));
    }
    expect(finance().data.methods.single.label, 'Visa 4521');
    expect(finance().data.budget(b.id)!.name, 'May 2026');
  });

  test('overlapping budget closes the older one (D-036)', () async {
    final may = await finance().createBudget(draft(), const []);
    final june = await finance().createBudget(
      draft(
        id: 'b-jun',
        start: DateTime(2026, 6, 1),
        end: DateTime(2026, 6, 30),
      ),
      const [],
    );
    expect(finance().data.budget(may.id)!.isActive, isTrue);
    final mid = await finance().createBudget(
      draft(
        id: 'b-mid',
        start: DateTime(2026, 5, 15),
        end: DateTime(2026, 6, 14),
      ),
      const [],
    );
    expect(finance().data.budget(may.id)!.isActive, isFalse);
    expect(finance().data.budget(june.id)!.isActive, isFalse);
    expect(finance().data.budget(mid.id)!.isActive, isTrue);
    await finance().reopenBudget(may.id);
    expect(finance().data.budget(mid.id)!.isActive, isFalse);
  });

  test('a transaction updates spent; delete + Undo restores links', () async {
    final b = await finance().createBudget(draft(), [
      ItemSpec(name: 'Food', categoryId: cat('Food'), plannedAmount: 60000),
    ]);
    final item = finance().data.itemsOf(b.id).single;
    final tx = await finance().saveTransaction(
      FinanceTransaction(
        id: newFinanceId(),
        amount: -4500,
        currency: 'USD',
        date: DateTime(2026, 5, 7),
        categoryId: item.categoryId,
        budgetItemId: item.id,
        createdAt: now,
      ),
    );
    expect(itemSpent(finance().data, item, b), 4500);
    expect(container.read(financeFlashProvider).ids, contains(item.id));
    await container.read(taskLinksProvider.notifier).addRows([
      EntityLink(
        sourceType: LinkType.financeTransaction,
        sourceId: tx.id,
        targetType: LinkType.note,
        targetId: 'note-1',
      ),
    ]);
    final batch = await finance().delete([tx.id]);
    expect(finance().data.transactions, isEmpty);
    expect(
      container.read(linksOfEntityProvider(LinkType.financeTransaction, tx.id)),
      isEmpty,
    );
    await finance().restore(batch);
    expect(itemSpent(finance().data, item, b), 4500);
    expect(
      container.read(linksOfEntityProvider(LinkType.financeTransaction, tx.id)),
      [(type: LinkType.note, id: 'note-1')],
    );
  });

  test('deleting a budget takes its items; Undo brings both back', () async {
    final b = await finance().createBudget(draft(), [
      ItemSpec(name: 'Rent', categoryId: cat('Housing'), plannedAmount: 1),
    ]);
    final batch = await finance().delete([b.id]);
    expect(finance().data.budgets, isEmpty);
    expect(finance().data.items, isEmpty);
    expect(container.read(currentBudgetOfProvider), isNull);
    await finance().restore(batch);
    expect(finance().data.itemsOf(b.id), hasLength(1));
  });

  test('locking drops decrypted finance data', () async {
    await finance().createBudget(draft(), const []);
    container.read(workspaceLockStateProvider.notifier).lock();
    final data = await container.read(financeStateProvider.future);
    expect(data.budgets, isEmpty);
    expect(data.categories, isEmpty);
  });

  test('debt notes and status', () async {
    final loan = Debt(
      id: newFinanceId(),
      name: 'Ana',
      kind: DebtKind.personalLoan,
      currency: 'USD',
      createdAt: now,
      originalAmount: 50000,
    );
    await finance().saveDebt(loan);
    await finance().addDebtNote(loan.id, 'No rush');
    await finance().setDebtStatus(loan.id, DebtStatus.paid);
    final saved = finance().data.debt(loan.id)!;
    expect(saved.log.single.text, 'No rush');
    expect(saved.log.single.date, DateTime(2026, 5, 7));
    expect(saved.status, DebtStatus.paid);
  });
}
