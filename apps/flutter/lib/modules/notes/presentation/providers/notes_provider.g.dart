// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notes_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Active notes, most recently updated first.

@ProviderFor(NotesState)
final notesStateProvider = NotesStateProvider._();

/// Active notes, most recently updated first.
final class NotesStateProvider
    extends $AsyncNotifierProvider<NotesState, List<Note>> {
  /// Active notes, most recently updated first.
  NotesStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notesStateProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$notesStateHash();

  @$internal
  @override
  NotesState create() => NotesState();
}

String _$notesStateHash() => r'8cd251f081d00f1d65a93cc064c27b4b1ae3da0d';

/// Active notes, most recently updated first.

abstract class _$NotesState extends $AsyncNotifier<List<Note>> {
  FutureOr<List<Note>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<Note>>, List<Note>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<Note>>, List<Note>>,
              AsyncValue<List<Note>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// Notes linking to [noteId] (D-030), computed from the decrypted text.

@ProviderFor(noteBacklinks)
final noteBacklinksProvider = NoteBacklinksFamily._();

/// Notes linking to [noteId] (D-030), computed from the decrypted text.

final class NoteBacklinksProvider
    extends $FunctionalProvider<List<Note>, List<Note>, List<Note>>
    with $Provider<List<Note>> {
  /// Notes linking to [noteId] (D-030), computed from the decrypted text.
  NoteBacklinksProvider._({
    required NoteBacklinksFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'noteBacklinksProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$noteBacklinksHash();

  @override
  String toString() {
    return r'noteBacklinksProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $ProviderElement<List<Note>> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  List<Note> create(Ref ref) {
    final argument = this.argument as String;
    return noteBacklinks(ref, argument);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Note> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Note>>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NoteBacklinksProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$noteBacklinksHash() => r'301ba97ef8ae077b0d5a144256efd63a27b9673a';

/// Notes linking to [noteId] (D-030), computed from the decrypted text.

final class NoteBacklinksFamily extends $Family
    with $FunctionalFamilyOverride<List<Note>, String> {
  NoteBacklinksFamily._()
    : super(
        retry: null,
        name: r'noteBacklinksProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Notes linking to [noteId] (D-030), computed from the decrypted text.

  NoteBacklinksProvider call(String noteId) =>
      NoteBacklinksProvider._(argument: noteId, from: this);

  @override
  String toString() => r'noteBacklinksProvider';
}

@ProviderFor(NoteFolders)
final noteFoldersProvider = NoteFoldersProvider._();

final class NoteFoldersProvider
    extends $AsyncNotifierProvider<NoteFolders, List<NoteFolder>> {
  NoteFoldersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'noteFoldersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$noteFoldersHash();

  @$internal
  @override
  NoteFolders create() => NoteFolders();
}

String _$noteFoldersHash() => r'cb6246fe5ffded33a56a69d33bc5b11c597e81e8';

abstract class _$NoteFolders extends $AsyncNotifier<List<NoteFolder>> {
  FutureOr<List<NoteFolder>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<NoteFolder>>, List<NoteFolder>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<NoteFolder>>, List<NoteFolder>>,
              AsyncValue<List<NoteFolder>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(NoteTags)
final noteTagsProvider = NoteTagsProvider._();

final class NoteTagsProvider
    extends $AsyncNotifierProvider<NoteTags, List<NoteTag>> {
  NoteTagsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'noteTagsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$noteTagsHash();

  @$internal
  @override
  NoteTags create() => NoteTags();
}

String _$noteTagsHash() => r'945793909365744730772a58bf5c0c8e1eae20db';

abstract class _$NoteTags extends $AsyncNotifier<List<NoteTag>> {
  FutureOr<List<NoteTag>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<NoteTag>>, List<NoteTag>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<NoteTag>>, List<NoteTag>>,
              AsyncValue<List<NoteTag>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

@ProviderFor(noteVersions)
final noteVersionsProvider = NoteVersionsFamily._();

final class NoteVersionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<NoteVersion>>,
          List<NoteVersion>,
          FutureOr<List<NoteVersion>>
        >
    with
        $FutureModifier<List<NoteVersion>>,
        $FutureProvider<List<NoteVersion>> {
  NoteVersionsProvider._({
    required NoteVersionsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'noteVersionsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$noteVersionsHash();

  @override
  String toString() {
    return r'noteVersionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<NoteVersion>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<NoteVersion>> create(Ref ref) {
    final argument = this.argument as String;
    return noteVersions(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is NoteVersionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$noteVersionsHash() => r'd5639e3784e905a0399daaeec5876e7125c0a627';

final class NoteVersionsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<NoteVersion>>, String> {
  NoteVersionsFamily._()
    : super(
        retry: null,
        name: r'noteVersionsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  NoteVersionsProvider call(String noteId) =>
      NoteVersionsProvider._(argument: noteId, from: this);

  @override
  String toString() => r'noteVersionsProvider';
}

@ProviderFor(NoteAttachments)
final noteAttachmentsProvider = NoteAttachmentsFamily._();

final class NoteAttachmentsProvider
    extends $AsyncNotifierProvider<NoteAttachments, List<NoteAttachment>> {
  NoteAttachmentsProvider._({
    required NoteAttachmentsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'noteAttachmentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$noteAttachmentsHash();

  @override
  String toString() {
    return r'noteAttachmentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  NoteAttachments create() => NoteAttachments();

  @override
  bool operator ==(Object other) {
    return other is NoteAttachmentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$noteAttachmentsHash() => r'97c627e0b80aa8a601321bfa474d07a91bf7dcd0';

final class NoteAttachmentsFamily extends $Family
    with
        $ClassFamilyOverride<
          NoteAttachments,
          AsyncValue<List<NoteAttachment>>,
          List<NoteAttachment>,
          FutureOr<List<NoteAttachment>>,
          String
        > {
  NoteAttachmentsFamily._()
    : super(
        retry: null,
        name: r'noteAttachmentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  NoteAttachmentsProvider call(String noteId) =>
      NoteAttachmentsProvider._(argument: noteId, from: this);

  @override
  String toString() => r'noteAttachmentsProvider';
}

abstract class _$NoteAttachments extends $AsyncNotifier<List<NoteAttachment>> {
  late final _$args = ref.$arg as String;
  String get noteId => _$args;

  FutureOr<List<NoteAttachment>> build(String noteId);
  @$mustCallSuper
  @override
  void runBuild() {
    final ref =
        this.ref
            as $Ref<AsyncValue<List<NoteAttachment>>, List<NoteAttachment>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<NoteAttachment>>,
                List<NoteAttachment>
              >,
              AsyncValue<List<NoteAttachment>>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, () => build(_$args));
  }
}

/// Sidebar tag filter (S3.3); `null` = all notes.

@ProviderFor(NotesTagFilter)
final notesTagFilterProvider = NotesTagFilterProvider._();

/// Sidebar tag filter (S3.3); `null` = all notes.
final class NotesTagFilterProvider
    extends $NotifierProvider<NotesTagFilter, String?> {
  /// Sidebar tag filter (S3.3); `null` = all notes.
  NotesTagFilterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notesTagFilterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$notesTagFilterHash();

  @$internal
  @override
  NotesTagFilter create() => NotesTagFilter();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$notesTagFilterHash() => r'ea499068c9b3c8b4d71c924d00ff68a785140da1';

/// Sidebar tag filter (S3.3); `null` = all notes.

abstract class _$NotesTagFilter extends $Notifier<String?> {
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

/// Expanded folders in the tree (kept while unlocked).

@ProviderFor(ExpandedNoteFolders)
final expandedNoteFoldersProvider = ExpandedNoteFoldersProvider._();

/// Expanded folders in the tree (kept while unlocked).
final class ExpandedNoteFoldersProvider
    extends $NotifierProvider<ExpandedNoteFolders, Set<String>> {
  /// Expanded folders in the tree (kept while unlocked).
  ExpandedNoteFoldersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'expandedNoteFoldersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$expandedNoteFoldersHash();

  @$internal
  @override
  ExpandedNoteFolders create() => ExpandedNoteFolders();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Set<String> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Set<String>>(value),
    );
  }
}

String _$expandedNoteFoldersHash() =>
    r'fb2ca051fcc84202022656d994530259ef529933';

/// Expanded folders in the tree (kept while unlocked).

abstract class _$ExpandedNoteFolders extends $Notifier<Set<String>> {
  Set<String> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<Set<String>, Set<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Set<String>, Set<String>>,
              Set<String>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}

/// The note open in the editor.

@ProviderFor(SelectedNote)
final selectedNoteProvider = SelectedNoteProvider._();

/// The note open in the editor.
final class SelectedNoteProvider
    extends $NotifierProvider<SelectedNote, String?> {
  /// The note open in the editor.
  SelectedNoteProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedNoteProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedNoteHash();

  @$internal
  @override
  SelectedNote create() => SelectedNote();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$selectedNoteHash() => r'702b9ce187edf97bc2eaae8f4b12e1ad2fb757c5';

/// The note open in the editor.

abstract class _$SelectedNote extends $Notifier<String?> {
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
