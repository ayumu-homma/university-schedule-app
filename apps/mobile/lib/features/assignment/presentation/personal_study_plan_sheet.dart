import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_domain/shared_domain.dart';

import '../../../core/time/app_clock.dart';
import '../../timetable/application/demo_app_controller.dart';
import '../../timetable/data/local_schedule_repository.dart';

Future<void> showPersonalStudyPlan(
  BuildContext context,
  WidgetRef ref,
  String assignmentId,
) async {
  final active = ref.read(activeScheduleContextProvider);
  if (active == null) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => PersonalStudyPlanSheet(
      assignmentId: assignmentId,
      ownerUserId: active.ownerUserId,
    ),
  );
}

class PersonalStudyPlanSheet extends ConsumerStatefulWidget {
  const PersonalStudyPlanSheet({
    required this.assignmentId,
    required this.ownerUserId,
    super.key,
  });

  final String assignmentId;
  final String ownerUserId;

  @override
  ConsumerState<PersonalStudyPlanSheet> createState() =>
      _PersonalStudyPlanSheetState();
}

class _PersonalStudyPlanSheetState
    extends ConsumerState<PersonalStudyPlanSheet> {
  int? _remaining;
  int? _minimum = 30;
  late DateTime _date;
  TimeOfDay _start = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 22, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = JapanTime.civil(ref.read(appClockProvider).now());
    _date = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeScheduleContextProvider);
    final schedule = ref.watch(demoAppControllerProvider).asData?.value;
    final assignment = schedule?.assignments
        .where((item) => item.id == widget.assignmentId)
        .firstOrNull;
    if (active?.ownerUserId != widget.ownerUserId ||
        schedule == null ||
        assignment == null) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('課題を表示できません。閉じてから開き直してください。'),
        ),
      );
    }
    final now = ref.watch(appClockProvider).now();
    final status = const AssignmentStatusResolver().effectiveStatus(
      assignment: assignment,
      state: schedule.assignmentStates[assignment.id],
      now: now,
    );
    final remaining = _remaining;
    final minimum = _minimum;
    final start = _at(_start);
    final end = _at(_end);
    final validRange = end.isAfter(start);
    final plan = remaining != null &&
            minimum != null &&
            minimum > 0 &&
            validRange &&
            status != AssignmentStatus.submitted
        ? _preview(schedule, assignment, now, start, end, remaining, minimum)
        : null;
    final deadline = JapanTime.civil(assignment.dueAt);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('空きコマ計画', style: Theme.of(context).textTheme.titleLarge),
            Text(assignment.title),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                labelText: '残作業時間（分）',
                hintText: '未設定',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) =>
                  setState(() => _remaining = int.tryParse(value)),
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: '30',
              decoration: InputDecoration(
                labelText: '最低作業枠（分）',
                errorText:
                    minimum == null || minimum <= 0 ? '1分以上で入力してください' : null,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) =>
                  setState(() => _minimum = int.tryParse(value)),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => _chooseDate(deadline),
                  child: Text('${_date.month}月${_date.day}日'),
                ),
                OutlinedButton(
                  onPressed: () => _chooseTime(start: true),
                  child: Text('開始 ${_formatTime(_start)}'),
                ),
                OutlinedButton(
                  onPressed: () => _chooseTime(start: false),
                  child: Text('終了 ${_formatTime(_end)}'),
                ),
              ],
            ),
            if (!validRange) const Text('終了時刻を開始時刻より後にしてください。'),
            if (status == AssignmentStatus.submitted)
              const Text('この課題は提出済みです。')
            else if (remaining == null)
              const Text('残作業時間：未設定'),
            if (plan != null) ...[
              const SizedBox(height: 12),
              Text(
                'この日の割付 ${plan.allocatedMinutes}分・不足 ${plan.shortfallMinutes}分',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (final session in plan.sessions)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${_formatTime(_civilTime(session.startAt))}〜'
                    '${_formatTime(_civilTime(session.endAt))}',
                  ),
                  subtitle: Text('${session.duration.inMinutes}分'),
                  trailing: TextButton(
                    onPressed: _saving ? null : () => _addSession(session),
                    child: const Text('予定に追加'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _addSession(TimeWindow session) async {
    setState(() => _saving = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('作業時間を予定に追加しますか？'),
          content: Text(
            '${_date.month}月${_date.day}日 '
            '${_formatTime(_civilTime(session.startAt))}〜'
            '${_formatTime(_civilTime(session.endAt))}を非公開で登録します。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('戻る'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('追加する'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      final active = ref.read(activeScheduleContextProvider);
      final schedule = ref.read(demoAppControllerProvider).asData?.value;
      final assignment = schedule?.assignments
          .where((item) => item.id == widget.assignmentId)
          .firstOrNull;
      if (active?.ownerUserId != widget.ownerUserId ||
          schedule == null ||
          assignment == null) {
        return;
      }
      final now = ref.read(appClockProvider).now();
      final status = const AssignmentStatusResolver().effectiveStatus(
        assignment: assignment,
        state: schedule.assignmentStates[assignment.id],
        now: now,
      );
      final latest = _preview(
        schedule,
        assignment,
        now,
        _at(_start),
        _at(_end),
        _remaining!,
        _minimum!,
      );
      final stillAvailable = latest.sessions.any(
        (window) =>
            window.startAt.isAtSameMomentAs(session.startAt) &&
            window.endAt.isAtSameMomentAs(session.endAt),
      );
      if (!stillAvailable || status == AssignmentStatus.submitted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('予定が変わりました。候補を確認し直してください。')),
        );
        return;
      }
      await ref.read(demoAppControllerProvider.notifier).createEvent(EventInput(
            title: '作業：${assignment.title}',
            startAt: session.startAt,
            endAt: session.endAt,
          ));
      if (!mounted ||
          ref.read(activeScheduleContextProvider)?.ownerUserId !=
              widget.ownerUserId) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('作業時間を予定に追加しました。')),
      );
    } catch (_) {
      if (mounted &&
          ref.read(activeScheduleContextProvider)?.ownerUserId ==
              widget.ownerUserId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('予定を追加できませんでした。')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  PersonalStudyPlan _preview(
    DemoAppState schedule,
    Assignment assignment,
    DateTime now,
    DateTime start,
    DateTime end,
    int remaining,
    int minimum,
  ) {
    final utc = now.toUtc();
    final minute = DateTime.utc(
      utc.year,
      utc.month,
      utc.day,
      utc.hour,
      utc.minute,
    );
    final nextStart =
        now.isAfter(minute) ? minute.add(const Duration(minutes: 1)) : minute;
    final futureStart = start.isAfter(nextStart) ? start : nextStart;
    final cutoff = end.isBefore(assignment.dueAt) ? end : assignment.dueAt;
    final occurrences = futureStart.isBefore(cutoff)
        ? CalendarProjectionService().project(
            rangeStart: futureStart,
            rangeEnd: cutoff,
            courses: schedule.courses,
            periodSettings: schedule.periodSettings,
            exams: schedule.exams,
            events: schedule.events,
            eventExceptions: schedule.eventExceptions,
          )
        : const <CalendarProjectionItem>[];
    return PersonalStudyPlanner().build(
      startAt: futureStart,
      dueAt: cutoff,
      remainingMinutes: remaining,
      minimumSessionMinutes: minimum,
      unavailable: occurrences
          .where((item) => item.endAt.isAfter(item.startAt))
          .map((item) => TimeWindow(startAt: item.startAt, endAt: item.endAt)),
    );
  }

  DateTime _at(TimeOfDay time) => JapanTime.at(
        year: _date.year,
        month: _date.month,
        day: _date.day,
        hour: time.hour,
        minute: time.minute,
      );

  Future<void> _chooseDate(JapanCivilDateTime deadline) async {
    final now = JapanTime.civil(ref.read(appClockProvider).now());
    final first = DateTime(now.year, now.month, now.day);
    final last = DateTime(deadline.year, deadline.month, deadline.day);
    if (last.isBefore(first)) return;
    final initial =
        _date.isBefore(first) ? first : (_date.isAfter(last) ? last : _date);
    final chosen = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (mounted && chosen != null) setState(() => _date = chosen);
  }

  Future<void> _chooseTime({required bool start}) async {
    final chosen = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (!mounted || chosen == null) return;
    setState(() {
      if (start) {
        _start = chosen;
      } else {
        _end = chosen;
      }
    });
  }

  TimeOfDay _civilTime(DateTime value) =>
      TimeOfDay.fromDateTime(JapanTime.civil(value).pickerDateTime);

  String _formatTime(TimeOfDay value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
