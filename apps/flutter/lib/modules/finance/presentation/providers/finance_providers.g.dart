// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'finance_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Current time; overridden in tests.

@ProviderFor(financeClock)
final financeClockProvider = FinanceClockProvider._();

/// Current time; overridden in tests.

final class FinanceClockProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// Current time; overridden in tests.
  FinanceClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'financeClockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$financeClockHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return financeClock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$financeClockHash() => r'05a395c1b7ca75d5eb39687ed6d3bbbbe5c8d5b2';

@ProviderFor(FinanceState)
final financeStateProvider = FinanceStateProvider._();

final class FinanceStateProvider
    extends $AsyncNotifierProvider<FinanceState, FinanceData> {
  FinanceStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'financeStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$financeStateHash();

  @$internal
  @override
  FinanceState create() => FinanceState();
}

String _$financeStateHash() => r'85684fa1010346b23aecf584942170ce33307b59';

abstract class _$FinanceState extends $AsyncNotifier<FinanceData> {
  FutureOr<FinanceData> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<FinanceData>, FinanceData>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<FinanceData>, FinanceData>,
              AsyncValue<FinanceData>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Budget picked in the sidebar selector; `null` = automatic (D-036).

@ProviderFor(SelectedBudget)
final selectedBudgetProvider = SelectedBudgetProvider._();

/// Budget picked in the sidebar selector; `null` = automatic (D-036).
final class SelectedBudgetProvider
    extends $NotifierProvider<SelectedBudget, String?> {
  /// Budget picked in the sidebar selector; `null` = automatic (D-036).
  SelectedBudgetProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedBudgetProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedBudgetHash();

  @$internal
  @override
  SelectedBudget create() => SelectedBudget();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$selectedBudgetHash() => r'd2f578ea50788d0fe8cb7a0ccd3e9030e1e4b852';

/// Budget picked in the sidebar selector; `null` = automatic (D-036).

abstract class _$SelectedBudget extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Budget shown by the dashboard, Items and Home.

@ProviderFor(currentBudgetOf)
final currentBudgetOfProvider = CurrentBudgetOfProvider._();

/// Budget shown by the dashboard, Items and Home.

final class CurrentBudgetOfProvider
    extends $FunctionalProvider<Budget?, Budget?, Budget?>
    with $Provider<Budget?> {
  /// Budget shown by the dashboard, Items and Home.
  CurrentBudgetOfProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'currentBudgetOfProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$currentBudgetOfHash();

  @$internal
  @override
  $ProviderElement<Budget?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Budget? create(Ref ref) {
    return currentBudgetOf(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Budget? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Budget?>(value),
    );
  }
}

String _$currentBudgetOfHash() => r'15b390aef4db5f8ec2b9443038c83e812ecd85a0';

@ProviderFor(FinanceSectionState)
final financeSectionStateProvider = FinanceSectionStateProvider._();

final class FinanceSectionStateProvider
    extends $NotifierProvider<FinanceSectionState, FinanceSection> {
  FinanceSectionStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'financeSectionStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$financeSectionStateHash();

  @$internal
  @override
  FinanceSectionState create() => FinanceSectionState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FinanceSection value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FinanceSection>(value),
    );
  }
}

String _$financeSectionStateHash() =>
    r'934db64de713db62d749f05345c4bca3be5a694a';

abstract class _$FinanceSectionState extends $Notifier<FinanceSection> {
  FinanceSection build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<FinanceSection, FinanceSection>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FinanceSection, FinanceSection>,
              FinanceSection,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Debt open in the detail view.

@ProviderFor(SelectedDebt)
final selectedDebtProvider = SelectedDebtProvider._();

/// Debt open in the detail view.
final class SelectedDebtProvider
    extends $NotifierProvider<SelectedDebt, String?> {
  /// Debt open in the detail view.
  SelectedDebtProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedDebtProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedDebtHash();

  @$internal
  @override
  SelectedDebt create() => SelectedDebt();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$selectedDebtHash() => r'6b542472b2fff7422a0d9646f888058fee544615';

/// Debt open in the detail view.

abstract class _$SelectedDebt extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Sidebar search (filters items, debts, savings and transactions).

@ProviderFor(FinanceSearch)
final financeSearchProvider = FinanceSearchProvider._();

/// Sidebar search (filters items, debts, savings and transactions).
final class FinanceSearchProvider
    extends $NotifierProvider<FinanceSearch, String> {
  /// Sidebar search (filters items, debts, savings and transactions).
  FinanceSearchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'financeSearchProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$financeSearchHash();

  @$internal
  @override
  FinanceSearch create() => FinanceSearch();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$financeSearchHash() => r'fab7630f729bac47e71065290cbf48fddee3ac68';

/// Sidebar search (filters items, debts, savings and transactions).

abstract class _$FinanceSearch extends $Notifier<String> {
  String build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<String, String>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String, String>,
              String,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Ids whose numbers flash teal after a save (§3.4 feedback).

@ProviderFor(FinanceFlash)
final financeFlashProvider = FinanceFlashProvider._();

/// Ids whose numbers flash teal after a save (§3.4 feedback).
final class FinanceFlashProvider
    extends $NotifierProvider<FinanceFlash, ({Set<String> ids, int tick})> {
  /// Ids whose numbers flash teal after a save (§3.4 feedback).
  FinanceFlashProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'financeFlashProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$financeFlashHash();

  @$internal
  @override
  FinanceFlash create() => FinanceFlash();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(({Set<String> ids, int tick}) value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<({Set<String> ids, int tick})>(
        value,
      ),
    );
  }
}

String _$financeFlashHash() => r'1c7e9417ae9c82a77bddd217b2f5ee325d845baa';

/// Ids whose numbers flash teal after a save (§3.4 feedback).

abstract class _$FinanceFlash extends $Notifier<({Set<String> ids, int tick})> {
  ({Set<String> ids, int tick}) build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref
            as $Ref<
              ({Set<String> ids, int tick}),
              ({Set<String> ids, int tick})
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                ({Set<String> ids, int tick}),
                ({Set<String> ids, int tick})
              >,
              ({Set<String> ids, int tick}),
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
