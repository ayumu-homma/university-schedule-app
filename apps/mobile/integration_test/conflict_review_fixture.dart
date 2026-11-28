import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:university_schedule_mobile/app/theme/app_theme.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/core/native/sqlite_identity_handshake.dart';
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
import 'package:university_schedule_mobile/shared/widgets/mvp_scaffold.dart';

const _ownerUserId = 'sync-controller-owner';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await const SqliteIdentityHandshake().verify(force: true);
  final database = local.AppDatabase(NativeDatabase.memory());
  final queue = DriftSyncQueue(database, ownerUserId: _ownerUserId);
  final store = DriftScheduleSyncStore(database, ownerUserId: _ownerUserId);
  await _seedAssignmentConflict(database, queue, store,
      DateTime.utc(2026, 7, 11, 10), DateTime.utc(2026, 7, 11, 9));
  runApp(ProviderScope(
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
      scheduleSyncRuntimeProvider
          .overrideWith(_RecordingSyncRuntimeController.new),
      demoAppControllerProvider.overrideWith(_ControllerUnderTest.new),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: MvpScaffoldBannerScope(
        banner: _SQLiteReadback(database: database),
        child: const SettingsScreen(),
      ),
    ),
  ));
}

class _SQLiteReadback extends StatelessWidget {
  const _SQLiteReadback({required this.database});

  final local.AppDatabase database;

  @override
  Widget build(BuildContext context) {
    final assignment = database.select(database.assignments)
      ..where((row) => row.id.equals('fictional-assignment-id'));
    return StreamBuilder<local.Assignment>(
      stream: assignment.watchSingle(),
      builder: (context, saved) => StreamBuilder<int>(
        stream: database.syncQueueDao.watchActionableCount(_ownerUserId),
        builder: (context, queue) {
          final utc = saved.data?.dueAt.toUtc();
          final time = utc?.add(const Duration(hours: 9));
          final state = time == null || queue.data == null
              ? '読み込み中'
              : '保存済み ${time.hour}:${time.minute.toString().padLeft(2, '0')} ／ 競合${queue.data}件';
          return Material(
            color: Theme.of(context).colorScheme.surfaceContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('端末内試験・架空データ'),
                  Text(state),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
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
