// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/notifications/reminder_notifications.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';

Task _task(String id, DateTime? due, {int? minutes, bool done = false}) => Task(
  id: id,
  title: 'Secret $id',
  dueDate: due == null ? null : DateTime(due.year, due.month, due.day),
  dueMinutes: due == null ? null : due.hour * 60 + due.minute,
  reminderOffsetMin: minutes,
  status: done ? TaskStatus.done : TaskStatus.open,
  createdAt: DateTime(2026, 12, 9),
  updatedAt: DateTime(2026, 12, 9),
);

void main() {
  final now = DateTime(2026, 12, 9, 10);
  final five = DateTime(2026, 12, 9, 17);

  test('groups open tasks by reminder and due moment (D-047)', () {
    final slots = reminderSlots([
      _task('a', five, minutes: 15),
      _task('b', five, minutes: 15),
      _task('c', five, minutes: 60),
      _task('d', five, minutes: 15, done: true), // closed
      _task('e', null, minutes: 15), // no due date
      _task('f', now.add(const Duration(minutes: 5)), minutes: 15), // past
    ], now);

    expect(slots, hasLength(2));
    expect(slots.first.at, DateTime(2026, 12, 9, 16)); // soonest first
    expect(slots.first.count, 1);
    expect(slots.last.at, DateTime(2026, 12, 9, 16, 45));
    expect(slots.last.count, 2);
  });

  test('the body is generic: count and time, never a title', () {
    expect(reminderBody(1, five), '1 task due at 17:00');
    expect(reminderBody(3, five), '3 tasks due at 17:00');
  });
}
