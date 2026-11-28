import 'package:drift/drift.dart';
import 'package:shared_domain/shared_domain.dart' show JapanTime;

import '../../../local_db/app_database.dart';

class StudyPlanDraftStore {
  const StudyPlanDraftStore(
    this.database, {
    required this.ownerUserId,
    required this.termId,
    required this.assignmentId,
  });

  final AppDatabase database;
  final String ownerUserId;
  final String termId;
  final String assignmentId;

  SimpleSelectStatement<$StudyPlanDraftsTable, StudyPlanDraft> _forAssignment({
    int? dayKey,
    (int, int)? validDays,
  }) {
    final drafts = database.studyPlanDrafts;
    return database.select(drafts)
      ..where((row) =>
          row.ownerUserId.equals(ownerUserId) &
          row.termId.equals(termId) &
          row.assignmentId.equals(assignmentId) &
          (dayKey == null ? const Constant(true) : row.dayKey.equals(dayKey)) &
          (validDays == null
              ? const Constant(true)
              : row.dayKey.isBetweenValues(validDays.$1, validDays.$2)));
  }

  Future<StudyPlanDraft?> latest({(int, int)? validDays}) =>
      (_forAssignment(validDays: validDays)
            ..orderBy([(row) => OrderingTerm.desc(row.recency)])
            ..limit(1))
          .getSingleOrNull();

  Future<StudyPlanDraft?> forDay(int dayKey) =>
      _forAssignment(dayKey: dayKey).getSingleOrNull();

  Future<StudyPlanDraft?> latestForPlanning(int firstDay) =>
      database.transaction(() async {
        final assignment = await _assignment();
        if (assignment == null) return null;
        final deadline = JapanTime.civil(assignment.dueAt);
        final lastDay =
            deadline.year * 10000 + deadline.month * 100 + deadline.day;
        return latest(validDays: (firstDay, lastDay));
      });

  Future<Assignment?> _assignment() => (database.select(database.assignments)
        ..where((row) =>
            row.id.equals(assignmentId) &
            row.ownerUserId.equals(ownerUserId) &
            row.deletedAt.isNull()))
      .getSingleOrNull();

  Future<void> save({
    required int dayKey,
    required int? remainingMinutes,
    required int? minimumMinutes,
    required int startMinute,
    required int endMinute,
  }) =>
      database.transaction(() async {
        if (await _assignment() == null) return;
        final previous = await latest();
        await database.into(database.studyPlanDrafts).insertOnConflictUpdate(
              StudyPlanDraft(
                ownerUserId: ownerUserId,
                termId: termId,
                assignmentId: assignmentId,
                dayKey: dayKey,
                remainingMinutes: remainingMinutes,
                minimumMinutes: minimumMinutes,
                startMinute: startMinute,
                endMinute: endMinute,
                recency: (previous?.recency ?? 0) + 1,
              ),
            );
      });
}
