import 'dart:math' as math;

import 'availability.dart';

class PersonalStudyPlan {
  PersonalStudyPlan({
    required this.remainingMinutes,
    required this.allocatedMinutes,
    required Iterable<TimeWindow> sessions,
  }) : sessions = List.unmodifiable(sessions);

  final int remainingMinutes;
  final int allocatedMinutes;
  final List<TimeWindow> sessions;

  int get shortfallMinutes => remainingMinutes - allocatedMinutes;
}

/// Proposes work sessions for one assignment within an allowed time range.
/// The result is a preview and performs no writes.
class PersonalStudyPlanner {
  PersonalStudyPlan build({
    required DateTime startAt,
    required DateTime dueAt,
    required int remainingMinutes,
    required int minimumSessionMinutes,
    required Iterable<TimeWindow> unavailable,
  }) {
    RangeError.checkNotNegative(remainingMinutes, 'remainingMinutes');
    if (minimumSessionMinutes <= 0) {
      throw ArgumentError.value(
        minimumSessionMinutes,
        'minimumSessionMinutes',
        'must be positive',
      );
    }
    final sessions = <TimeWindow>[];
    if (!dueAt.isAfter(startAt) || remainingMinutes < minimumSessionMinutes) {
      return PersonalStudyPlan(
        remainingMinutes: remainingMinutes,
        allocatedMinutes: 0,
        sessions: sessions,
      );
    }

    final windows = FreeTimeSearchService().findFreeWindows(
      rangeStart: startAt,
      rangeEnd: dueAt,
      busyWindows: unavailable,
      minimumDuration: Duration(minutes: minimumSessionMinutes),
    )..sort((left, right) {
        final byCapacity =
            right.duration.inMinutes.compareTo(left.duration.inMinutes);
        return byCapacity == 0
            ? left.startAt.compareTo(right.startAt)
            : byCapacity;
      });

    // Selecting the largest windows first maximizes available minutes for each
    // possible number of sessions. Reserve the minimum for each chosen window
    // so a final short remainder can be moved out of an earlier session.
    final chosen = <TimeWindow>[];
    var capacity = 0;
    for (final window
        in windows.take(remainingMinutes ~/ minimumSessionMinutes)) {
      chosen.add(window);
      capacity += window.duration.inMinutes;
      if (capacity >= remainingMinutes) break;
    }
    chosen.sort((left, right) => left.startAt.compareTo(right.startAt));
    final allocated = math.min(capacity, remainingMinutes);
    var unallocated = allocated;
    for (var index = 0; index < chosen.length; index++) {
      final window = chosen[index];
      final reserve = (chosen.length - index - 1) * minimumSessionMinutes;
      final minutes =
          math.min(window.duration.inMinutes, unallocated - reserve);
      sessions.add(TimeWindow(
        startAt: window.startAt,
        endAt: window.startAt.add(Duration(minutes: minutes)),
      ));
      unallocated -= minutes;
    }
    return PersonalStudyPlan(
      remainingMinutes: remainingMinutes,
      allocatedMinutes: allocated,
      sessions: sessions,
    );
  }
}
