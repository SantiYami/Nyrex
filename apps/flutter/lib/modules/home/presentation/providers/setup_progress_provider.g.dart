// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'setup_progress_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(SetupInProgress)
final setupInProgressProvider = SetupInProgressProvider._();

final class SetupInProgressProvider
    extends $NotifierProvider<SetupInProgress, bool> {
  SetupInProgressProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'setupInProgressProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$setupInProgressHash();

  @$internal
  @override
  SetupInProgress create() => SetupInProgress();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$setupInProgressHash() => r'b96b823b171cb43501d7ecd450d0b0409fea8fb1';

abstract class _$SetupInProgress extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
