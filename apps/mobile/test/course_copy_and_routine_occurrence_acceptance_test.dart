import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_domain/shared_domain.dart';
import 'package:university_schedule_mobile/core/time/app_clock.dart';
import 'package:university_schedule_mobile/features/calendar/presentation/routine_form_screen.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart' as local;
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/features/course_template/presentation/course_search_screen.dart';
import 'package:university_schedule_mobile/features/course_template/presentation/course_detail_screen.dart';

DateTime jst(int year, int month, int day, [int hour = 0, int minute = 0]) {
  return JapanTime.at(
    year: year,
    month: month,
    day: day,
    hour: hour,
    minute: minute,
  );
}

void main() {
  testWidgets(
      'same-university template search and double activation make one course',
      (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = local.AppDatabase(NativeDatabase.memory());
    var copyId = 0;
    final repository = DriftScheduleRepository(
      db,
      enableDemoData: true,
      createId: () => 'tested-course-copy-${copyId++}',
    );
    addTearDown(db.close);
    final router = GoRouter(
      initialLocation: '/courses/search',
      routes: [
        GoRoute(
            path: '/courses/search',
            builder: (_, __) => const CourseSearchScreen()),
        GoRoute(
          path: '/course/:id',
          builder: (_, state) =>
              CourseDetailScreen(courseId: state.pathParameters['id']!),
        ),
      ],
    );
    addTearDown(router.dispose);
    Future<List<UserCourse>> courses() => repository.coursesForTerm(
          ownerUserId: demoUserId,
          termId: demoTermId,
        );
    await repository.ensureDemoDataSeeded();
    final before = await courses();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ..._scheduleOverrides(db),
        appConfigProvider.overrideWithValue(
          AppConfig.validated(environment: 'test', demoMode: true),
        ),
        scheduleRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => MediaQuery(
              data:
                  MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
              child: child!)),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('course-template-query')), 'Academic');
    await tester.enterText(
        find.byKey(const Key('course-template-instructor')), 'Suzuki');
    await tester.tap(find.byKey(const Key('course-template-search-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Academic English'), findsOneWidget);
    expect(find.text('アルゴリズムとデータ構造Ⅰ'), findsNothing);
    final copy = find.text('コピー');
    expect(copy, findsOneWidget);
    await tester.tap(copy);
    await tester.tap(copy, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('授業詳細'), findsOneWidget);
    expect(find.text('Academic English'), findsWidgets);
    expect(find.textContaining('B203'), findsWidgets);
    final after = await courses();
    expect(after.length, before.length + 1);
    final newCourse =
        after.singleWhere((entry) => !before.any((old) => old.id == entry.id));
    expect((
      newCourse.title,
      newCourse.dayOfWeek,
      newCourse.periodNo,
      newCourse.room
    ), (
      'Academic English',
      DateTime.tuesday,
      1,
      'B203'
    ));
    expect(newCourse.sourceTemplateId, 'tmpl-english');
    router.go('/courses/search');
    await tester.pumpAndSettle();
    router.go('/course/${newCourse.id}');
    await tester.pumpAndSettle();
    expect(find.text('Academic English'), findsWidgets);
    expect(await courses(), hasLength(before.length + 1));
    router.go('/courses/search');
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('course-template-query')), 'Academic');
    await tester.tap(find.byKey(const Key('course-template-search-submit')));
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(find.text('授業詳細'), findsOneWidget);
    expect(await courses(), hasLength(before.length + 2));
  });
  testWidgets('routine exception can be changed from the edit bottom sheet',
      (tester) async {
    final db = local.AppDatabase(NativeDatabase.memory());
    var idCounter = 0;
    final seedRepository = DriftScheduleRepository(
      db,
      enableDemoData: true,
      createId: () => 'screen-modified-routine-${idCounter++}',
    );
    final routineId = await seedRepository.createEvent(
      ownerUserId: demoUserId,
      input: EventInput(
        title: '画面変更例外',
        startAt: jst(2026, 6, 29, 9),
        endAt: jst(2026, 6, 29, 10),
        kind: EventKind.routine,
        recurrenceRule: const RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          byWeekdays: [DateTime.monday],
          count: 3,
        ),
      ),
    );
    final router = _routineRouter(initialLocation: '/routine/$routineId/edit');
    addTearDown(router.dispose);
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _scheduleOverrides(db),
        child: MaterialApp.router(
            routerConfig: router,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(alwaysUse24HourFormat: true),
                child: child!)),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      (await _routineItems(seedRepository, routineId))
          .map((item) => (item.startAt, item.endAt)),
      [
        (jst(2026, 6, 29, 9), jst(2026, 6, 29, 10)),
        (jst(2026, 7, 6, 9), jst(2026, 7, 6, 10)),
        (jst(2026, 7, 13, 9), jst(2026, 7, 13, 10))
      ],
    );
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, '例外を追加'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '例外を追加'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ListTile, '対象の回'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.text('6'),
    ));
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();

    final modeField = find.byWidgetPredicate(
      (widget) =>
          widget is DropdownButtonFormField<EventExceptionMode> &&
          widget.decoration.labelText == 'この回の扱い',
    );
    expect(modeField, findsOneWidget);
    await tester.tap(modeField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('この回を変更'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextFormField, 'この回の予定名'), findsOneWidget);
    final exceptionScrollable = find.ancestor(
      of: modeField,
      matching: find.byType(Scrollable),
    );
    expect(exceptionScrollable, findsOneWidget);
    final newStart = find.widgetWithText(ListTile, '変更後の開始');
    await tester.scrollUntilVisible(newStart, 90,
        scrollable: exceptionScrollable);
    await tester.tap(newStart);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final timeInputs = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    );
    expect(timeInputs, findsNWidgets(2));
    await tester.enterText(timeInputs.first, '13');
    await tester.enterText(timeInputs.last, '00');
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(TextFormField, '場所'),
      200,
      scrollable: exceptionScrollable,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '場所'),
      '変更後の教室',
    );
    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, '例外設定を保存'),
      200,
      scrollable: exceptionScrollable,
    );
    await tester.tap(find.widgetWithText(FilledButton, '例外設定を保存'));
    await tester.pumpAndSettle();

    final exceptions = await seedRepository.eventExceptionsForEvent(
      eventId: routineId,
      ownerUserId: demoUserId,
    );
    expect(exceptions, hasLength(1));
    expect(exceptions.single.mode, EventExceptionMode.modified);
    expect(exceptions.single.overrideLocation, '変更後の教室');
    expect(exceptions.single.recurrenceId, jst(2026, 7, 6, 9));
    expect(exceptions.single.overrideStartAt, jst(2026, 7, 6, 13));
    expect(exceptions.single.overrideEndAt, jst(2026, 7, 6, 14));
    final projected = await _routineItems(seedRepository, routineId);
    expect(projected.map((item) => (item.startAt, item.endAt, item.location)), [
      (jst(2026, 6, 29, 9), jst(2026, 6, 29, 10), null),
      (jst(2026, 7, 6, 13), jst(2026, 7, 6, 14), '変更後の教室'),
      (jst(2026, 7, 13, 9), jst(2026, 7, 13, 10), null),
    ]);
  });
}

