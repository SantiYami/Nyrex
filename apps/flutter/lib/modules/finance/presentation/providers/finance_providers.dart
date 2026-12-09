// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Finance state (`modules/finance.md`). Watches the Workspace Lock: when it
/// locks, the decrypted snapshot is dropped and open overlays close.
library;

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/core/sync/workspace_revision.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/tokens/colors.dart';
import 'package:nyrex/modules/finance/data/finance_repository.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'finance_providers.g.dart';

SecretKey _requireKey(Ref ref) {
  final key = ref.read(workspaceLockStateProvider);
  if (key == null) throw StateError('Workspace is locked');
  return key;
}

/// Current time; overridden in tests.
@Riverpod(keepAlive: true)
DateTime Function() financeClock(Ref ref) => DateTime.now;

/// What one delete removed, so one Undo restores it.
typedef FinanceDeleteBatch = ({
  List<FinanceEntity> records,
  List<EntityLink> links,
});

@Riverpod(keepAlive: true)
class FinanceState extends _$FinanceState {
  @override
  Future<FinanceData> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const FinanceData();
    final repo = ref.read(financeRepositoryProvider);
    var records = await repo.loadAll(key);
    if (await repo.countAll('category') == 0) {
      final seeded = _seedCategories();
      await repo.save(seeded, key);
      records = [...records, ...seeded];
    }
    return FinanceData.of(records);
  }

  FinanceRepository get _repo => ref.read(financeRepositoryProvider);
  DateTime _now() => ref.read(financeClockProvider)();
  FinanceData get data => state.value ?? const FinanceData();

  List<FinanceCategory> _seedCategories() {
    final now = _now();
    return [
      for (final (i, (name, icon, kind)) in kSeedCategories.indexed)
        FinanceCategory(
          id: newFinanceId(),
          name: name,
          icon: icon,
          colorIndex: i % kTagPalette.length,
          kind: kind,
          // Keeps the seeded order stable.
          createdAt: now.add(Duration(milliseconds: i)),
        ),
    ];
  }

  Future<void> _save(Iterable<FinanceEntity> records) async {
    final list = records.toList();
    await _repo.save(list, _requireKey(ref));
    state = AsyncData(data.upsert(list));
  }

  // ── Budgets ───────────────────────────────────────────────────────────

  /// Wizard `Create Budget` (§3.3, §7.2): budget, items, closed overlapping
  /// budgets (D-036) and the optional template in one transaction.
  Future<Budget> createBudget(
    Budget budget,
    List<ItemSpec> specs, {
    bool saveAsTemplate = false,
  }) async {
    final now = _now();
    final active = specs.where((s) => s.name.trim().isNotEmpty).toList();
    final template = saveAsTemplate
        ? BudgetTemplate(
            id: newFinanceId(),
            name: budget.name,
            currency: budget.currency,
            periodType: budget.periodType,
            items: [
              for (final s in active)
                if (s.debtId == null) s,
            ],
            createdAt: now,
          )
        : null;
    final saved = Budget(
      id: budget.id,
      name: budget.name,
      periodType: budget.periodType,
      startDate: budget.startDate,
      endDate: budget.endDate,
      currency: budget.currency,
      expectedIncome: budget.expectedIncome,
      incomeSource: budget.incomeSource,
      templateId: template?.id ?? budget.templateId,
      createdAt: now,
    );
    await _save([
      ?template,
      saved,
      for (final b in budgetsClosedBy(data, saved))
        b.copyWith(status: BudgetStatus.closed),
      for (final (i, s) in active.indexed)
        BudgetItem(
          id: newFinanceId(),
          budgetId: saved.id,
          spec: s,
          sortOrder: i,
          createdAt: now,
        ),
    ]);
    ref.read(selectedBudgetProvider.notifier).select(saved.id);
    return saved;
  }

  /// Reopening closes the overlapping active budgets (D-036).
  Future<void> reopenBudget(String id) async {
    final b = data.budget(id);
    if (b == null) return;
    final reopened = b.copyWith(status: BudgetStatus.active);
    await _save([
      reopened,
      for (final o in budgetsClosedBy(data, reopened))
        o.copyWith(status: BudgetStatus.closed),
    ]);
  }

  Future<void> closeBudget(String id) async {
    final b = data.budget(id);
    if (b == null) return;
    await _save([b.copyWith(status: BudgetStatus.closed)]);
  }

  // ── Items ─────────────────────────────────────────────────────────────

  Future<BudgetItem> addItem(String budgetId, ItemSpec spec) async {
    var order = 0;
    for (final i in data.itemsOf(budgetId)) {
      if (i.sortOrder >= order) order = i.sortOrder + 1;
    }
    final item = BudgetItem(
      id: newFinanceId(),
      budgetId: budgetId,
      spec: spec,
      sortOrder: order,
      createdAt: _now(),
    );
    await _save([item]);
    return item;
  }

  Future<void> saveItem(BudgetItem item) => _save([item]);

  Future<void> setItemActive(String id, bool active) async {
    final i = data.item(id);
    if (i == null) return;
    await _save([i.withSpec(i.spec.copyWith(isActive: active))]);
  }

  // ── Transactions ──────────────────────────────────────────────────────

  Future<FinanceTransaction> saveTransaction(FinanceTransaction tx) async {
    await _save([tx]);
    ref.read(financeFlashProvider.notifier).flash({
      tx.id,
      ?tx.budgetItemId,
      ?tx.debtId,
      ?tx.savingsId,
    });
    return tx;
  }

  // ── Debts ─────────────────────────────────────────────────────────────

  Future<void> saveDebt(Debt debt) => _save([debt]);

  Future<void> setDebtStatus(String id, DebtStatus status) async {
    final d = data.debt(id);
    if (d == null) return;
    await _save([d.copyWith(status: status)]);
  }

  Future<void> addDebtNote(String id, String text) async {
    final d = data.debt(id);
    if (d == null || text.trim().isEmpty) return;
    final now = _now();
    await _save([
      d.copyWith(
        log: [
          (date: DateTime(now.year, now.month, now.day), text: text.trim()),
          ...d.log,
        ],
      ),
    ]);
  }

  // ── Savings, categories, payment methods ──────────────────────────────

  Future<void> saveSavings(SavingsAccount s) => _save([s]);

  Future<FinanceCategory> createCategory(
    String name, {
    CategoryKind kind = CategoryKind.expense,
  }) async {
    final existing = data.categoryNamed(name);
    if (existing != null) return existing;
    final count = await _repo.countAll('category');
    final c = FinanceCategory(
      id: newFinanceId(),
      name: name.trim(),
      icon: kind == CategoryKind.income ? 'salary' : 'other',
      colorIndex: count % kTagPalette.length,
      kind: kind,
      createdAt: _now(),
    );
    await _save([c]);
    return c;
  }

  Future<PaymentMethod> addPaymentMethod(String label) async {
    final m = PaymentMethod(
      id: newFinanceId(),
      label: sanitizeMethodLabel(label),
      createdAt: _now(),
    );
    await _save([m]);
    return m;
  }

  // ── Delete + Undo ─────────────────────────────────────────────────────

  /// Soft-deletes [ids]. Deleting a budget takes its items; deleting a debt
  /// or savings account keeps its transactions (history).
  Future<FinanceDeleteBatch> delete(Iterable<String> ids) async {
    final records = <FinanceEntity>[];
    for (final id in ids) {
      final e = data.all.where((r) => r.id == id).firstOrNull;
      if (e == null) continue;
      records.add(e);
      if (e is Budget) records.addAll(data.itemsOf(e.id));
    }
    final links = await _repo.delete(records);
    state = AsyncData(data.remove(records.map((r) => r.id)));
    final linkStore = ref.read(taskLinksProvider.notifier);
    for (final r in records) {
      final type = financeLinkType(r);
      if (type != null) linkStore.forgetEntity(type, r.id);
    }
    if (records.any((r) => r.id == ref.read(selectedBudgetProvider))) {
      ref.read(selectedBudgetProvider.notifier).select(null);
    }
    return (records: records, links: links);
  }

  Future<void> restore(FinanceDeleteBatch batch) async {
    await _repo.restore(batch.records, links: batch.links);
    state = AsyncData(data.upsert(batch.records));
    if (batch.links.isNotEmpty) {
      ref.invalidate(taskLinksProvider);
      await ref.read(taskLinksProvider.future);
    }
  }
}

