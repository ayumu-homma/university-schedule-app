import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_domain/shared_domain.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/features/assignment/presentation/assignment_list_screen.dart';
import 'package:university_schedule_mobile/features/document_import/application/document_import_controller.dart';
import 'package:university_schedule_mobile/features/document_import/data/document_file_picker.dart';
import 'package:university_schedule_mobile/features/document_import/data/local_demo_pdf.dart';
import 'package:university_schedule_mobile/features/document_import/domain/document_import_models.dart';
import 'package:university_schedule_mobile/features/document_import/presentation/document_import_chat_screen.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';

void main() {
  testWidgets('quick add reviews the bundled PDF and saves only confirmed rows',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // The picker boundary returns another PDF with the same filename semantics
    // and a valid signature, but a different document hash.
    final bundled = await rootBundle.load(LocalDemoPdf.assetPath);
    final bytes = bundled.buffer
        .asUint8List(bundled.offsetInBytes, bundled.lengthInBytes);
    final anotherPdf = Uint8List.fromList([...bytes, 10, 37, 32, 88, 10]);
    final router = GoRouter(
      initialLocation: '/assignments',
      routes: [
        GoRoute(
            path: '/assignments',
            builder: (_, __) => const AssignmentListScreen()),
        GoRoute(
            path: '/document-import',
            builder: (_, __) => const DocumentImportChatScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(AppConfig.demoForTesting()),
        appDatabaseProvider.overrideWithValue(db),
        activeScheduleContextProvider.overrideWithValue(demoScheduleContext),
        documentFilePickerProvider.overrideWithValue(_OtherPdf(anotherPdf)),
        supabaseClientProvider.overrideWith((_) =>
            throw StateError('Local demo must not use a network client.')),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('資料から予定を見つける'));
    await tester.pumpAndSettle();

    final pick = find.text('TXT・見本PDFを選ぶ');
    await tester.tap(pick);
    await tester.pumpAndSettle();
    expect(find.text('UTF-8のTXTか、このアプリの見本PDFを選んでください。'), findsOneWidget);
    expect(await db.select(db.documentCandidatesCache).get(), isEmpty);

    final sample = find.text('見本PDFで試す');
    await tester.tap(sample);
    await tester.pumpAndSettle();
    final scope = ProviderScope.containerOf(
        tester.element(find.byKey(const Key('document-import-screen'))));
    final batch =
        scope.read(documentImportControllerProvider).requireValue.batch!;
    expect(batch.mediaType, DocumentMediaType.pdf);
    expect(batch.contentHash, LocalDemoPdf.contentHash);
    expect(batch.candidates, hasLength(3));
    expect(batch.candidates.every((row) => !row.isSelected), isTrue);
    expect(await db.select(db.assignments).get(), isEmpty);
    expect(await db.select(db.exams).get(), isEmpty);

    final beforeReject = find.text('すべて選択');
    await _show(tester, beforeReject);
    await tester.tap(beforeReject);
    await tester.pumpAndSettle();
    expect(find.text('選択した2件を登録'), findsOneWidget);
    final selectedBeforeRejection = scope
        .read(documentImportControllerProvider)
        .requireValue
        .batch!
        .candidates
        .where((candidate) => candidate.isSelected)
        .map((candidate) => candidate.localId)
        .toSet();
    final cachedBeforeRejection =
        await db.select(db.documentCandidatesCache).get();

    await _show(tester, pick);
    await tester.tap(pick);
    await tester.pumpAndSettle();
    final rejectedName = find.textContaining('other-schedule.pdf');
    await _show(tester, rejectedName);
    expect(rejectedName, findsOneWidget);
    expect(find.textContaining('private-folder'), findsNothing);
    expect(find.text('新しい候補は0件です。登録できません。'), findsOneWidget);
    expect(find.text('見本PDFの模擬抽出'), findsNothing);
    expect(find.byKey(const Key('document-confirm-button')), findsNothing);
    await scope
        .read(documentImportControllerProvider.notifier)
        .confirmSelected();
    expect(await db.select(db.assignments).get(), isEmpty);
    expect(await db.select(db.exams).get(), isEmpty);
    expect(await db.select(db.documentCandidatesCache).get(),
        unorderedEquals(cachedBeforeRejection));

    final resume = find.text('前の見本PDFのレビューを再開');
    await _show(tester, resume);
    await tester.tap(resume);
    await tester.pumpAndSettle();
    expect(find.textContaining('other-schedule.pdf'), findsNothing);
    final restored =
        scope.read(documentImportControllerProvider).requireValue.batch!;
    expect(restored.sourceId, batch.sourceId);
    expect(
      restored.candidates
          .where((candidate) => candidate.isSelected)
          .map((candidate) => candidate.localId)
          .toSet(),
      selectedBeforeRejection,
    );

    final source = find.text('見本PDF p.1 の原文を表示');
    await _show(tester, source);
    await tester.tap(source);
    await tester.pumpAndSettle();
    final original = find.byType(SelectableText);
    expect(tester.widget<SelectableText>(original).data,
        contains('提出期限：2026/12/14 17:00 JST'));
    expect(tester.widget<SelectableText>(original).data, contains('提出期限：未定'));
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    final evidence = find.textContaining('p.1  観察レポート');
    await _show(tester, evidence);
    expect(evidence, findsOneWidget);
    expect(find.textContaining('2026/12/14 17:00 JST'), findsOneWidget);
    expect(find.text('要確認'), findsOneWidget);
    final edit = find.descendant(
      of: find.ancestor(of: find.text('観察レポート'), matching: find.byType(Card)),
      matching: find.text('編集'),
    );
    await _show(tester, edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final date = find.text('2026/12/15');
    await tester.ensureVisible(date);
    await tester.tap(date);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(DatePickerDialog), matching: find.text('14')));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('candidate-editor-save')));
    await tester.pumpAndSettle();

    final unresolved = find.text('期限未確定（編集が必要）');
    await _show(tester, unresolved);
    expect(unresolved, findsOneWidget);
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
    final assignment = await db.select(db.assignments).getSingle();
    expect(assignment.title, '観察レポート');
    expect(assignment.dueAt.toUtc(), DateTime.utc(2026, 12, 14, 8));
    final exam = await db.select(db.exams).getSingle();
    expect(exam.title, '確認テスト');
    expect(exam.startAt.toUtc(), DateTime.utc(2026, 12, 16, 1, 40));
    expect(exam.endAt.toUtc(), DateTime.utc(2026, 12, 16, 3, 10));
    expect(exam.room, 'A101');
    await _show(tester, evidence);
    expect(find.text('要確認'), findsNothing);
    expect(find.text('登録済み'), findsWidgets);

    await _show(tester, sample);
    await tester.tap(sample);
    await tester.pumpAndSettle();
    final replay =
        scope.read(documentImportControllerProvider).requireValue.batch!;
    expect(
        replay.candidates.where((candidate) =>
            candidate.reviewState == DocumentCandidateReviewState.confirmed),
        hasLength(2));
    final reviewedReport = replay.candidates.singleWhere(
      (review) => review.candidate.title == '観察レポート',
    );
    expect(reviewedReport.candidate.warnings, isNotEmpty);
    await _show(tester, evidence);
    expect(evidence, findsOneWidget);
    expect(find.text('要確認'), findsNothing);
    expect(await db.select(db.assignments).getSingle(), assignment);
    expect(await db.select(db.exams).getSingle(), exam);
  });
}

Future<void> _show(WidgetTester tester, Finder target) async {
  final scrollable = find.byType(Scrollable).first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(target, 170, scrollable: scrollable);
  await tester.pumpAndSettle();
}

class _OtherPdf implements DocumentFilePicker {
  const _OtherPdf(this.bytes);

  final Uint8List bytes;

  @override
  Future<DocumentSelectedFile> pick() async => DocumentSelectedFile.validate(
        extension: 'pdf',
        declaredSize: bytes.length,
        bytes: bytes,
        localPdfName: 'private-folder/other-schedule.pdf',
      );
}
