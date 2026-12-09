// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tasks_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Current time; overridden in tests.

@ProviderFor(taskClock)
final taskClockProvider = TaskClockProvider._();

/// Current time; overridden in tests.

final class TaskClockProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// Current time; overridden in tests.
  TaskClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskClockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskClockHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return taskClock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$taskClockHash() => r'08dc163a1bd13274fa16c910db8ac6ff68f2d664';

@ProviderFor(TasksState)
final tasksStateProvider = TasksStateProvider._();

final class TasksStateProvider
    extends $AsyncNotifierProvider<TasksState, List<Task>> {
  TasksStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasksStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasksStateHash();

  @$internal
  @override
  TasksState create() => TasksState();
}

String _$tasksStateHash() => r'9c0abf7c6f9c14055cd511df469156daf098e3bf';

abstract class _$TasksState extends $AsyncNotifier<List<Task>> {
  FutureOr<List<Task>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<Task>>, List<Task>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<Task>>, List<Task>>,
              AsyncValue<List<Task>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(TaskTags)
final taskTagsProvider = TaskTagsProvider._();

final class TaskTagsProvider
    extends $AsyncNotifierProvider<TaskTags, List<TaskTag>> {
  TaskTagsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskTagsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskTagsHash();

  @$internal
  @override
  TaskTags create() => TaskTags();
}

String _$taskTagsHash() => r'68ed8d7635696a8154470c36a9ae8dab607c0f84';

abstract class _$TaskTags extends $AsyncNotifier<List<TaskTag>> {
  FutureOr<List<TaskTag>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<TaskTag>>, List<TaskTag>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<TaskTag>>, List<TaskTag>>,
              AsyncValue<List<TaskTag>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Every entity link. Ids only, so it is cheap to keep in memory; still
/// dropped on lock with the rest.

@ProviderFor(TaskLinks)
final taskLinksProvider = TaskLinksProvider._();

/// Every entity link. Ids only, so it is cheap to keep in memory; still
/// dropped on lock with the rest.
final class TaskLinksProvider
    extends $AsyncNotifierProvider<TaskLinks, List<EntityLink>> {
  /// Every entity link. Ids only, so it is cheap to keep in memory; still
  /// dropped on lock with the rest.
  TaskLinksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskLinksProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskLinksHash();

  @$internal
  @override
  TaskLinks create() => TaskLinks();
}

String _$taskLinksHash() => r'b1da7941a765b07b524565dcee6b6f277b63b2a4';

/// Every entity link. Ids only, so it is cheap to keep in memory; still
/// dropped on lock with the rest.

abstract class _$TaskLinks extends $AsyncNotifier<List<EntityLink>> {
  FutureOr<List<EntityLink>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<EntityLink>>, List<EntityLink>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<EntityLink>>, List<EntityLink>>,
              AsyncValue<List<EntityLink>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// The other ends of every link of ([type], [id]), any module.

@ProviderFor(linksOfEntity)
final linksOfEntityProvider = LinksOfEntityFamily._();

/// The other ends of every link of ([type], [id]), any module.

final class LinksOfEntityProvider
    extends
        $FunctionalProvider<
          List<LinkTarget>,
          List<LinkTarget>,
          List<LinkTarget>
        >
    with $Provider<List<LinkTarget>> {
  /// The other ends of every link of ([type], [id]), any module.
  LinksOfEntityProvider._({
    required LinksOfEntityFamily super.from,
    required (LinkType, String) super.argument,
  }) : super(
         retry: null,
         name: r'linksOfEntityProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$linksOfEntityHash();

  @override
  String toString() {
    return r'linksOfEntityProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<List<LinkTarget>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<LinkTarget> create(Ref ref) {
    final argument = this.argument as (LinkType, String);
    return linksOfEntity(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LinkTarget> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LinkTarget>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LinksOfEntityProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$linksOfEntityHash() => r'890ca50a3f446b4c054ec270e8dbd7bde69d96e1';

/// The other ends of every link of ([type], [id]), any module.

final class LinksOfEntityFamily extends $Family
    with $FunctionalFamilyOverride<List<LinkTarget>, (LinkType, String)> {
  LinksOfEntityFamily._()
    : super(
        retry: null,
        name: r'linksOfEntityProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The other ends of every link of ([type], [id]), any module.

  LinksOfEntityProvider call(LinkType type, String id) =>
      LinksOfEntityProvider._(argument: (type, id), from: this);

  @override
  String toString() => r'linksOfEntityProvider';
}

/// Targets linked to [taskId].

@ProviderFor(linksOfTask)
final linksOfTaskProvider = LinksOfTaskFamily._();

/// Targets linked to [taskId].

final class LinksOfTaskProvider
    extends
        $FunctionalProvider<
          List<LinkTarget>,
          List<LinkTarget>,
          List<LinkTarget>
        >
    with $Provider<List<LinkTarget>> {
  /// Targets linked to [taskId].
  LinksOfTaskProvider._({
    required LinksOfTaskFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'linksOfTaskProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$linksOfTaskHash();

  @override
  String toString() {
    return r'linksOfTaskProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<List<LinkTarget>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<LinkTarget> create(Ref ref) {
    final argument = this.argument as String;
    return linksOfTask(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<LinkTarget> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<LinkTarget>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LinksOfTaskProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$linksOfTaskHash() => r'235c36a336dd8f87abac5a508a926dfa50f7b281';

/// Targets linked to [taskId].

final class LinksOfTaskFamily extends $Family
    with $FunctionalFamilyOverride<List<LinkTarget>, String> {
  LinksOfTaskFamily._()
    : super(
        retry: null,
        name: r'linksOfTaskProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Targets linked to [taskId].

  LinksOfTaskProvider call(String taskId) =>
      LinksOfTaskProvider._(argument: taskId, from: this);

  @override
  String toString() => r'linksOfTaskProvider';
}

/// Tasks linked to an entity (e.g. a note).

@ProviderFor(tasksLinkedTo)
final tasksLinkedToProvider = TasksLinkedToFamily._();

/// Tasks linked to an entity (e.g. a note).

final class TasksLinkedToProvider
    extends $FunctionalProvider<List<Task>, List<Task>, List<Task>>
    with $Provider<List<Task>> {
  /// Tasks linked to an entity (e.g. a note).
  TasksLinkedToProvider._({
    required TasksLinkedToFamily super.from,
    required (LinkType, String) super.argument,
  }) : super(
         retry: null,
         name: r'tasksLinkedToProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$tasksLinkedToHash();

  @override
  String toString() {
    return r'tasksLinkedToProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $ProviderElement<List<Task>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<Task> create(Ref ref) {
    final argument = this.argument as (LinkType, String);
    return tasksLinkedTo(ref, argument.$1, argument.$2);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Task> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Task>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TasksLinkedToProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$tasksLinkedToHash() => r'bccf0cd6f8878374ac12433f00a99df1e8323796';

/// Tasks linked to an entity (e.g. a note).

final class TasksLinkedToFamily extends $Family
    with $FunctionalFamilyOverride<List<Task>, (LinkType, String)> {
  TasksLinkedToFamily._()
    : super(
        retry: null,
        name: r'tasksLinkedToProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Tasks linked to an entity (e.g. a note).

  TasksLinkedToProvider call(LinkType type, String id) =>
      TasksLinkedToProvider._(argument: (type, id), from: this);

  @override
  String toString() => r'tasksLinkedToProvider';
}

@ProviderFor(TasksViewState)
final tasksViewStateProvider = TasksViewStateProvider._();

final class TasksViewStateProvider
    extends $NotifierProvider<TasksViewState, TasksView> {
  TasksViewStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasksViewStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasksViewStateHash();

  @$internal
  @override
  TasksViewState create() => TasksViewState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TasksView value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TasksView>(value),
    );
  }
}

String _$tasksViewStateHash() => r'd6b559446eaaa31ceafadfdc4b8c6b49a66bf169';

abstract class _$TasksViewState extends $Notifier<TasksView> {
  TasksView build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<TasksView, TasksView>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TasksView, TasksView>,
              TasksView,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(TasksFilter)
final tasksFilterProvider = TasksFilterProvider._();

final class TasksFilterProvider
    extends $NotifierProvider<TasksFilter, TaskFilter> {
  TasksFilterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasksFilterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasksFilterHash();

  @$internal
  @override
  TasksFilter create() => TasksFilter();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TaskFilter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TaskFilter>(value),
    );
  }
}

String _$tasksFilterHash() => r'72c3ab5adae4ec69dcfa616ded92f32d66c17789';

abstract class _$TasksFilter extends $Notifier<TaskFilter> {
  TaskFilter build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<TaskFilter, TaskFilter>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TaskFilter, TaskFilter>,
              TaskFilter,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(TasksSort)
final tasksSortProvider = TasksSortProvider._();

final class TasksSortProvider extends $NotifierProvider<TasksSort, TaskSort> {
  TasksSortProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tasksSortProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tasksSortHash();

  @$internal
  @override
  TasksSort create() => TasksSort();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TaskSort value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TaskSort>(value),
    );
  }
}

String _$tasksSortHash() => r'e5a219ed122bc210348df6b7adf2d70c5125d39a';

abstract class _$TasksSort extends $Notifier<TaskSort> {
  TaskSort build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<TaskSort, TaskSort>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TaskSort, TaskSort>,
              TaskSort,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Tasks after the active filter (every view uses this).

@ProviderFor(filteredTasks)
final filteredTasksProvider = FilteredTasksProvider._();

/// Tasks after the active filter (every view uses this).

final class FilteredTasksProvider
    extends $FunctionalProvider<List<Task>, List<Task>, List<Task>>
    with $Provider<List<Task>> {
  /// Tasks after the active filter (every view uses this).
  FilteredTasksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'filteredTasksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$filteredTasksHash();

  @$internal
  @override
  $ProviderElement<List<Task>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<Task> create(Ref ref) {
    return filteredTasks(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Task> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Task>>(value),
    );
  }
}

String _$filteredTasksHash() => r'026dd89baf6aa1953de64ab4cc8d5a2b844adcdc';

/// The task open in the detail panel (closes on lock, §4).

@ProviderFor(SelectedTask)
final selectedTaskProvider = SelectedTaskProvider._();

/// The task open in the detail panel (closes on lock, §4).
final class SelectedTaskProvider
    extends $NotifierProvider<SelectedTask, String?> {
  /// The task open in the detail panel (closes on lock, §4).
  SelectedTaskProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedTaskProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedTaskHash();

  @$internal
  @override
  SelectedTask create() => SelectedTask();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$selectedTaskHash() => r'bc9fb4676a105f6364b6400abc8e8f9847994360';

/// The task open in the detail panel (closes on lock, §4).

abstract class _$SelectedTask extends $Notifier<String?> {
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

@ProviderFor(TaskDraftState)
final taskDraftStateProvider = TaskDraftStateProvider._();

final class TaskDraftStateProvider
    extends $NotifierProvider<TaskDraftState, TaskDraft?> {
  TaskDraftStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskDraftStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskDraftStateHash();

  @$internal
  @override
  TaskDraftState create() => TaskDraftState();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TaskDraft? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TaskDraft?>(value),
    );
  }
}

String _$taskDraftStateHash() => r'b2663024f45202f0645acb03d9ea6ddcf9f998c7';

abstract class _$TaskDraftState extends $Notifier<TaskDraft?> {
  TaskDraft? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<TaskDraft?, TaskDraft?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TaskDraft?, TaskDraft?>,
              TaskDraft?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Checks every 20 s while unlocked; each (task, due moment) fires once
/// per session, between `due − offset` and the due moment.

@ProviderFor(TaskReminders)
final taskRemindersProvider = TaskRemindersProvider._();

/// Checks every 20 s while unlocked; each (task, due moment) fires once
/// per session, between `due − offset` and the due moment.
final class TaskRemindersProvider
    extends $NotifierProvider<TaskReminders, FiredReminder?> {
  /// Checks every 20 s while unlocked; each (task, due moment) fires once
  /// per session, between `due − offset` and the due moment.
  TaskRemindersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskRemindersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskRemindersHash();

  @$internal
  @override
  TaskReminders create() => TaskReminders();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FiredReminder? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FiredReminder?>(value),
    );
  }
}

String _$taskRemindersHash() => r'8754e3d1634a28aea94deaa78f57dbf1bfd8d140';

/// Checks every 20 s while unlocked; each (task, due moment) fires once
/// per session, between `due − offset` and the due moment.

abstract class _$TaskReminders extends $Notifier<FiredReminder?> {
  FiredReminder? build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<FiredReminder?, FiredReminder?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FiredReminder?, FiredReminder?>,
              FiredReminder?,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
