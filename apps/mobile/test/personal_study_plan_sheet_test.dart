import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_domain/shared_domain.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/core/time/app_clock.dart';
import 'package:university_schedule_mobile/features/assignment/presentation/personal_study_plan_sheet.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';

void main() {
  testWidgets(
      'recalculates from the schedule and saves only after confirmation',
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          activeScheduleContextProvider.overrideWithValue(demoScheduleContext),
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
    await tester.tap(find.text('空きコマ計画を開く'));
    await tester.pumpAndSettle();
    expect(find.text('残作業時間：未設定'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '90');
    await tester.pumpAndSettle();
    expect(find.text('この日の割付 50分・不足 40分'), findsOneWidget);

    await tester.runAsync(() => block('追加の固定予定', fixedEnd, deadline));
    await tester.pumpAndSettle();
    expect(find.text('この日の割付 0分・不足 90分'), findsOneWidget);
    final events = await repository.eventsForUser(demoUserId);
    final added = events.singleWhere((event) => event.title == '追加の固定予定');
    await tester.runAsync(() => repository.deleteEvent(
          eventId: added.id,
          ownerUserId: demoUserId,
          expectedVersion: added.version,
        ));
    await tester.pumpAndSettle();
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
    await tester.tap(find.text('追加する'));
    await tester.pumpAndSettle();
    final scheduled = (await repository.eventsForUser(demoUserId))
        .singleWhere((event) => event.title == '作業：レポートの計画');
    expect(scheduled.startAt, fixedEnd);
    expect(scheduled.endAt, deadline);
    expect(scheduled.visibilityLevel, VisibilityLevel.private);
  });
}

class _FixedClock implements AppClock {
  const _FixedClock(this.value);

  final DateTime value;

  @override
  DateTime now() => value;
}
