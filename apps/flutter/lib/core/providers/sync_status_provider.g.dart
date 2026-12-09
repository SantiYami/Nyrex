// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_status_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(syncStatus)
final syncStatusProvider = SyncStatusProvider._();

final class SyncStatusProvider
    extends $FunctionalProvider<NxSyncState, NxSyncState, NxSyncState>
    with $Provider<NxSyncState> {
  SyncStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncStatusProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncStatusHash();

  @$internal
  @override
  $ProviderElement<NxSyncState> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  NxSyncState create(Ref ref) {
    return syncStatus(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NxSyncState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NxSyncState>(value),
    );
  }
}

String _$syncStatusHash() => r'396eb8a79904112d58cd0a32e34d427e5ae3334d';
