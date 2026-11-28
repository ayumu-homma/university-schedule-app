import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/features/auth/application/auth_providers.dart';
import 'package:university_schedule_mobile/features/auth/data/supabase_auth_repository.dart';
import 'package:university_schedule_mobile/features/auth/domain/auth_models.dart';

import 'package:drift/native.dart';
import 'package:university_schedule_mobile/features/onboarding/data/drift_onboarding_local_store.dart';
import 'package:university_schedule_mobile/features/onboarding/domain/onboarding_models.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';

import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/features/onboarding/application/onboarding_providers.dart';
import 'package:university_schedule_mobile/features/timetable/application/schedule_sync_runtime.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';

void main() {
  test('expired offline start keeps the owner scope and waits to sync',
      () async {
    final fixture = _AuthProbe();
    addTearDown(fixture.dispose);
    await _writeCompleteBootstrap(DriftOnboardingLocalStore(fixture.database));
    await fixture.restoreExpiredSession();
    await fixture.refreshExpectation(isA<AuthRetryableFetchException>());

    final state = await fixture.container.read(authStateProvider.future);
    expect(state.needsTokenRefresh, isTrue);
    expect(fixture.container.read(currentAuthSessionProvider)?.userId, _userId);
    final profile =
        await fixture.container.read(onboardingControllerProvider.future);
    expect(profile?.userId, _userId);
    expect(fixture.container.read(activeScheduleContextProvider)?.ownerUserId,
        _userId);
    final sub =
        fixture.container.listen(scheduleSyncRuntimeProvider, (_, __) {});
    addTearDown(sub.close);
    final status = fixture.container.read(scheduleSyncRuntimeProvider);
    expect(status.phase, ScheduleSyncPhase.waitingToRetry);
    expect(status.ownerUserId, _userId);
    final assignmentId = await fixture.container
        .read(scheduleRepositoryProvider)
        .createAssignment(
          ownerUserId: _userId,
          input: AssignmentInput(
              title: 'Cold-start pending fixture',
              dueAt: DateTime.utc(2026, 11, 29, 9)),
        );
    final queue = await fixture.database.syncQueueDao
        .watchActionableMutations(_userId)
        .first;
    expect(queue.map((entry) => entry.entityId), [assignmentId]);
    expect(fixture.nonAuthRequests, 0);

    final signedOut = fixture.repository.watchAuthState().firstWhere(
          (state) => state.event == AuthEvent.signedOut,
        );
    await fixture.repository.signOut();
    expect((await signedOut).session, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(fixture.container.read(currentAuthSessionProvider), isNull);
    expect(fixture.container.read(activeScheduleContextProvider), isNull);
    expect(fixture.container.read(scheduleSyncRuntimeProvider).phase,
        ScheduleSyncPhase.disabled);
    final retained = await fixture.database.syncQueueDao
        .watchActionableMutations(_userId)
        .first;
    expect(retained.map((entry) => entry.entityId), [assignmentId]);
    expect(fixture.nonAuthRequests, 0);
  });

  test('offline startup cannot open another user cache', () async {
    final fixture = _AuthProbe(userId: 'unrelated-fixture-user');
    addTearDown(fixture.dispose);
    await _writeCompleteBootstrap(DriftOnboardingLocalStore(fixture.database));
    await fixture.restoreExpiredSession();
    final state = await fixture.container.read(authStateProvider.future);
    expect(state.needsTokenRefresh, isTrue);
    expect(await fixture.container.read(onboardingControllerProvider.future),
        isNull);
    expect(fixture.container.read(activeScheduleContextProvider), isNull);
    expect(fixture.nonAuthRequests, 0);
  });

  test('refresh success restores online authentication for the same owner',
      () async {
    final fixture = _AuthProbe();
    addTearDown(fixture.dispose);
    await fixture.restoreExpiredSession();
    final initial = await fixture.container.read(authStateProvider.future);
    expect(initial.needsTokenRefresh, isTrue);

    final refreshed = fixture.repository.watchAuthState().firstWhere(
          (state) => state.event == AuthEvent.tokenRefreshed,
        );
    fixture.online = true;
    await fixture.client.auth.refreshSession();
    final recovered = await refreshed;
    expect(recovered.needsTokenRefresh, isFalse);
    expect(recovered.session?.userId, _userId);
    expect(fixture.client.auth.currentSession?.isExpired, isFalse);
  });

  test('server revocation clears local user scope and emits signedOut',
      () async {
    final fixture = _AuthProbe(revoked: true);
    addTearDown(fixture.dispose);
    await fixture.restoreExpiredSession();
    await fixture.refreshExpectation(isA<AuthApiException>());

    final state = await fixture.container.read(authStateProvider.future);
    expect(state.event, AuthEvent.signedOut);
    expect(state.needsTokenRefresh, isFalse);
    expect(fixture.client.auth.currentSession, isNull);
    expect(fixture.container.read(currentAuthSessionProvider), isNull);
  });
}

const _userId = 'cold-start-auth-fixture';
const _baseUrl = 'http://127.0.0.1:54321';

class _AuthProbe {
  _AuthProbe({bool revoked = false, this.userId = _userId}) {
    client = SupabaseClient(
      _baseUrl,
      'fixture-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: true),
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/logout') {
          return http.Response('', 204);
        }
        if (request.url.path != '/auth/v1/token') {
          nonAuthRequests++;
          throw StateError(
              'Unexpected data request during the auth-only probe');
        }
        if (online && !revoked) {
          return http.Response(
            jsonEncode(
                _sessionFixture(DateTime.now().add(const Duration(hours: 1)))),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (!revoked) {
          throw http.ClientException('Synthetic offline fixture');
        }
        return http.Response(
          '{"error_code":"refresh_token_not_found","message":"Synthetic revocation"}',
          400,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    client.auth.stopAutoRefresh();
    final config = AppConfig.validated(
      environment: 'test',
      demoMode: false,
      supabaseUrl: _baseUrl,
      supabasePublishableKey: 'fixture-publishable-key',
    );
    repository = SupabaseAuthRepository(
      client: client,
      config: config,
      sessionStorage: const EmptyLocalStorage(),
    );
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        appConfigProvider.overrideWithValue(config),
        supabaseClientProvider.overrideWithValue(client),
        appDatabaseProvider.overrideWithValue(database),
      ],
    );
  }

  final String userId;
  final database = AppDatabase(NativeDatabase.memory());
  bool online = false;
  int nonAuthRequests = 0;
  late final SupabaseClient client;
  late final SupabaseAuthRepository repository;
  late final ProviderContainer container;
  late final String persistedSession;

  Map<String, Object> _sessionFixture(DateTime exp) {
    String encodePart(Map<String, Object> data) =>
        base64Url.encode(utf8.encode(jsonEncode(data))).replaceAll('=', '');
    final token = '${encodePart({'alg': 'HS256'})}.${encodePart({
          'exp': exp.millisecondsSinceEpoch ~/ 1000
        })}.synthetic';
    return {
      'access_token': token,
      'token_type': 'bearer',
      'refresh_token': 'fixture-only',
      'user': {
        'id': userId,
        'app_metadata': {},
        'user_metadata': {},
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
      },
    };
  }

  Future<void> restoreExpiredSession() async {
    final expired = DateTime.now().subtract(const Duration(hours: 2));
    persistedSession = jsonEncode(_sessionFixture(expired));
    // Match the pinned SDK startup sequence before the application subscribes.
    // ignore: invalid_use_of_internal_member
    await client.auth.setInitialSession(persistedSession);
    expect(client.auth.currentSession?.isExpired, isTrue);
  }

  Future<void> refreshExpectation(Matcher matcher) async {
    final event = Completer<void>();
    final subscription = client.auth.onAuthStateChange.listen(
      (state) {
        if (state.event == AuthChangeEvent.signedOut && !event.isCompleted) {
          event.complete();
        }
      },
      onError: (Object error) {
        if (!event.isCompleted) event.complete();
      },
    );
    try {
      await expectLater(
          client.auth.recoverSession(persistedSession), throwsA(matcher));
      await event.future.timeout(const Duration(seconds: 5));
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> dispose() async {
    container.dispose();
    await client.dispose();
    await database.close();
  }
}

const _ownerUserId = _userId;
const _universityId = 'university-offline';
const _termId = 'term-offline';
const _calendarId = 'calendar-offline';

Future<void> _writeCompleteBootstrap(DriftOnboardingLocalStore store) {
  final updatedAt = DateTime.utc(2026, 4, 1, 0, 0);
  return store.replaceBootstrap(
    OnboardingBootstrapPayload(
      profile: OnboardingProfile(
        userId: _ownerUserId,
        status: OnboardingStatus.complete,
        displayName: 'オフライン学生',
        userType: OnboardingUserType.undergraduate,
        universityId: _universityId,
        entryAcademicYear: 2026,
        onboardingStep: 'complete',
        onboardingCompletedAt: updatedAt,
        updatedAt: updatedAt,
        activeTerm: const ActiveTermSummary(
          id: _termId,
          name: '2026年度 前学期',
          academicYear: 2026,
        ),
        primaryCalendarId: _calendarId,
      ),
      term: OnboardingTermRecord(
        id: _termId,
        universityId: _universityId,
        ownerUserId: _ownerUserId,
        name: '2026年度 前学期',
        academicYear: 2026,
        startDate: DateTime.utc(2026, 4, 1),
        endDate: DateTime.utc(2026, 9, 30),
        termType: 'semester',
        updatedAt: updatedAt,
        version: 1,
      ),
      calendar: OnboardingCalendarRecord(
        id: _calendarId,
        ownerUserId: _ownerUserId,
        name: '個人予定',
        defaultVisibility: 'PRIVATE',
        updatedAt: updatedAt,
      ),
      periodSettings: [
        OnboardingPeriodSettingRecord(
          id: 'period-offline',
          ownerUserId: _ownerUserId,
          universityId: _universityId,
          termId: _termId,
          dayOfWeek: DateTime.monday,
          periodNo: 1,
          startTimeMinutes: 9 * 60,
          endTimeMinutes: 10 * 60 + 30,
          updatedAt: updatedAt,
          version: 1,
        ),
      ],
    ),
  );
}
