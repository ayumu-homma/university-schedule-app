import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/features/assignment/presentation/assignment_list_screen.dart';
import 'package:university_schedule_mobile/features/document_import/application/document_import_controller.dart';
import 'package:university_schedule_mobile/features/document_import/data/document_file_picker.dart';
import 'package:university_schedule_mobile/features/document_import/domain/document_import_models.dart';
import 'package:university_schedule_mobile/features/document_import/presentation/document_import_chat_screen.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';

void main() {
  testWidgets(
      'date-only import stays distinct from explicit 23:59 after reopening',
      (tester) async {
    tester.view.physicalSize = const Size(480, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync('uni_date_only_');
    final file = File.fromUri(directory.uri.resolve('schedule.sqlite'));
    var db = AppDatabase(NativeDatabase(file));
    addTearDown(() async {
      await db.close();
      for (final file in directory.listSync().whereType<File>()) {
        file.deleteSync();
      }
      directory.deleteSync();
    });

    await _open(tester, db, const DocumentImportChatScreen());
    final pick = find.byKey(const Key('document-import-pick-button'));
    await tester.tap(pick);
    await tester.pumpAndSettle();
    expect(await db.select(db.assignments).get(), isEmpty);

    final edit = find.descendant(
      of: find.ancestor(of: find.text('日付のみの課題'), matching: find.byType(Card)),
      matching: find.text('編集'),
    );
    await _show(tester, edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final date = find.text('日付を選択（必須）');
    await tester.ensureVisible(date);
    await tester.tap(date);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Switch to input'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
          of: find.byType(DatePickerDialog), matching: find.byType(TextField)),
      '09/03/2025',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final noTime = find.widgetWithText(SwitchListTile, '時刻指定なし');
    await tester.ensureVisible(noTime);
    await tester.tap(noTime);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('candidate-editor-save')));
    await tester.pumpAndSettle();

    final selectAll = find.text('すべて選択');
    await _show(tester, selectAll);
    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('document-confirm-button')));
    await tester.pumpAndSettle();
    await _show(tester, find.text('2件を登録しました'));
    expect(find.text('2件を登録しました'), findsOneWidget);
    final inserted = await db.select(db.assignments).get();
    expect({
      for (final row in inserted) row.title: row.dueDateOnly
    }, {
      '日付のみの課題': true,
      '23:59指定の課題': false,
    });

    // Simulate an installation from the v20 build with its original import
    // requests intact and without the assignment-level precision column.
    await db
        .customStatement('ALTER TABLE assignments DROP COLUMN due_date_only');
    await db.customStatement('PRAGMA user_version = 20');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    final assignments = await db.select(db.assignments).get();
    expect({
      for (final row in assignments) row.title: row.dueDateOnly
    }, {
      '日付のみの課題': true,
      '23:59指定の課題': false,
    });
    expect(assignments.map((row) => row.dueAt.toUtc()).toSet(), {
      DateTime.utc(2025, 9, 3, 14, 59),
    });

    // A normal list reads the real local repository after reopening.
    await _open(tester, db, const AssignmentListScreen());
    final dateOnly = find.text('期限切れ · 9月3日（時刻指定なし）');
    final timed = find.text('期限切れ · 9/3 23:59');
    await _show(tester, dateOnly);
    expect(dateOnly, findsOneWidget);
    await _show(tester, timed);
    expect(timed, findsOneWidget);

    await _open(tester, db, const DocumentImportChatScreen());
    await _show(tester, pick);
    await tester.tap(pick);
    await tester.pumpAndSettle();
    expect(find.text('登録済み'), findsNWidgets(2));
    final confirm = find.byKey(const Key('document-confirm-button'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(await db.select(db.assignments).get(), unorderedEquals(assignments));
  });
}

Future<void> _open(
    WidgetTester tester, AppDatabase database, Widget screen) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(AppConfig.demoForTesting()),
      appDatabaseProvider.overrideWithValue(database),
      activeScheduleContextProvider.overrideWithValue(demoScheduleContext),
      documentFilePickerProvider.overrideWithValue(const _DateOnlyFixture()),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

Future<void> _show(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(target, 180, scrollable: scrollable);
  await tester.pumpAndSettle();
}

class _DateOnlyFixture implements DocumentFilePicker {
  const _DateOnlyFixture();

  @override
  Future<DocumentSelectedFile> pick() async {
    final bytes = Uint8List.fromList(utf8.encode(
      '課題名：日付のみの課題\n提出期限：2025/09/03\n\n'
      '課題名：23:59指定の課題\n提出期限：2025/09/03 23:59 JST\n',
    ));
    return DocumentSelectedFile.validate(
      extension: 'txt',
      declaredSize: bytes.length,
      bytes: bytes,
    );
  }
}
