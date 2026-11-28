import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:university_schedule_mobile/app/theme/app_theme.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/features/document_import/application/document_import_controller.dart';
import 'package:university_schedule_mobile/features/document_import/data/document_file_picker.dart';
import 'package:university_schedule_mobile/features/document_import/domain/document_import_models.dart';
import 'package:university_schedule_mobile/features/document_import/presentation/document_import_chat_screen.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';
import 'package:university_schedule_mobile/local_db/app_database_provider.dart';

void main() {
  testWidgets('public facts: a wrong date can be corrected before confirmation',
      (tester) async {
    final database = await _openTxt(tester, 'structured.txt');
    final state = _reviewState(tester);
    expect(state.batch!.candidates, hasLength(3));
    expect(await database.select(database.assignments).get(), isEmpty);

    final wrongEvidence = find.textContaining('2025/04/14 12:59 JST');
    await _show(tester, wrongEvidence);
    expect(wrongEvidence, findsOneWidget);
    final edit = find.descendant(
      of: _candidateCard('CMU 15-281 HW9'),
      matching: find.text('編集'),
    );
    await _show(tester, edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();

    final date = find.text('2025/04/14');
    await tester.ensureVisible(date);
    await tester.tap(date);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.text('12'),
    ));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('2025/04/12'), findsOneWidget);
    await tester.tap(find.byKey(const Key('candidate-editor-save')));
    await tester.pumpAndSettle();
    await _show(tester, wrongEvidence);
    expect(wrongEvidence, findsOneWidget);

    final dateOnlyEvidence = find.textContaining('提出期限：2026/11/16');
    await _show(tester, dateOnlyEvidence);
    expect(dateOnlyEvidence, findsOneWidget);
    final unavailable = find.descendant(
      of: _candidateCard('CMU 15-410 Project 3'),
      matching: find.byType(Checkbox),
    );
    await _show(tester, unavailable);
    expect(tester.widget<Checkbox>(unavailable).onChanged, isNull);
    final unresolved = _reviewState(tester).batch!.candidates.singleWhere(
          (review) => review.candidate.title == 'CMU 15-410 Project 3',
        );
    expect(unresolved.candidate.dueAt, isNull);
    expect(unresolved.isSelected, isFalse);
    expect(await database.select(database.assignments).get(), isEmpty);

    final selectAll = find.text('すべて選択');
    await _show(tester, selectAll);
    await tester.tap(selectAll);
    await tester.pumpAndSettle();
    expect(find.text('選択した2件を登録'), findsOneWidget);
    await tester.tap(find.byKey(const Key('document-confirm-button')));
    await tester.pumpAndSettle();
    final confirmation = find.text('2件を登録しました');
    await _show(tester, confirmation);
    expect(confirmation, findsOneWidget);
    final rows = await database.select(database.assignments).get();
    expect(rows, hasLength(2));
    expect({
      for (final row in rows) row.title: row.dueAt.toUtc()
    }, {
      'CMU 15-281 HW9': DateTime.utc(2025, 4, 12, 3, 59),
      'CMU 15-281 HW10': DateTime.utc(2025, 4, 19, 3, 59),
    });
    expect(await database.select(database.exams).get(), isEmpty);
  });

  testWidgets('unlabelled public dates yield no TXT candidates or saves',
      (tester) async {
    final database = await _openTxt(tester, 'table-style.txt');
    expect(find.textContaining('0件の候補が見つかりました'), findsOneWidget);
    expect(_reviewState(tester).batch!.candidates, isEmpty);
    final confirm = find.byKey(const Key('document-confirm-button'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(await database.select(database.assignments).get(), isEmpty);
    expect(await database.select(database.exams).get(), isEmpty);
  });
}

Future<AppDatabase> _openTxt(WidgetTester tester, String fixture) async {
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(AppConfig.demoForTesting()),
      appDatabaseProvider.overrideWithValue(database),
      documentImportOwnerIdProvider.overrideWithValue('public-fixture-owner'),
      documentFilePickerProvider.overrideWithValue(_FixturePicker(fixture)),
      supabaseClientProvider.overrideWith(
        (_) => throw StateError('Local TXT must not use a network client.'),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const DocumentImportChatScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('document-import-pick-button')));
  await tester.pumpAndSettle();
  return database;
}

DocumentImportViewState _reviewState(WidgetTester tester) {
  final scope = ProviderScope.containerOf(
    tester.element(find.byKey(const Key('document-import-screen'))),
  );
  return scope.read(documentImportControllerProvider).requireValue;
}

Finder _candidateCard(String title) => find.ancestor(
      of: find.text(title),
      matching: find.byType(Card),
    );

Future<void> _show(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(target, 220, scrollable: scrollable);
  await tester.pumpAndSettle();
}

class _FixturePicker implements DocumentFilePicker {
  const _FixturePicker(this.fixture);

  final String fixture;

  @override
  Future<DocumentSelectedFile> pick() async {
    final bytes =
        File('test/fixtures/document_import_cmu/$fixture').readAsBytesSync();
    return DocumentSelectedFile.validate(
      extension: 'txt',
      declaredSize: bytes.length,
      bytes: bytes,
    );
  }
}
