import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_domain/shared_domain.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/core/time/app_clock.dart';
import 'package:university_schedule_mobile/features/assignment/data/study_plan_draft_store.dart';
import 'package:university_schedule_mobile/features/assignment/presentation/personal_study_plan_sheet.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';

import '../integration_test/support/date_time_picker_driver.dart';

void main() {
  testWidgets(
      'replans through the calendar editor, retains inputs and confirms adoption',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.utc(2026, 11, 29, 1, 35);
    final fixedStart = DateTime.utc(2026, 11, 29, 2);
    final fixedEnd = DateTime.utc(2026, 11, 29, 4);
    final deadline = DateTime.utc(2026, 11, 29, 4, 50);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository =
        DriftScheduleRepository(db, enableDemoData: true, clock: () => now);
    await repository.ensureDemoDataSeeded();
    final assignmentId = await repository.createAssignment(
      ownerUserId: demoUserId,
      input: AssignmentInput(title: 'レポートの計画', dueAt: deadline),
    );
    Future<void> block(String title, DateTime start, DateTime end) async {
      await repository.createEvent(
        ownerUserId: demoUserId,
        input: EventInput(
          calendarId: demoScheduleContext.primaryCalendarId,
          title: title,
          startAt: start,
          endAt: end,
        ),
      );
    }

    await block('固定の予定', fixedStart, fixedEnd);
    final selectedSchedule =
        StateProvider<ActiveScheduleContext?>((ref) => demoScheduleContext);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          activeScheduleContextProvider.overrideWith(
            (ref) => ref.watch(selectedSchedule),
          ),
          demoScheduleDataEnabledProvider.overrideWithValue(true),
          appConfigProvider.overrideWithValue(AppConfig.demoForTesting()),
          appClockProvider.overrideWithValue(_FixedClock(now)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () =>
                    showPersonalStudyPlan(context, ref, assignmentId),
                child: const Text('空きコマ計画を開く'),
              ),
            ),
          ),
        ),
      ),
    );
    final open = find.text('空きコマ計画を開く');
    final container =
        ProviderScope.containerOf(tester.element(open), listen: false);
    Future<void> openPlanner() async {
      await tester.tap(open);
      await tester.pumpAndSettle();
    }

    Future<void> tapWhenVisible(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await openPlanner();
    expect(find.text('残作業時間：未設定'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '90');
    await tester.enterText(find.byType(TextField).at(1), '30');
    await tester.pumpAndSettle();
    expect(find.text('この日の割付 50分・不足 40分'), findsOneWidget);

    await tapWhenVisible(find.text('別の予定を追加'));
    expect(find.text('予定を作成'), findsOneWidget);
    expect(find.text('2026/11/29 13:00 · 必須'), findsOneWidget);
    expect(find.text('2026/11/29 13:50 · 必須'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '追加の固定予定');
    await tapWhenVisible(find.byKey(const Key('event-save')));
    if (find.text('後で').evaluate().isNotEmpty) {
      await tapWhenVisible(find.text('後で'));
    }
    expect(find.text('この日の割付 0分・不足 90分'), findsOneWidget);
    await tapWhenVisible(find.text('この日の個人予定を編集'));
    await tapWhenVisible(find.text('追加の固定予定'));
    await tapWhenVisible(find.text('この予定を削除'));
    await tapWhenVisible(find.text('削除'));
    expect(find.text('この日の割付 50分・不足 40分'), findsOneWidget);

    if (find.text('固定の予定').evaluate().isEmpty) {
      await tapWhenVisible(find.text('この日の個人予定を編集'));
    }
    await tapWhenVisible(find.text('固定の予定'));
    await tapWhenVisible(find.text('2026/11/29 13:00 · 必須'));
    await chooseOpenDateTimePickers(tester,
        civilDateTime: DateTime(2026, 11, 29, 12, 40));
    await tapWhenVisible(find.byKey(const Key('event-save')));
    expect(find.text('この日の割付 70分・不足 20分'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await openPlanner();
    expect(find.text('90'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('この日の割付 70分・不足 20分'), findsOneWidget);

    Future<List<(String, String, DateTime, DateTime)>> persistedEvents() async {
      final events = await repository.eventsForUser(demoUserId);
      return events
          .map((event) => (event.id, event.title, event.startAt, event.endAt))
          .toList();
    }

    final beforeConfirmation = await persistedEvents();
    final addButton = find.text('予定に追加');
    expect(addButton, findsOneWidget);
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(find.text('作業時間を予定に追加しますか？'), findsOneWidget);
    expect(
      (await repository.eventsForUser(demoUserId))
          .where((event) => event.title.startsWith('作業：')),
      isEmpty,
    );
    expect(await persistedEvents(), beforeConfirmation);
    await tester.tap(find.text('戻る'));
    await tester.pumpAndSettle();
    expect(await persistedEvents(), beforeConfirmation);
    await tapWhenVisible(addButton);
    expect(find.text('作業時間を予定に追加しますか？'), findsOneWidget);
    await tester.tap(find.text('追加する'));
    await tester.pumpAndSettle();
    final scheduled = (await repository.eventsForUser(demoUserId))
        .singleWhere((event) => event.title == '作業：レポートの計画');
    expect(scheduled.startAt, fixedEnd.subtract(const Duration(minutes: 20)));
    expect(scheduled.endAt, deadline);
    expect(scheduled.visibilityLevel, VisibilityLevel.private);
    final afterConfirmation = await persistedEvents();
    expect(afterConfirmation.length, beforeConfirmation.length + 1);
    expect(
      afterConfirmation.where((row) => row.$1 != scheduled.id),
      unorderedEquals(beforeConfirmation),
    );

    container.read(selectedSchedule.notifier).state = null;
    await tester.pumpAndSettle();
    container.read(selectedSchedule.notifier).state = demoScheduleContext;
    await tester.pumpAndSettle();
    await openPlanner();
    expect(find.text('30'), findsOneWidget);
    expect(find.text('90'), findsOneWidget);
  });

  test('planner conditions survive reopening SQLite without crossing scopes',
      () async {
    final directory = await Directory.systemTemp.createTemp('study-draft-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/schedule.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    addTearDown(() => db.close());
    final repository = DriftScheduleRepository(db, enableDemoData: true);
    await repository.ensureDemoDataSeeded();
    final assignmentId = await repository.createAssignment(
      ownerUserId: demoUserId,
      input: AssignmentInput(title: '架空レポート', dueAt: DateTime.utc(2026, 12, 1)),
    );
    StudyPlanDraftStore store({
      String owner = demoUserId,
      String? term,
      String? assignment,
    }) =>
        StudyPlanDraftStore(
          db,
          ownerUserId: owner,
          termId: term ?? demoScheduleContext.termId,
          assignmentId: assignment ?? assignmentId,
        );

    await store().save(
      dayKey: 20261129,
      remainingMinutes: 90,
      minimumMinutes: 30,
      startMinute: 695,
      endMinute: 830,
    );
    await store().save(
      dayKey: 20261130,
      remainingMinutes: 75,
      minimumMinutes: 40,
      startMinute: 720,
      endMinute: 860,
    );
    await db.close();
    db = AppDatabase(NativeDatabase(file));

    final earlier = (await store().forDay(20261129))!;
    expect((earlier.remainingMinutes, earlier.minimumMinutes), (90, 30));
    expect((earlier.startMinute, earlier.endMinute), (695, 830));
    expect((await store().latest())?.dayKey, 20261130);
    final reopened = DriftScheduleRepository(db);
    final assignment = (await reopened.assignmentsForUser(demoUserId))
        .singleWhere((row) => row.id == assignmentId);
    await reopened.updateAssignment(
      assignmentId: assignmentId,
      ownerUserId: demoUserId,
      expectedVersion: assignment.version,
      input: AssignmentInput(
        title: assignment.title,
        dueAt: DateTime.utc(2026, 11, 29, 8),
      ),
    );
    expect((await store().latestForPlanning(20261129))?.dayKey, 20261129);
    expect(await store().latestForPlanning(20261130), isNull);
    expect(await store(owner: 'other-owner').latest(), isNull);
    expect(await store(term: 'other-term').latest(), isNull);
    expect(await store(assignment: 'other-assignment').latest(), isNull);
    await db.purgeAccountData(ownerUserId: demoUserId, groupActions: []);
    expect(await store().latest(), isNull);
  });
}

class _FixedClock implements AppClock {
  const _FixedClock(this.value);

  final DateTime value;

  @override
  DateTime now() => value;
}
