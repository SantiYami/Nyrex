// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vault_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(VaultEntries)
final vaultEntriesProvider = VaultEntriesProvider._();

final class VaultEntriesProvider
    extends $AsyncNotifierProvider<VaultEntries, List<VaultEntryResult>> {
  VaultEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'vaultEntriesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$vaultEntriesHash();

  @$internal
  @override
  VaultEntries create() => VaultEntries();
}

String _$vaultEntriesHash() => r'd1d85bef97d9065fe5e490d20163c9bf563fc6bf';

abstract class _$VaultEntries extends $AsyncNotifier<List<VaultEntryResult>> {
  FutureOr<List<VaultEntryResult>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<VaultEntryResult>>, List<VaultEntryResult>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<VaultEntryResult>>,
                List<VaultEntryResult>
              >,
              AsyncValue<List<VaultEntryResult>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(VaultTags)
final vaultTagsProvider = VaultTagsProvider._();

final class VaultTagsProvider
    extends $AsyncNotifierProvider<VaultTags, List<VaultTag>> {
  VaultTagsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'vaultTagsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$vaultTagsHash();

  @$internal
  @override
  VaultTags create() => VaultTags();
}

String _$vaultTagsHash() => r'760a3a82dd60835c5df222004084bbe2577b09e6';

abstract class _$VaultTags extends $AsyncNotifier<List<VaultTag>> {
  FutureOr<List<VaultTag>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<VaultTag>>, List<VaultTag>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<VaultTag>>, List<VaultTag>>,
              AsyncValue<List<VaultTag>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(VaultFilter)
final vaultFilterProvider = VaultFilterProvider._();

final class VaultFilterProvider
    extends $NotifierProvider<VaultFilter, VaultFilterState> {
  VaultFilterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'vaultFilterProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$vaultFilterHash();

  @$internal
  @override
  VaultFilter create() => VaultFilter();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(VaultFilterState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<VaultFilterState>(value),
    );
  }
}

String _$vaultFilterHash() => r'e5816991c2fbf43f4ffeab964323345068cbae96';

abstract class _$VaultFilter extends $Notifier<VaultFilterState> {
  VaultFilterState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<VaultFilterState, VaultFilterState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<VaultFilterState, VaultFilterState>,
              VaultFilterState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Entries after applying [VaultFilter]. Undecryptable rows always show.

@ProviderFor(filteredVaultEntries)
final filteredVaultEntriesProvider = FilteredVaultEntriesProvider._();

/// Entries after applying [VaultFilter]. Undecryptable rows always show.

final class FilteredVaultEntriesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<VaultEntryResult>>,
          AsyncValue<List<VaultEntryResult>>,
          AsyncValue<List<VaultEntryResult>>
        >
    with $Provider<AsyncValue<List<VaultEntryResult>>> {
  /// Entries after applying [VaultFilter]. Undecryptable rows always show.
  FilteredVaultEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'filteredVaultEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$filteredVaultEntriesHash();

  @$internal
  @override
  $ProviderElement<AsyncValue<List<VaultEntryResult>>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AsyncValue<List<VaultEntryResult>> create(Ref ref) {
    return filteredVaultEntries(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<List<VaultEntryResult>> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<List<VaultEntryResult>>>(
        value,
      ),
    );
  }
}

String _$filteredVaultEntriesHash() =>
    r'1dd02e11f8157278598cfbc686378500d883e3bf';

/// Selected entry id in the list (null = first visible entry).

@ProviderFor(SelectedVaultEntry)
final selectedVaultEntryProvider = SelectedVaultEntryProvider._();

/// Selected entry id in the list (null = first visible entry).
final class SelectedVaultEntryProvider
    extends $NotifierProvider<SelectedVaultEntry, String?> {
  /// Selected entry id in the list (null = first visible entry).
  SelectedVaultEntryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedVaultEntryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedVaultEntryHash();

  @$internal
  @override
  SelectedVaultEntry create() => SelectedVaultEntry();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$selectedVaultEntryHash() =>
    r'53b8464ed7dde417e5f39eb44e749d95340a4420';

/// Selected entry id in the list (null = first visible entry).

abstract class _$SelectedVaultEntry extends $Notifier<String?> {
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
