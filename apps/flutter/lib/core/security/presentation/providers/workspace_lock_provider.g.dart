// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workspace_lock_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the first-run setup has created the Workspace Key.

@ProviderFor(isWorkspaceInitialized)
final isWorkspaceInitializedProvider = IsWorkspaceInitializedProvider._();

/// Whether the first-run setup has created the Workspace Key.

final class IsWorkspaceInitializedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether the first-run setup has created the Workspace Key.
  IsWorkspaceInitializedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'isWorkspaceInitializedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$isWorkspaceInitializedHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return isWorkspaceInitialized(ref);
  }
}

String _$isWorkspaceInitializedHash() =>
    r'dffb8b2b946fede16b1b1c76ebcc35b7e3eed611';

/// Auto-lock setting shown in Settings; `null` = never (D-007).

@ProviderFor(lockTimeoutSetting)
final lockTimeoutSettingProvider = LockTimeoutSettingProvider._();

/// Auto-lock setting shown in Settings; `null` = never (D-007).

final class LockTimeoutSettingProvider
    extends
        $FunctionalProvider<
          AsyncValue<Duration?>,
          Duration?,
          FutureOr<Duration?>
        >
    with $FutureModifier<Duration?>, $FutureProvider<Duration?> {
  /// Auto-lock setting shown in Settings; `null` = never (D-007).
  LockTimeoutSettingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lockTimeoutSettingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lockTimeoutSettingHash();

  @$internal
  @override
  $FutureProviderElement<Duration?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Duration?> create(Ref ref) {
    return lockTimeoutSetting(ref);
  }
}

String _$lockTimeoutSettingHash() =>
    r'bba27915c47cd5904c474a950d56c854ab26901d';

/// Background grace period shown in Settings (D-026).

@ProviderFor(backgroundGraceSetting)
final backgroundGraceSettingProvider = BackgroundGraceSettingProvider._();

/// Background grace period shown in Settings (D-026).

final class BackgroundGraceSettingProvider
    extends
        $FunctionalProvider<AsyncValue<Duration>, Duration, FutureOr<Duration>>
    with $FutureModifier<Duration>, $FutureProvider<Duration> {
  /// Background grace period shown in Settings (D-026).
  BackgroundGraceSettingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backgroundGraceSettingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backgroundGraceSettingHash();

  @$internal
  @override
  $FutureProviderElement<Duration> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Duration> create(Ref ref) {
    return backgroundGraceSetting(ref);
  }
}

String _$backgroundGraceSettingHash() =>
    r'75a9ad60066f69fbfe2a9cdc9281fb9ed9e9c490';

@ProviderFor(WorkspaceLockState)
final workspaceLockStateProvider = WorkspaceLockStateProvider._();

final class WorkspaceLockStateProvider
    extends $NotifierProvider<WorkspaceLockState, SecretKey?> {
  WorkspaceLockStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'workspaceLockStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$workspaceLockStateHash();

  @$internal
  @override
  WorkspaceLockState create() => WorkspaceLockState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SecretKey? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SecretKey?>(value),
    );
  }
}

String _$workspaceLockStateHash() =>
    r'afd7597df785a1f103ecdb24387ff32ae67bea08';

abstract class _$WorkspaceLockState extends $Notifier<SecretKey?> {
  SecretKey? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<SecretKey?, SecretKey?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SecretKey?, SecretKey?>,
              SecretKey?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
