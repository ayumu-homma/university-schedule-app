import 'package:shared_domain/shared_domain.dart';
import 'package:test/test.dart';

void main() {
  final planner = PersonalStudyPlanner();
  final start = DateTime.utc(2026, 11, 30, 1, 35);
  TimeWindow window(int from, int to) => TimeWindow(
        startAt: start.add(Duration(minutes: from)),
        endAt: start.add(Duration(minutes: to)),
      );

  test('uses only the 50 minute slot and reports a 40 minute shortfall', () {
    final dueAt = start.add(const Duration(minutes: 195));
    final plan = planner.build(
      startAt: start,
      dueAt: dueAt,
      remainingMinutes: 90,
      minimumSessionMinutes: 30,
      unavailable: [window(25, 145)],
    );
    expect(plan.allocatedMinutes, 50);
    expect(plan.shortfallMinutes, 40);
    expect(plan.sessions.single.startAt, window(145, 195).startAt);
    expect(plan.sessions.single.endAt, dueAt);

    final recalculated = planner.build(
      startAt: start,
      dueAt: dueAt,
      remainingMinutes: 90,
      minimumSessionMinutes: 30,
      unavailable: [window(25, 145), window(145, 195)],
    );
    expect(recalculated.allocatedMinutes, 0);
    expect(recalculated.shortfallMinutes, 90);
    expect(recalculated.sessions, isEmpty);
  });

  test('reserves enough minutes for the second session', () {
    final dueAt = start.add(const Duration(minutes: 110));
    final plan = planner.build(
      startAt: start,
      dueAt: dueAt,
      remainingMinutes: 90,
      minimumSessionMinutes: 30,
      unavailable: [window(70, 80)],
    );
    expect(
        plan.sessions.map((session) => session.duration.inMinutes), [60, 30]);
    expect(plan.shortfallMinutes, 0);
  });
}
