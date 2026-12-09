// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Task reminder OS notifications (D-033, D-047).
///
/// Title `Nyrex`, generic body (`1 task due at 17:00`), never a task title.
/// Desktop: shown when the reminder moment arrives while Nyrex runs, locked
/// or not (the moments are computed while unlocked and kept in memory only).
/// Android/iOS: scheduled with the OS so they fire with the app closed.
/// Web: none.
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:nyrex/core/router/app_router.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:timezone/timezone.dart' as tz;

part 'reminder_notifications.g.dart';

/// One notification: every open task with the same reminder and due moment.
typedef ReminderSlot = ({DateTime at, DateTime due, int count});

/// iOS keeps at most 64 pending notifications per app.
const int _maxSlots = 50;

/// Future reminder moments of open tasks, soonest first.
List<ReminderSlot> reminderSlots(Iterable<Task> tasks, DateTime now) {
  final counts = <(DateTime, DateTime), int>{};
  for (final t in tasks) {
    final at = t.reminderAt;
    final due = t.dueAt;
    if (!t.isOpen || at == null || due == null || !at.isAfter(now)) continue;
    counts.update((at, due), (n) => n + 1, ifAbsent: () => 1);
  }
  final slots = [
    for (final MapEntry(key: (at, due), value: count) in counts.entries)
      (at: at, due: due, count: count),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return slots.take(_maxSlots).toList();
}

/// `1 task due at 17:00` · `3 tasks due at 17:00`.
String reminderBody(int count, DateTime due) =>
    '$count ${count == 1 ? 'task' : 'tasks'} due at '
    '${DateFormat('HH:mm').format(due)}';

@Riverpod(keepAlive: true)
class ReminderNotifications extends _$ReminderNotifications {
  /// Off in tests and on the web.
  @visibleForTesting
  static bool enabled =
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  final _plugin = FlutterLocalNotificationsPlugin();
  final _timers = <Timer>[];
  Future<bool>? _ready;

  static bool get _mobile => Platform.isAndroid || Platform.isIOS;

  @override
  void build() {
    if (!enabled) return;
    ref.onDispose(_cancelTimers);
    // Tasks are only readable while unlocked; a lock empties the list, so
    // the last schedule is kept until the next unlock.
    ref.listen(tasksStateProvider, (_, next) {
      final tasks = next.value;
      if (tasks == null || ref.read(workspaceLockStateProvider) == null) return;
      unawaited(_schedule(reminderSlots(tasks, DateTime.now())));
    }, fireImmediately: true);
  }

  Future<bool> _init() => _ready ??= () async {
    try {
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
          macOS: DarwinInitializationSettings(),
          linux: LinuxInitializationSettings(defaultActionName: 'Open Nyrex'),
          windows: WindowsInitializationSettings(
            appName: 'Nyrex',
            appUserModelId: 'SantiYami.Nyrex',
            guid: '4c2f7a1e-9b3d-4e8a-a6f0-2d5b8c71e934',
          ),
        ),
        // Tapping one opens Tasks, behind the Workspace Lock (D-047).
        onDidReceiveNotificationResponse: (_) => _openTasks(),
      );
      if (Platform.isAndroid) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _openTasks();
      return ok ?? false;
    } on Object catch (e) {
      debugPrint('notifications: init failed (${e.runtimeType})');
      return false;
    }
  }();

  void _openTasks() {
    if (ref.mounted) ref.read(appRouterProvider).go('/tasks');
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'task_reminders',
      'Task reminders',
      channelDescription: 'Reminders for tasks with a due time.',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
    linux: LinuxNotificationDetails(),
    windows: WindowsNotificationDetails(),
  );

  Future<void> _schedule(List<ReminderSlot> slots) async {
    if (!await _init()) return;
    _cancelTimers();
    if (_mobile) {
      await _plugin.cancelAllPendingNotifications();
      for (final (i, slot) in slots.indexed) {
        await _plugin.zonedSchedule(
          id: i,
          title: 'Nyrex',
          body: reminderBody(slot.count, slot.due),
          // An absolute instant: no time zone database needed.
          scheduledDate: tz.TZDateTime.from(slot.at, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      return;
    }
    final now = DateTime.now();
    for (final (i, slot) in slots.indexed) {
      _timers.add(
        Timer(slot.at.difference(now), () {
          unawaited(
            _plugin.show(
              id: i,
              title: 'Nyrex',
              body: reminderBody(slot.count, slot.due),
              notificationDetails: _details,
            ),
          );
        }),
      );
    }
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  /// Reset Local Data (D-047).
  Future<void> clear() async {
    _cancelTimers();
    if (!enabled || !await _init()) return;
    if (_mobile) await _plugin.cancelAllPendingNotifications();
  }
}
