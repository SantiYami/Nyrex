// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SyncController)
final syncControllerProvider = SyncControllerProvider._();

final class SyncControllerProvider
    extends $NotifierProvider<SyncController, SyncSnapshot> {
  SyncControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncControllerHash();

  @$internal
  @override
  SyncController create() => SyncController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncSnapshot value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncSnapshot>(value),
    );
  }
}

String _$syncControllerHash() => r'a61c37a3ffa4c15042e172067dc17c881e462bf4';

abstract class _$SyncController extends $Notifier<SyncSnapshot> {
  SyncSnapshot build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<SyncSnapshot, SyncSnapshot>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SyncSnapshot, SyncSnapshot>,
              SyncSnapshot,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
