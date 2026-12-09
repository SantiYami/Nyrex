// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Drives the real app (desktop) through the global flows and saves a
/// screenshot per step. Layout errors are collected and reported at the end.
///
/// `fvm flutter test integration_test -d windows --dart-define=SHOT_DIR=<dir>`
///
/// Uses an in-memory database and mock preferences: never touches the local
/// Workspace of the machine. Reset Workspace is not exercised (it would wipe
/// the real secure storage).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/l10n/generated/app_localizations_en.dart';
import 'package:nyrex/main.dart';
import 'package:nyrex/modules/notes/presentation/widgets/note_history_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shotDir = String.fromEnvironment('SHOT_DIR');
const _password = 'correct horse 42';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('global flows', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    final l10n = AppLocalizationsEn();

    final errors = <String>[];
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final frame = details.stack
          .toString()
          .split('\n')
          .where((l) => l.contains('package:nyrex/'))
          .take(2)
          .join(' <- ');
      errors.add(
        '[$_step] ${details.exceptionAsString().split('\n').first}'
        '${frame.isEmpty ? '' : ' @ $frame'}',
      );
    };

    var shotIndex = 0;
    Future<void> shot(String name) async {
      _step = name;
      await _wait(tester, 400);
      if (_shotDir.isEmpty) return;
      final view = tester.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(
        '$_shotDir/${(shotIndex++).toString().padLeft(2, '0')}_$name.png',
      );
      await file.writeAsBytes(data!.buffer.asUint8List());
    }

    Future<void> tapText(String text) async {
      // Settings is taller than the window since the Sync section.
      await tester.ensureVisible(find.text(text).last);
      await tester.pump();
      await tester.tap(find.text(text).last);
      await _wait(tester, 300);
    }

    /// Writes through the field's controller: on desktop the test text input
    /// only reaches the first focused field.
    Future<void> type(Finder field, String text) async {
      tester.widget<EditableText>(field).controller.text = text;
      await _wait(tester, 150);
    }

    Future<void> chord(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await _wait(tester, 500);
    }

    Future<void> waitFor(Finder finder, {int seconds = 20}) async {
      for (var i = 0; i < seconds * 10; i++) {
        if (finder.evaluate().isNotEmpty) return;
        await tester.pump(const Duration(milliseconds: 100));
      }
      errors.add('[$_step] timed out waiting for $finder');
    }

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const NyrexApp(),
        ),
      );
      await waitFor(find.text(l10n.onboardingTitle));
      await shot('onboarding');

      // ── Full wizard ────────────────────────────────────────────
      await tapText(l10n.onboardingRunWizard);
      await shot('wizard_theme');
      await tapText(l10n.wizardThemeLight);
      await shot('wizard_theme_light');
      await tapText(l10n.wizardThemeDark);
      await tapText(l10n.wizardActionNext);
      await shot('wizard_password_empty');

      final fields = find.byType(EditableText);
      await type(fields.at(0), 'short');
      await tapText(l10n.wizardActionNext);
      await shot('wizard_password_too_short');

      await type(fields.at(0), 'abcdefgh12');
      await shot('wizard_password_fair');
      await type(fields.at(0), _password);
      await type(fields.at(1), 'mismatch');
      await tapText(l10n.wizardActionNext);
      await shot('wizard_password_mismatch');

      await type(fields.at(1), _password);
      await shot('wizard_password_ready');
      await tapText(l10n.wizardActionNext);
      await waitFor(find.text(l10n.wizardModulesTitle));
      await shot('wizard_modules');

      // Finance off.
      final financeRow = find.ancestor(
        of: find.text('Finance'),
        matching: find.byType(Row),
      );
      await tester.tap(
        find
            .descendant(
              of: financeRow.first,
              matching: find.byType(GestureDetector),
            )
            .last,
      );
      await _wait(tester, 300);
      await shot('wizard_modules_finance_off');
      await tapText(l10n.wizardActionNext);
      await shot('wizard_note');

      await type(find.byType(EditableText).at(0), 'Hello Nyrex');
      await type(find.byType(EditableText).at(1), 'First note body');
      await tapText(l10n.wizardActionFinish);
      await _wait(tester, 1500);
      await shot('home');
      if (find.byTooltip('Finance').evaluate().isNotEmpty) {
        errors.add('[home] Finance still in the rail after disabling it');
      }

      // ── Vault ─────────────────────────────────────────────────
      await tester.tap(find.byTooltip('Vault'));
      await _wait(tester, 800);
      await shot('vault_empty');
      await tapText(l10n.actionNewEntry);
      await _wait(tester, 500);
      await shot('vault_new_entry_form');
      final formFields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(EditableText),
      );
      await type(formFields.at(0), 'GitHub');
      await type(formFields.at(1), 'https://github.com/login');
      await type(formFields.at(2), 'octocat');
      await type(formFields.at(3), 'hunter2-secret');
      await tapText('Save');
      await _wait(tester, 1000);
      await shot('vault_entry_saved');

      // ── Command palette ───────────────────────────────────────
      await chord(LogicalKeyboardKey.keyK);
      await shot('palette_empty_query');
      await type(
        find.descendant(
          of: find.byType(NxCommandPalette),
          matching: find.byType(EditableText),
        ),
        'git',
      );
      // Controller writes don't fire onChanged.
      final paletteField = find.descendant(
        of: find.byType(NxCommandPalette),
        matching: find.byType(TextField),
      );
      tester.widget<TextField>(paletteField).onChanged!('git');
      await _wait(tester, 400);
      await shot('palette_search_git');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _wait(tester, 200);
      await shot('palette_copy_selected');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _wait(tester, 800);
      await shot('palette_password_copied');
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      if (clip?.text != 'hunter2-secret') {
        errors.add('[palette] clipboard holds "${clip?.text}"');
      }
      await Clipboard.setData(const ClipboardData(text: ''));

      // Notes result from the wizard's first note.
      await chord(LogicalKeyboardKey.keyK);
      tester.widget<TextField>(paletteField).controller!.text = 'hello';
      tester.widget<TextField>(paletteField).onChanged!('hello');
      await _wait(tester, 400);
      await shot('palette_search_note');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _wait(tester, 400);

      // ── Notes (Phase D) ───────────────────────────────────────
      Finder field(bool Function(String hint) test) => find.byWidgetPredicate(
        (w) => w is TextField && test(w.decoration?.hintText ?? ''),
      );
      final titleField = field((h) => h == 'Untitled');
      final bodyField = field((h) => h.startsWith('Start writing'));

      /// Sets a TextField like typing would: controller + onChanged.
      Future<void> edit(Finder tf, String text, {int? caret}) async {
        final w = tester.widget<TextField>(tf.first);
        w.controller!.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: caret ?? text.length),
        );
        w.onChanged?.call(text);
        await _wait(tester, 400);
      }

      String bodyText() =>
          tester.widget<TextField>(bodyField.first).controller!.text;

      await tester.tap(find.byTooltip('Home'));
      await _wait(tester, 500);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await _wait(tester, 800);
      await shot('notes_empty_state');

      await chord(LogicalKeyboardKey.keyN);
      await waitFor(titleField);
      await edit(titleField, 'Roadmap');
      await tester.tap(bodyField);
      await _wait(tester, 300);
      await edit(
        bodyField,
        '# Phase D\nShip **notes** with `code` and [[Nowhere]].\n\n/call',
      );
      await shot('notes_slash_menu');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _wait(tester, 300);
      if (!bodyText().contains('> [!note] Title')) {
        errors.add('[notes_slash_menu] callout not inserted: ${bodyText()}');
      }
      await edit(bodyField, '${bodyText()}Keep backups.\n\nSee [[Hel');
      await shot('notes_wiki_menu');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _wait(tester, 300);
      if (!bodyText().endsWith('[[Hello Nyrex]]')) {
        errors.add('[notes_wiki_menu] link not completed: ${bodyText()}');
      }
      tester.widget<TextField>(bodyField).onChanged?.call(bodyText());
      await _wait(tester, 1200);
      await shot('notes_editor_saved');

      // Format toolbar on selection.
      final body = tester.widget<TextField>(bodyField).controller!;
      body.selection = const TextSelection(baseOffset: 2, extentOffset: 9);
      await _wait(tester, 400);
      await shot('notes_format_toolbar');
      await tester.tap(find.byTooltip('Bold'));
      await _wait(tester, 300);
      if (!bodyText().startsWith('# **Phase D**')) {
        errors.add('[notes_format_toolbar] bold not applied: ${bodyText()}');
      }

      await tapText('Read');
      await _wait(tester, 500);
      await shot('notes_reading_view');
      await tapText('Edit');
      await _wait(tester, 400);

      // Tags (D-028).
      await tapText('Tag');
      await edit(field((h) => h == 'Tag name'), 'Ideas');
      await tapText('Create "Ideas"');
      await _wait(tester, 800);
      await shot('notes_tagged');

      // Folder + move (S3.2).
      await tester.tap(find.byTooltip('New folder'));
      await _wait(tester, 400);
      await edit(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Projects',
      );
      await tapText('Save');
      await _wait(tester, 600);
      await tester.tap(find.byTooltip('Note options'));
      await _wait(tester, 400);
      await tapText('Move to folder');
      await tapText('Projects');
      await _wait(tester, 800);
      await shot('notes_moved_to_folder');

      // Backlinks + rename rewrite (D-030).
      await tapText('Hello Nyrex');
      await _wait(tester, 800);
      await shot('notes_backlinks');
      if (find.text('Roadmap').evaluate().length < 2) {
        errors.add('[notes_backlinks] Roadmap not listed as a backlink');
      }
      await edit(titleField, 'Hello World');
      await _wait(tester, 1200);
      await tapText('Roadmap');
      await _wait(tester, 800);
      if (!bodyText().contains('[[Hello World]]')) {
        errors.add('[notes_rename] link not rewritten: ${bodyText()}');
      }
      await shot('notes_after_rename');

      // History (D-031).
      await tapText('History');
      await _wait(tester, 800);
      await shot('notes_history');
      final snapshot = find.descendant(
        of: find.byType(NoteHistoryPanel),
        matching: find.byIcon(Icons.history),
      );
      if (snapshot.evaluate().isNotEmpty) {
        await tester.tap(snapshot.first);
        await _wait(tester, 500);
        await shot('notes_history_diff');
      } else {
        errors.add('[notes_history] no snapshots listed');
      }
      await tester.tap(find.byTooltip('Close history'));
      await _wait(tester, 400);

      // Focus mode in the editor: header actions hide; Esc exits.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await _wait(tester, 600);
      await shot('focus_notes_editor');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _wait(tester, 500);

      // @task "title" in a note creates a linked task (D-035).
      await edit(bodyField, '${bodyText()}\n@task "Review roadmap"');
      await _wait(tester, 800);
      await shot('notes_at_task_created');
      if (bodyText().contains('@task')) {
        errors.add('[notes] @task trigger left in the text');
      }

      // Delete + Undo (D-029).
      await tester.tap(find.byTooltip('Note options'));
      await _wait(tester, 400);
      await tapText('Delete');
      await _wait(tester, 600);
      await shot('notes_deleted_undo');
      await tapText('Undo');
      await _wait(tester, 800);
      await shot('notes_restored');

      // ── Focus mode elsewhere ──────────────────────────────────
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await _wait(tester, 500);
      await tester.tap(find.byTooltip('Home'));
      await _wait(tester, 600);
      await shot('focus_home_shortcut');
      await chord(LogicalKeyboardKey.keyK);
      await shot('focus_palette_exit_label');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _wait(tester, 400);
      await tester.tap(find.byTooltip('Exit focus mode (Esc)'));
      await _wait(tester, 500);
      await shot('focus_exited_button');

      await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
      await _wait(tester, 500);
      await shot('digit5_nothing');

      // ── Tasks (Phase E) ───────────────────────────────────────
      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await _wait(tester, 800);
      await shot('tasks_today');
      final capture = find.byKey(const Key('quick-capture-field'));
      Future<void> capture1(String text) async {
        await chord(LogicalKeyboardKey.keyN);
        await waitFor(capture);
        await edit(capture, text);
      }

      await capture1(
        'Buy groceries tomorrow at 5pm #personal !high [Vault:GitHub]',
      );
      await shot('tasks_quick_capture_badges');
      await tester.tap(find.byKey(const Key('quick-capture-save')));
      await _wait(tester, 800);
      await capture1('Pay rent today !medium #home');
      // The test text input does not deliver Enter to the field: Save.
      await tester.tap(find.byKey(const Key('quick-capture-save')));
      await _wait(tester, 800);
      await capture1('Water plants every day');
      await tester.tap(find.byKey(const Key('quick-capture-save')));
      await _wait(tester, 800);
      await shot('tasks_today_filled');

      // Recurring completion: toast with Next + Snooze/Skip.
      await tapText('Water plants');
      await _wait(tester, 500);
      await shot('tasks_panel_recurring');
      await tester.tap(find.byKey(const Key('task-complete')));
      await _wait(tester, 900);
      await shot('tasks_recurring_done_toast');
      if (find.textContaining('Done. Next:').evaluate().isEmpty) {
        errors.add(
          '[tasks] no "Done. Next" toast after a recurring completion',
        );
      }

      // Detail panel: subtask + description.
      await tapText('Upcoming');
      await shot('tasks_upcoming');
      await tapText('Buy groceries');
      await _wait(tester, 500);
      final subtaskInput = find.byKey(const Key('task-subtask-input'));
      await edit(subtaskInput, 'Milk');
      tester.widget<TextField>(subtaskInput).onSubmitted!('Milk');
      await _wait(tester, 500);
      await shot('tasks_detail_panel');

      // Board + drag to This Week.
      await tapText('Board');
      await _wait(tester, 600);
      await shot('tasks_board');
      // Close the panel so Today/Done are visible, then drag with a mouse
      // (touch drags scroll the board instead, as on a phone).
      await tester.tap(find.byTooltip('Close'));
      await _wait(tester, 400);
      final drag = await tester.startGesture(
        tester.getCenter(find.text('Buy groceries').last),
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 0; i < 12; i++) {
        await drag.moveBy(const Offset(24, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shot('tasks_board_dragging');
      await drag.up();
      await _wait(tester, 800);
      await shot('tasks_board_dragged');
      final thisWeek = find.ancestor(
        of: find.text('THIS WEEK'),
        matching: find.byType(AnimatedContainer),
      );
      if (find
          .descendant(of: thisWeek.first, matching: find.text('Buy groceries'))
          .evaluate()
          .isEmpty) {
        errors.add('[tasks] drag to This Week did not move the card');
      }

      // Completed view.
      await tapText('Completed');
      await _wait(tester, 600);
      await shot('tasks_completed');

      // Delete + Undo.
      await tapText('Today');
      await _wait(tester, 500);
      await tapText('Pay rent');
      await _wait(tester, 500);
      await tester.tap(find.byKey(const Key('task-more')));
      await _wait(tester, 400);
      await tapText('Delete');
      await _wait(tester, 600);
      await shot('tasks_deleted_undo');
      await tapText('Undo');
      await _wait(tester, 900);
      if (find.text('Pay rent').evaluate().isEmpty) {
        errors.add('[tasks] Undo did not restore the deleted task');
      }
      await shot('tasks_restored');

      // Palette `/task`.
      await chord(LogicalKeyboardKey.keyK);
      tester.widget<TextField>(paletteField).controller!.text =
          '/task Call mom';
      tester.widget<TextField>(paletteField).onChanged!('/task Call mom');
      await _wait(tester, 400);
      await shot('tasks_palette_slash');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _wait(tester, 800);
      await shot('tasks_palette_capture');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _wait(tester, 500);

      // Narrow: the panel is a full-screen modal.
      tester.view.physicalSize = const Size(420, 820);
      tester.view.devicePixelRatio = 1;
      await _wait(tester, 400);
      await tapText('Upcoming');
      await _wait(tester, 400);
      await shot('tasks_narrow_list');
      await tapText('Buy groceries');
      await _wait(tester, 500);
      await shot('tasks_narrow_panel');
      tester.view.reset();
      await _wait(tester, 400);

      // Leave a panel open: locking must close it (§4).
      await tapText('Buy groceries');
      await _wait(tester, 400);

      // ── Lock / unlock ─────────────────────────────────────────
      await chord(LogicalKeyboardKey.keyL);
      await waitFor(find.text(l10n.actionUnlock));
      await shot('unlock');

      await type(find.byType(EditableText).first, 'wrong password');
      await tapText(l10n.actionUnlock);
      await waitFor(find.text('Invalid master key.'));
      await shot('unlock_wrong');

      // Narrow window: unlock card + footer.
      tester.view.physicalSize = const Size(420, 820);
      tester.view.devicePixelRatio = 1;
      await shot('unlock_narrow');
      tester.view.reset();
      await _wait(tester, 400);

      await type(find.byType(EditableText).first, _password);
      await tapText(l10n.actionUnlock);
      await _wait(tester, 4000);
      await shot('after_unlock');
      if (find.byKey(const Key('task-complete')).evaluate().isNotEmpty) {
        errors.add('[tasks] detail panel still open after lock/unlock');
      }

      // ── Finance (Phase F) ─────────────────────────────────────
      Future<void> fill(String key, String text) async {
        final tf = tester.widget<TextField>(find.byKey(Key(key)).last);
        tf.controller!.text = text;
        tf.onChanged?.call(text);
        await _wait(tester, 200);
      }

      Future<void> tapKey(String key) async {
        await tester.tap(find.byKey(Key(key)).last);
        await _wait(tester, 500);
      }

      // Finance was turned off in onboarding: turn it back on (the Settings
      // toggle itself is exercised with Tasks below).
      ProviderScope.containerOf(tester.element(find.byType(NxAppShell)))
          .read(enabledModulesProvider.notifier)
          .set(AppModule.finance, enabled: true);
      await _wait(tester, 800);
      await tester.tap(find.byTooltip('Finance'));
      await _wait(tester, 1000);
      await shot('finance_empty');

      // Budget wizard: Period → Source → Items → Debts → Review.
      await tapText('Create Budget');
      await _wait(tester, 500);
      await shot('finance_wizard_period');
      await fill('wiz-name', 'May Budget');
      await fill('wiz-income', '3000');
      await shot('finance_wizard_period_filled');
      await tapKey('wiz-continue');
      await shot('finance_wizard_source');
      await tapKey('wiz-continue');
      await tapKey('wiz-add-item');
      await fill('item-name', 'Rent');
      await fill('item-amount', '1200');
      await fill('item-due', '${DateTime.now().day}');
      await shot('finance_item_form');
      await tapKey('item-save');
      await tapKey('wiz-add-item');
      await fill('item-name', 'Groceries');
      await fill('item-amount', '600');
      await tester.tap(find.text('Other').last);
      await _wait(tester, 400);
      await tapText('Food');
      await tapKey('item-save');
      // Due tomorrow → `Pay Internet · Due in 1d` on Home (D-039).
      await tapKey('wiz-add-item');
      await fill('item-name', 'Internet');
      await fill('item-amount', '50');
      await fill(
        'item-due',
        '${DateTime.now().add(const Duration(days: 1)).day}',
      );
      await tapKey('item-save');
      await shot('finance_wizard_items');
      await tapKey('wiz-continue');
      await shot('finance_wizard_debts');
      await tapKey('wiz-continue');
      await shot('finance_wizard_review');
      await tapText('Allocation by category');
      await shot('finance_wizard_review_alloc');
      await tapKey('wiz-create');
      await _wait(tester, 1000);
      await shot('finance_dashboard');

      // From-item mode: one action.
      await tapKey('record-Rent');
      await shot('finance_record_from_item');
      await tapKey('qe-confirm');
      await _wait(tester, 800);
      await shot('finance_recorded');

      // Free mode (⌘E): Amount → Category → Confirm.
      await chord(LogicalKeyboardKey.keyE);
      await shot('finance_quick_amount');
      await fill('qe-amount', '45');
      await tapKey('qe-continue');
      await tapKey('qe-cat-Food');
      await shot('finance_quick_category');
      await tapKey('qe-continue');
      await shot('finance_quick_confirm');
      await tapKey('qe-save');
      await _wait(tester, 800);
      await shot('finance_dashboard_after');

      // Debts: credit card, payment, bank loan with amortization.
      await tapText('Debts');
      await shot('finance_debts_empty');
      await tapKey('debt-new');
      await tapKey('debt-kind-creditCard');
      await fill('debt-name', 'Visa');
      await fill('debt-limit', '10000');
      await fill('debt-opening', '3240');
      await fill('debt-cutoff', '25');
      await fill('debt-due', '10');
      await fill('debt-min', '50');
      await fill('debt-apr', '24.5');
      await shot('finance_debt_form_card');
      await tapKey('debt-save');
      await tapKey('debt-card-Visa');
      await shot('finance_debt_card_detail');
      await tapKey('debt-pay');
      await shot('finance_debt_payment');
      await fill('qe-amount', '1000');
      await tapKey('qe-continue');
      await tapKey('qe-save');
      await _wait(tester, 800);
      await shot('finance_debt_card_paid');
      await tapKey('debt-back');
      await tapKey('debt-new');
      await tapKey('debt-kind-bankLoan');
      await fill('debt-name', 'Car loan');
      await fill('debt-original', '10000');
      await fill('debt-rate', '12');
      await fill('debt-total', '12');
      await shot('finance_debt_form_loan');
      await tapKey('debt-save');
      await tapKey('debt-card-Car loan');
      await shot('finance_debt_loan_detail');
      await tapKey('debt-pay');
      await shot('finance_loan_payment');
      await tapKey('qe-continue');
      await tapKey('qe-save');
      await _wait(tester, 800);
      await shot('finance_loan_paid');
      await tapKey('debt-back');

      // Savings: account + contribution.
      await tapText('Savings');
      await tapKey('savings-new');
      await fill('savings-name', 'Emergency');
      await fill('savings-goal', '1000');
      await fill('savings-monthly', '150');
      await tapKey('savings-save');
      await tapKey('contribute-Emergency');
      await tapKey('qe-continue');
      await tapKey('qe-save');
      await _wait(tester, 800);
      await shot('finance_savings');

      await tapText('Transactions');
      await shot('finance_transactions');
      await tapText('Items');
      await shot('finance_items');

      // A new budget now pre-loads the duplicate, savings and debts.
      await tapKey('finance-new-budget');
      await fill('wiz-name', 'Next');
      await tapKey('wiz-continue');
      await shot('finance_wizard2_source');
      await tapKey('wiz-continue');
      await shot('finance_wizard2_items');
      await tapKey('wiz-continue');
      await shot('finance_wizard2_debts');
      await tapKey('wiz-continue');
      await shot('finance_wizard2_review');
      await tester.tap(find.byTooltip('Close').last);
      await _wait(tester, 500);

      // Home: Pending Operations + Cash Flow (D-039).
      await tester.tap(find.byTooltip('Home'));
      await _wait(tester, 1000);
      await shot('home_finance');

      // Palette `/expense 12`.
      await chord(LogicalKeyboardKey.keyK);
      tester.widget<TextField>(paletteField).controller!.text = '/expense 12';
      tester.widget<TextField>(paletteField).onChanged!('/expense 12');
      await _wait(tester, 400);
      await shot('finance_palette_expense');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _wait(tester, 800);
      await shot('finance_palette_quick_entry');
      await tester.tap(find.byTooltip('Close').last);
      await _wait(tester, 500);

      // Narrow: stacked dashboard + quick entry as bottom sheet.
      tester.view.physicalSize = const Size(420, 820);
      tester.view.devicePixelRatio = 1;
      await tester.tap(find.byTooltip('Finance').last);
      await _wait(tester, 800);
      await tapText('Dashboard');
      await _wait(tester, 400);
      await shot('finance_narrow_dashboard');
      await tapKey('finance-log');
      await shot('finance_narrow_quick_entry');
      await tester.tap(find.byTooltip('Close').last);
      await _wait(tester, 500);
      tester.view.reset();
      await _wait(tester, 400);

      // Locking (auto-lock while an overlay is open) closes it and drops
      // decrypted data.
      await chord(LogicalKeyboardKey.keyE);
      await shot('finance_quick_entry_before_lock');
      ProviderScope.containerOf(
        tester.element(find.byType(NxAppShell)),
      ).read(workspaceLockStateProvider.notifier).lock();
      await waitFor(find.text(l10n.actionUnlock));
      await _wait(tester, 800);
      if (find.byKey(const Key('qe-amount')).evaluate().isNotEmpty) {
        errors.add('[finance] quick entry not closed by the lock');
      }
      await shot('finance_locked');
      await type(find.byType(EditableText).first, _password);
      await tapText(l10n.actionUnlock);
      await _wait(tester, 4000);
      await shot('finance_after_unlock');
      if (find.byKey(const Key('qe-amount')).evaluate().isNotEmpty) {
        errors.add('[finance] quick entry still open after lock/unlock');
      }

      // ── Settings ──────────────────────────────────────────────
      await tester.tap(find.byTooltip('Settings'));
      await _wait(tester, 800);
      await shot('settings');

      // Auto-lock → 1 min.
      await tapText('10 min');
      await _wait(tester, 400);
      await shot('settings_autolock_menu');
      await tapText('1 min');
      await _wait(tester, 500);

      // Sync (Phase G): no Account yet → Server, Create Account, Sign in.
      for (final label in ['Server', 'Create Account', 'Sign in']) {
        if (find.text(label).evaluate().isEmpty) {
          errors.add('[settings] Sync section misses "$label"');
        }
      }
      await tester.ensureVisible(find.text('Create Account'));
      await _wait(tester, 300);
      await shot('settings_sync');

      // Tasks off → leaves the rail.
      await tester.ensureVisible(find.text('Tasks').last);
      await _wait(tester, 300);
      final tasksRow = find.ancestor(
        of: find.text('Tasks').last,
        matching: find.byType(Row),
      );
      await tester.tap(
        find
            .descendant(
              of: tasksRow.first,
              matching: find.byType(GestureDetector),
            )
            .last,
      );
      await _wait(tester, 500);
      await shot('settings_tasks_off');
      if (find.byTooltip('Tasks').evaluate().isNotEmpty) {
        errors.add('[settings] Tasks still in the rail after disabling it');
      }

      // Change master password: wrong current, then right.
      await tapText('Change');
      await _wait(tester, 500);
      await shot('change_password_dialog');
      var dialogFields = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(EditableText),
      );
      await type(dialogFields.at(0), 'not my password');
      await type(dialogFields.at(1), 'brand new pass 7');
      await type(dialogFields.at(2), 'brand new pass 7');
      await tapText('Change password');
      await waitFor(find.text('Invalid master key.'));
      await shot('change_password_wrong_current');

      await type(dialogFields.at(0), _password);
      await tapText('Change password');
      await waitFor(find.text('Master password changed.'));
      await shot('change_password_done');

      // The new password unlocks; the old one no longer does.
      await chord(LogicalKeyboardKey.keyL);
      await waitFor(find.text(l10n.actionUnlock));
      await type(find.byType(EditableText).first, _password);
      await tapText(l10n.actionUnlock);
      await waitFor(find.text('Invalid master key.'));
      await type(find.byType(EditableText).first, 'brand new pass 7');
      await tapText(l10n.actionUnlock);
      await waitFor(find.text('Settings').hitTestable());
      await _wait(tester, 1500);
      await shot('unlocked_with_new_password');
    } on Object catch (e, st) {
      // A failed finder would otherwise be hidden by the onError override.
      final trace = st.toString().split('\n').take(8).join('\n');
      errors.add('[$_step] EXCEPTION: $e\n$trace');
    }

    FlutterError.onError = originalOnError;
    await db.close();

    // ignore: avoid_print
    print('COLLECTED ERRORS (${errors.length}):\n${errors.join('\n')}');
  });
}

String _step = 'start';

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
