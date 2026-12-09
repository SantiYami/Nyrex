// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workspace_revision.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(WorkspaceRevision)
final workspaceRevisionProvider = WorkspaceRevisionProvider._();

final class WorkspaceRevisionProvider
    extends $NotifierProvider<WorkspaceRevision, int> {
  WorkspaceRevisionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'workspaceRevisionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$workspaceRevisionHash();

  @$internal
  @override
  WorkspaceRevision create() => WorkspaceRevision();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$workspaceRevisionHash() => r'bad1bba9038f1f53b80895692cfcc36341188e7c';

abstract class _$WorkspaceRevision extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
