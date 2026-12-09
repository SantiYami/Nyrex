// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reminder_notifications.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ReminderNotifications)
final reminderNotificationsProvider = ReminderNotificationsProvider._();

final class ReminderNotificationsProvider
    extends $NotifierProvider<ReminderNotifications, void> {
  ReminderNotificationsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reminderNotificationsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reminderNotificationsHash();

  @$internal
  @override
  ReminderNotifications create() => ReminderNotifications();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$reminderNotificationsHash() =>
    r'e60027f189101b9b64ca72075f421376cec4aba4';

abstract class _$ReminderNotifications extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
