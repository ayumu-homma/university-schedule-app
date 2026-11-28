import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_domain/shared_domain.dart';
import 'package:university_schedule_mobile/app/demo_first_use.dart';
import 'package:university_schedule_mobile/features/document_import/data/document_import_gateway.dart';
import 'package:university_schedule_mobile/features/document_import/data/drift_document_import_repository.dart';
import 'package:university_schedule_mobile/features/document_import/domain/document_import_models.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart'
    show AppDatabase;
import 'package:university_schedule_mobile/local_db/demo_seed.dart';

void main() {
  test('own timetable and selected TXT assignment survive database reopen',
      () async {
    final temp = await Directory.systemTemp.createTemp('schedule-first-use-');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/schedule.sqlite');
    var database = AppDatabase(NativeDatabase(file));
    addTearDown(() => database.close());
    final store = DemoFirstUseStore(database);
    expect(await store.load(), isNull);
    await store.choose(DemoFirstUseChoice.ownSchedule);
    await store.choose(DemoFirstUseChoice.sample);
    expect(await store.load(), DemoFirstUseChoice.ownSchedule);
    expect(await store.loadSavedChoice(), DemoFirstUseChoice.ownSchedule);
    expect(await database.select(database.userCourses).get(), isEmpty);
    expect(await database.select(database.assignments).get(), isEmpty);
    expect(await database.select(database.events).get(), isEmpty);

    final schedule = DriftScheduleRepository(database);
    final templates = await schedule.searchTemplates(
      universityId: demoUniversityId,
      academicYear: demoScheduleContext.academicYear,
      termId: demoTermId,
    );
    final template = templates.firstWhere((course) => course.room == 'A101');
    await schedule.copyTemplate(
      templateId: template.id,
      ownerUserId: demoUserId,
      termId: demoTermId,
    );

    final importer = DriftDocumentImportRepository(
      db: database,
      gateway: LocalTextDocumentImportGateway(ownerUserId: demoUserId),
      clock: () => DateTime.utc(2026, 12, 14),
      authenticatedUserId: () => demoUserId,
    );
    final original = _textFile('2026/12/14 17:00');
    final cancelled = DocumentImportCancellation()..cancel();
    await expectLater(importer.analyze(original, cancellation: cancelled),
        throwsA(isA<DocumentImportFailure>()));
    expect(await database.select(database.documentSourcesCache).get(), isEmpty);

    final batch = await importer.analyze(original);
    expect(batch.candidates, hasLength(2));
    final dated =
        batch.candidates.singleWhere((row) => row.candidate.dueAt != null);
    final undated =
        batch.candidates.singleWhere((row) => row.needsLocalTextDeadline);
    expect(dated.candidate.dueAt, DateTime.utc(2026, 12, 14, 8));
    expect(undated.canConfirm, isFalse);
    expect(dated.canConfirm, isFalse);
    await importer.updateCandidate(
      ownerUserId: demoUserId,
      candidateLocalId: dated.localId,
      edit: DocumentCandidateEdit(candidate: dated.candidate),
      action: 'select',
    );
    await importer.confirm(
        ownerUserId: demoUserId, candidateLocalId: dated.localId);
    final replay = await importer.analyze(original);
    expect(replay.sourceId, batch.sourceId);
    expect(
      replay.candidates
          .singleWhere((row) => row.localId == dated.localId)
          .reviewState,
      DocumentCandidateReviewState.confirmed,
    );
    final revised = await importer.analyze(_textFile('2026/12/15 17:00'));
    expect(revised.sourceId, isNot(batch.sourceId));
    expect(
      revised.candidates
          .singleWhere((row) => row.candidate.dueAt != null)
          .candidate
          .dueAt,
      DateTime.utc(2026, 12, 15, 8),
    );
    expect(revised.candidates.where((row) => row.canConfirm), isEmpty);

    await database.close();
    database = AppDatabase(NativeDatabase(file));
    expect(await DemoFirstUseStore(database).load(),
        DemoFirstUseChoice.ownSchedule);
    expect(await DemoFirstUseStore(database).loadSavedChoice(),
        DemoFirstUseChoice.ownSchedule);
    final course = await database.select(database.userCourses).getSingle();
    final assignment = await database.select(database.assignments).getSingle();
    expect((course.title, course.room), (template.title, 'A101'));
    expect(assignment.title, '架空ゼミのレポート');
    expect(assignment.dueAt.toUtc(), DateTime.utc(2026, 12, 14, 8));
  });

  test('sample retains the ordinary demo timetable and existing users keep it',
      () async {
    final fresh = AppDatabase(NativeDatabase.memory());
    try {
      final freshStore = DemoFirstUseStore(fresh);
      await freshStore.choose(DemoFirstUseChoice.sample);
      expect(await freshStore.load(), DemoFirstUseChoice.sample);
      expect(await fresh.select(fresh.userCourses).get(), isNotEmpty);
    } finally {
      await fresh.close();
    }

    final previous = AppDatabase(NativeDatabase.memory());
    addTearDown(previous.close);
    await DriftDemoSeeder(previous).seed();
    final oldCourses = await previous.select(previous.userCourses).get();
    expect(await DemoFirstUseStore(previous).load(), DemoFirstUseChoice.sample);
    expect(await previous.select(previous.userCourses).get(), oldCourses);
  });
}

DocumentSelectedFile _textFile(String deadline) {
  final bytes = Uint8List.fromList(utf8.encode(
    '課題名：架空ゼミのレポート\n提出期限：$deadline\n\n'
    '課題名：架空ゼミの発表メモ\n提出期限：未定\n',
  ));
  return DocumentSelectedFile.validate(
    extension: 'txt',
    declaredSize: bytes.length,
    bytes: bytes,
  );
}
