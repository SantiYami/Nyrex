// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'enabled_modules_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Not secret (no user content), so SharedPreferences is fine. Cleared by
/// Reset Workspace.

@ProviderFor(EnabledModules)
final enabledModulesProvider = EnabledModulesProvider._();

/// Not secret (no user content), so SharedPreferences is fine. Cleared by
/// Reset Workspace.
final class EnabledModulesProvider
    extends $NotifierProvider<EnabledModules, Set<AppModule>> {
  /// Not secret (no user content), so SharedPreferences is fine. Cleared by
  /// Reset Workspace.
  EnabledModulesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'enabledModulesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$enabledModulesHash();

  @$internal
  @override
  EnabledModules create() => EnabledModules();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<AppModule> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<AppModule>>(value),
    );
  }
}

String _$enabledModulesHash() => r'4c1208b5451238f7fc9b4835751899b72d89f2a7';

/// Not secret (no user content), so SharedPreferences is fine. Cleared by
/// Reset Workspace.

abstract class _$EnabledModules extends $Notifier<Set<AppModule>> {
  Set<AppModule> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<Set<AppModule>, Set<AppModule>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<AppModule>, Set<AppModule>>,
              Set<AppModule>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
