import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/core/sync/drift_schedule_sync_store.dart';
import 'package:university_schedule_mobile/core/sync/drift_sync_queue.dart';
import 'package:university_schedule_mobile/core/sync/remote_schedule_gateway.dart';
import 'package:university_schedule_mobile/core/sync/sync_coordinator.dart';
import 'package:university_schedule_mobile/core/sync/sync_queue.dart';
import 'package:university_schedule_mobile/features/auth/application/auth_providers.dart';
import 'package:university_schedule_mobile/features/auth/domain/auth_models.dart';
import 'package:university_schedule_mobile/features/onboarding/application/onboarding_providers.dart';
import 'package:university_schedule_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:university_schedule_mobile/features/settings/presentation/settings_screen.dart';
import 'package:university_schedule_mobile/features/timetable/application/demo_app_controller.dart';
import 'package:university_schedule_mobile/features/timetable/application/schedule_sync_runtime.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart' as local;

void main() {
  test('server-wins conflict resolution re-enters the sync runtime', () async {
    final database = local.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final queue = DriftSyncQueue(database, ownerUserId: _ownerUserId);
    final store = DriftScheduleSyncStore(
      database,
      ownerUserId: _ownerUserId,
    );
    await _insertCourse(database, title: 'local edit', version: 2);
    await queue.enqueue(
      _courseMutation(
        operation: SyncOperation.update,
        baseVersion: 1,
        version: 2,
        title: 'local edit',
      ),
    );
    final claimed = await queue.claimNext(now: DateTime.utc(2026, 7, 10));
    await store.acknowledge(
      claimed!,
      ScheduleMutationAck(
        clientMutationId: claimed.clientMutationId,
        outcome: ScheduleMutationOutcome.conflict,
        entityType: 'user_course',
        entityId: 'course-1',
        operation: SyncOperation.update,
        change: _courseChange(
          cursor: 12,
          title: 'remote canonical',
          version: 2,
        ),
        replayed: false,
      ),
      acknowledgedAt: DateTime.utc(2026, 7, 10, 0, 1),
    );

    final runtimeControllers = <_RecordingSyncRuntimeController>[];
    final container = ProviderContainer(
      overrides: [
        scheduleSyncStoreProvider.overrideWithValue(store),
        scheduleSyncRuntimeProvider.overrideWith(() {
          final controller = _RecordingSyncRuntimeController();
          runtimeControllers.add(controller);
          return controller;
        }),
        demoAppControllerProvider.overrideWith(_ControllerUnderTest.new),
      ],
    );
    addTearDown(container.dispose);

    expect(
      container.read(scheduleSyncRuntimeProvider).phase,
      ScheduleSyncPhase.conflict,
    );

    await container
        .read(demoAppControllerProvider.notifier)
        .resolveSyncConflictServerWins(claimed.clientMutationId);

    final resolvedCourse =
        await database.timetableDao.courseById('course-1', _ownerUserId);
    expect(resolvedCourse?.title, 'remote canonical');
    expect(runtimeControllers.single.triggers, [SyncTrigger.localMutation]);
    expect(
      container.read(scheduleSyncRuntimeProvider).phase,
      ScheduleSyncPhase.synchronized,
    );
  });

  testWidgets('settings keeps the conflict on cancel and adopts the shown time',
      (tester) async {
    final database = local.AppDatabase(NativeDatabase.memory());
    final queue = DriftSyncQueue(database, ownerUserId: _ownerUserId);
    final store = DriftScheduleSyncStore(database, ownerUserId: _ownerUserId);
    final runtime = _RecordingSyncRuntimeController();
    final localDeadline = DateTime.utc(2026, 7, 11, 10);
    final serverDeadline = DateTime.utc(2026, 7, 11, 9);
    await tester.runAsync(() => _seedAssignmentConflict(
          database,
          queue,
          store,
          localDeadline,
          serverDeadline,
        ));

    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(AppConfig.validated(
          environment: 'test',
          demoMode: false,
          supabaseUrl: 'http://127.0.0.1:54321',
          supabasePublishableKey: 'sb_publishable_settings_widget_test',
        )),
        currentAuthSessionProvider
            .overrideWithValue(const AppAuthSession(userId: _ownerUserId)),
        onboardingControllerProvider.overrideWith(_ActiveSchedule.new),
        appDatabaseProvider.overrideWithValue(database),
        scheduleSyncStoreProvider.overrideWithValue(store),
        scheduleSyncRuntimeProvider.overrideWith(() => runtime),
        demoAppControllerProvider.overrideWith(_ControllerUnderTest.new),
      ],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Schedule sync'));
    await tester.tap(find.text('Schedule sync'));
    await tester.pumpAndSettle();
    await tester
        .runAsync(() => database.syncQueueDao.allMutations(_ownerUserId));
    await tester.pumpAndSettle();
    expect(find.text('架空課題'), findsOneWidget);
    expect(find.text('fictional-assignment-id'), findsNothing);

    final resolveButton = find.text('サーバー版');
    await tester.ensureVisible(resolveButton);
    await tester.tap(resolveButton);
    await tester.pumpAndSettle();
    expect(find.text('この端末の締切'), findsOneWidget);
    expect(find.text('2026/7/11 19:00'), findsOneWidget);
    expect(find.text('サーバーの締切'), findsOneWidget);
    expect(find.text('2026/7/11 18:00'), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(
        await tester.runAsync(() async {
          final mutation = (await queue.all()).single;
          return mutation.status;
        }),
        SyncMutationStatus.conflict);
    expect(runtime.triggers, isEmpty);

    await tester.tap(resolveButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('サーバー版を使用'));
    await tester.runAsync(() async {
      await database.syncQueueDao
          .watchActionableMutations(_ownerUserId)
          .firstWhere((mutations) => mutations.isEmpty)
          .timeout(const Duration(seconds: 5));
    });
    await tester.pumpAndSettle();

    final assignment = await tester.runAsync(() => database.assignmentDao
        .assignmentById('fictional-assignment-id', _ownerUserId));
    expect(assignment?.dueAt.toUtc(), serverDeadline);
    expect(runtime.triggers, [SyncTrigger.localMutation]);
    expect(find.text('同期の競合'), findsNothing);
    expect(find.text('サーバー版で競合を解決しました。'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    // Let Drift retire its closed query stream after the provider is removed.
    await tester.pump(const Duration(milliseconds: 1));
    await database.close();
  });
}

class _ActiveSchedule extends OnboardingController {
  @override
  Future<OnboardingProfile> build() async => const OnboardingProfile(
        userId: _ownerUserId,
        status: OnboardingStatus.complete,
        universityId: 'fictional-university',
        activeTerm: ActiveTermSummary(
          id: 'fictional-term',
          name: '架空学期',
          academicYear: 2026,
        ),
        primaryCalendarId: 'fictional-calendar',
      );
}

Future<void> _seedAssignmentConflict(
  local.AppDatabase database,
  DriftSyncQueue queue,
  DriftScheduleSyncStore store,
  DateTime localDeadline,
  DateTime serverDeadline,
) async {
  const id = 'fictional-assignment-id';
  const title = '架空課題';
  final updatedAt = DateTime.utc(2026, 7, 10);
  await database.assignmentDao.upsertAssignment(
    local.AssignmentsCompanion.insert(
      id: id,
      ownerUserId: _ownerUserId,
      title: title,
      dueAt: localDeadline,
      updatedAt: Value(updatedAt),
      version: const Value(2),
    ),
  );
  final payload = {
    'id': id,
    'ownerUserId': _ownerUserId,
    'title': title,
    'dueAt': localDeadline.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'visibilityLevel': 'PRIVATE',
    'version': 2,
  };
  await queue.enqueue(PendingMutation(
    clientMutationId: 'assignment-conflict-mutation',
    ownerUserId: _ownerUserId,
    entityType: 'assignment',
    entityId: id,
    operation: SyncOperation.update,
    payload: payload,
    createdAt: updatedAt,
    baseVersion: 1,
  ));
  final claimed = (await queue.claimNext(now: updatedAt))!;
  await store.acknowledge(
    claimed,
    ScheduleMutationAck(
      clientMutationId: claimed.clientMutationId,
      outcome: ScheduleMutationOutcome.conflict,
      entityType: claimed.entityType,
      entityId: claimed.entityId,
      operation: claimed.operation,
      change: ScheduleDeltaChange(
        changeCursor: 2,
        entityType: claimed.entityType,
        entityId: claimed.entityId,
        operation: ScheduleDeltaOperation.upsert,
        serverVersion: 2,
        payload: {...payload, 'dueAt': serverDeadline.toIso8601String()},
      ),
      replayed: false,
    ),
    acknowledgedAt: updatedAt,
  );
}

class _ControllerUnderTest extends DemoAppController {
  @override
  Stream<DemoAppState> build() => const Stream.empty();
}

class _RecordingSyncRuntimeController extends ScheduleSyncRuntimeController {
  final triggers = <SyncTrigger>[];

  @override
  ScheduleSyncStatus build() {
    return const ScheduleSyncStatus(
      phase: ScheduleSyncPhase.conflict,
      ownerUserId: _ownerUserId,
    );
  }

  @override
  Future<SyncCoordinatorRunResult?> trigger(SyncTrigger trigger) async {
    triggers.add(trigger);
    state = const ScheduleSyncStatus(
      phase: ScheduleSyncPhase.synchronized,
      ownerUserId: _ownerUserId,
    );
    return null;
  }
}

const _ownerUserId = 'sync-controller-owner';

Future<void> _insertCourse(
  local.AppDatabase database, {
  required String title,
  required int version,
}) {
  return database.timetableDao.upsertCourse(
    local.UserCoursesCompanion.insert(
      id: 'course-1',
      ownerUserId: _ownerUserId,
      termId: 'term-1',
      title: title,
      normalizedTitle: title,
      dayOfWeek: const Value(1),
      periodNo: const Value(1),
      visibilityLevel: const Value('PRIVATE'),
      updatedAt: Value(DateTime.utc(2026, 7, 10)),
      version: Value(version),
    ),
  );
}

PendingMutation _courseMutation({
  required SyncOperation operation,
  required int? baseVersion,
  required int version,
  required String title,
}) {
  return PendingMutation(
    clientMutationId: 'conflict-mutation',
    ownerUserId: _ownerUserId,
    entityType: 'user_course',
    entityId: 'course-1',
    operation: operation,
    payload: _coursePayload(title: title, version: version),
    baseVersion: baseVersion,
    createdAt: DateTime.utc(2026, 7, 10),
  );
}

ScheduleDeltaChange _courseChange({
  required int cursor,
  required String title,
  required int version,
}) {
  return ScheduleDeltaChange(
    changeCursor: cursor,
    entityType: 'user_course',
    entityId: 'course-1',
    operation: ScheduleDeltaOperation.upsert,
    serverVersion: version,
    payload: _coursePayload(title: title, version: version),
  );
}

Map<String, Object?> _coursePayload({
  required String title,
  required int version,
}) {
  return {
    'id': 'course-1',
    'ownerUserId': _ownerUserId,
    'termId': 'term-1',
    'sourceTemplateId': null,
    'title': title,
    'normalizedTitle': title,
    'instructorName': null,
    'normalizedInstructorName': null,
    'dayOfWeek': 1,
    'periodNo': 1,
    'room': null,
    'color': null,
    'visibilityLevel': 'PRIVATE',
    'updatedAt': '2026-07-10T00:00:00Z',
    'deletedAt': null,
    'version': version,
  };
}
