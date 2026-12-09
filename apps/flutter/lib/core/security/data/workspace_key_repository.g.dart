// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workspace_key_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(workspaceKeyRepository)
final workspaceKeyRepositoryProvider = WorkspaceKeyRepositoryProvider._();

final class WorkspaceKeyRepositoryProvider
    extends
        $FunctionalProvider<
          WorkspaceKeyRepository,
          WorkspaceKeyRepository,
          WorkspaceKeyRepository
        >
    with $Provider<WorkspaceKeyRepository> {
  WorkspaceKeyRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'workspaceKeyRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$workspaceKeyRepositoryHash();

  @$internal
  @override
  $ProviderElement<WorkspaceKeyRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  WorkspaceKeyRepository create(Ref ref) {
    return workspaceKeyRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WorkspaceKeyRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WorkspaceKeyRepository>(value),
    );
  }
}

String _$workspaceKeyRepositoryHash() =>
    r'413d610b59ecdd4caf036077d1811283dc5bc3a4';
