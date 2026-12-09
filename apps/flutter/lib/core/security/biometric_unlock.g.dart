// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'biometric_unlock.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(biometricKeyStore)
final biometricKeyStoreProvider = BiometricKeyStoreProvider._();

final class BiometricKeyStoreProvider
    extends
        $FunctionalProvider<
          BiometricKeyStore,
          BiometricKeyStore,
          BiometricKeyStore
        >
    with $Provider<BiometricKeyStore> {
  BiometricKeyStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'biometricKeyStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$biometricKeyStoreHash();

  @$internal
  @override
  $ProviderElement<BiometricKeyStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  BiometricKeyStore create(Ref ref) {
    return biometricKeyStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BiometricKeyStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BiometricKeyStore>(value),
    );
  }
}

String _$biometricKeyStoreHash() => r'b3211588f14b450a9490f005a6bea848f027a367';

@ProviderFor(BiometricUnlock)
final biometricUnlockProvider = BiometricUnlockProvider._();

final class BiometricUnlockProvider
    extends $AsyncNotifierProvider<BiometricUnlock, BiometricStatus> {
  BiometricUnlockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'biometricUnlockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$biometricUnlockHash();

  @$internal
  @override
  BiometricUnlock create() => BiometricUnlock();
}

String _$biometricUnlockHash() => r'b39577ba6e11f9f10fe34a9cec226cdd5a34bf43';

abstract class _$BiometricUnlock extends $AsyncNotifier<BiometricStatus> {
  FutureOr<BiometricStatus> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<BiometricStatus>, BiometricStatus>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<BiometricStatus>, BiometricStatus>,
              AsyncValue<BiometricStatus>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