Future<List<CalendarProjectionItem>> _routineItems(
  DriftScheduleRepository repository,
  String routineId,
) async {
  final items = await repository.calendarProjection(
    ownerUserId: demoUserId,
    universityId: demoUniversityId,
    termId: demoTermId,
    rangeStart: jst(2026, 6, 29),
    rangeEnd: jst(2026, 7, 27),
  );
  return items.where((item) => item.sourceId == routineId).toList();
}

List<Override> _scheduleOverrides(local.AppDatabase db) {
  return [
    appDatabaseProvider.overrideWithValue(db),
    activeScheduleContextProvider.overrideWithValue(demoScheduleContext),
    demoScheduleDataEnabledProvider.overrideWithValue(true),
    appClockProvider.overrideWithValue(_FixedClock(jst(2026, 6, 1, 8))),
  ];
}

GoRouter _routineRouter({required String initialLocation}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/routines/new',
        builder: (_, __) => const RoutineFormScreen(),
      ),
      GoRoute(
        path: '/routine/:id/edit',
        builder: (_, state) =>
            RoutineFormScreen(routineId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/calendar',
        builder: (_, __) => const Scaffold(body: Text('calendar')),
      ),
    ],
  );
}

class _FixedClock implements AppClock {
  const _FixedClock(this.value);

  final DateTime value;

  @override
  DateTime now() => value;
}