// ── UI state ────────────────────────────────────────────────────────────

/// Budget picked in the sidebar selector; `null` = automatic (D-036).
@Riverpod(keepAlive: true)
class SelectedBudget extends _$SelectedBudget {
  @override
  String? build() {
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void select(String? id) => state = id;
}

/// Budget shown by the dashboard, Items and Home.
@riverpod
Budget? currentBudgetOf(Ref ref) {
  final data = ref.watch(financeStateProvider).value;
  if (data == null) return null;
  return currentBudget(
    data,
    ref.watch(financeClockProvider)(),
    selectedId: ref.watch(selectedBudgetProvider),
  );
}

enum FinanceSection {
  dashboard('Dashboard'),
  items('Items'),
  debts('Debts'),
  savings('Savings'),
  transactions('Transactions');

  const FinanceSection(this.label);
  final String label;
}

@Riverpod(keepAlive: true)
class FinanceSectionState extends _$FinanceSectionState {
  @override
  FinanceSection build() => FinanceSection.dashboard;

  void show(FinanceSection s) {
    state = s;
    ref.read(selectedDebtProvider.notifier).open(null);
  }
}

/// Debt open in the detail view.
@Riverpod(keepAlive: true)
class SelectedDebt extends _$SelectedDebt {
  @override
  String? build() {
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void open(String? id) => state = id;
}

/// Sidebar search (filters items, debts, savings and transactions).
@Riverpod(keepAlive: true)
class FinanceSearch extends _$FinanceSearch {
  @override
  String build() => '';

  void set(String q) => state = q;
}

/// Ids whose numbers flash teal after a save (§3.4 feedback).
@Riverpod(keepAlive: true)
class FinanceFlash extends _$FinanceFlash {
  @override
  ({int tick, Set<String> ids}) build() => (tick: 0, ids: const {});

  void flash(Set<String> ids) =>
      state = (tick: state.tick + 1, ids: {...ids, 'budget'});
}
