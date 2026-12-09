// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_status_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SyncStatus)
final syncStatusProvider = SyncStatusProvider._();

final class SyncStatusProvider
    extends $NotifierProvider<SyncStatus, NxSyncState> {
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
  SyncStatus create() => SyncStatus();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NxSyncState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NxSyncState>(value),
    );
  }
}

String _$syncStatusHash() => r'9c0e302b49359582a2ff1ea59f670746f9463ec9';

abstract class _$SyncStatus extends $Notifier<NxSyncState> {
  NxSyncState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<NxSyncState, NxSyncState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<NxSyncState, NxSyncState>,
              NxSyncState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
