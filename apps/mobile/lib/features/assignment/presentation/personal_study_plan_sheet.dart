import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_domain/shared_domain.dart';

import '../../../core/time/app_clock.dart';
import '../../../local_db/app_database.dart' show StudyPlanDraft;
import '../../calendar/presentation/event_form_screen.dart';
import '../../timetable/application/demo_app_controller.dart';
import '../../timetable/data/local_schedule_repository.dart';
import '../data/study_plan_draft_store.dart';

({String owner, String term, String calendar})? _scheduleScope(
  ActiveScheduleContext? context,
) =>
    context == null
        ? null
        : (
            owner: context.ownerUserId,
            term: context.termId,
            calendar: context.primaryCalendarId,
          );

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
      scheduleContext: active,
    ),
  );
}

class PersonalStudyPlanSheet extends ConsumerStatefulWidget {
  const PersonalStudyPlanSheet({
    required this.assignmentId,
    required this.scheduleContext,
    super.key,
  });

  final String assignmentId;
  final ActiveScheduleContext scheduleContext;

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
  bool _scopeLost = false;
  bool _loadingDraft = true;
  bool _draftError = false;
  late final StudyPlanDraftStore _draftStore;
  Future<void> _draftWrite = Future.value();

  @override
  void initState() {
    super.initState();
    final now = JapanTime.civil(ref.read(appClockProvider).now());
    _date = DateTime(now.year, now.month, now.day);
    _draftStore = StudyPlanDraftStore(
      ref.read(appDatabaseProvider),
      ownerUserId: widget.scheduleContext.ownerUserId,
      termId: widget.scheduleContext.termId,
      assignmentId: widget.assignmentId,
    );
    unawaited(_restoreInputs());
  }

  bool get _canUseSchedule =>
      !_scopeLost &&
      _scheduleScope(ref.read(activeScheduleContextProvider)) ==
          _scheduleScope(widget.scheduleContext);

  int _dayKey(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

  void _applyDraft(StudyPlanDraft draft) {
    _remaining = draft.remainingMinutes;
    _minimum = draft.minimumMinutes;
    _start = TimeOfDay(
        hour: draft.startMinute ~/ 60, minute: draft.startMinute % 60);
    _end = TimeOfDay(hour: draft.endMinute ~/ 60, minute: draft.endMinute % 60);
  }

  Future<void> _restoreInputs() async {
    try {
      final previous = await _draftStore.latest();
      if (!mounted || !_canUseSchedule) return;
      setState(() {
        if (previous != null && previous.dayKey >= _dayKey(_date)) {
          final day = previous.dayKey;
          _date = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100);
          _applyDraft(previous);
        }
        _loadingDraft = false;
      });
    } catch (_) {
      if (!mounted || !_canUseSchedule) return;
      setState(() {
        _draftError = true;
        _loadingDraft = false;
      });
    }
  }

  void _rememberInputs() {
    if (!_canUseSchedule) return;
    final day = _dayKey(_date);
    final remaining = _remaining;
    final minimum = _minimum;
    final start = _start.hour * 60 + _start.minute;
    final end = _end.hour * 60 + _end.minute;
    _draftWrite = _draftWrite.then((_) async {
      try {
        await _draftStore.save(
          dayKey: day,
          remainingMinutes: remaining,
          minimumMinutes: minimum,
          startMinute: start,
          endMinute: end,
        );
        if (mounted && _draftError) setState(() => _draftError = false);
      } catch (_) {
        if (mounted) setState(() => _draftError = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(activeScheduleContextProvider.select(_scheduleScope), (_, next) {
      if (!_scopeLost && next != _scheduleScope(widget.scheduleContext)) {
        setState(() => _scopeLost = true);
      }
    });
    final active =
        ref.watch(activeScheduleContextProvider.select(_scheduleScope));
    final schedule = ref.watch(demoAppControllerProvider).asData?.value;
    final assignment = schedule?.assignments
        .where((item) => item.id == widget.assignmentId)
        .firstOrNull;
    if (_scopeLost ||
        active != _scheduleScope(widget.scheduleContext) ||
        schedule == null ||
        assignment == null) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('課題を表示できません。閉じてから開き直してください。'),
        ),
      );
    }
    if (_loadingDraft) {
      return const SafeArea(child: LinearProgressIndicator());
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
            if (_draftError) const Text('計画条件の読み込み・保存に失敗しました。'),
            const SizedBox(height: 16),
            TextFormField(
              key: ValueKey(('remaining', _date)),
              initialValue: remaining?.toString(),
              decoration: const InputDecoration(
                labelText: '残作業時間（分）',
                hintText: '未設定',
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) {
                setState(() => _remaining = int.tryParse(value));
                _rememberInputs();
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: ValueKey(('minimum', _date)),
              initialValue: minimum?.toString(),
              decoration: InputDecoration(
                labelText: '最低作業枠（分）',
                errorText:
                    minimum == null || minimum <= 0 ? '1分以上で入力してください' : null,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (value) {
                setState(() => _minimum = int.tryParse(value));
                _rememberInputs();
              },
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
              const Divider(),
              _calendarActions(schedule, plan, start, end),
            ],
          ],
        ),
      ),
    );
  }

  Widget _calendarActions(
    DemoAppState schedule,
    PersonalStudyPlan plan,
    DateTime start,
    DateTime end,
  ) {
    final editable = schedule.events
        .where((event) =>
            event.kind == EventKind.normal &&
            !event.isAllDay &&
            event.groupId == null &&
            event.ownerUserId == widget.scheduleContext.ownerUserId &&
            event.startAt.isBefore(end) &&
            event.endAt.isAfter(start))
        .toList()
      ..sort((left, right) => left.startAt.compareTo(right.startAt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: () => _openCalendarEvent(
            initialWindow: plan.sessions.firstOrNull ??
                TimeWindow(
                    startAt: start, endAt: start.add(const Duration(hours: 1))),
          ),
          icon: const Icon(Icons.event_outlined),
          label: const Text('別の予定を追加'),
        ),
        if (editable.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('この日の個人予定を編集'),
            children: [
              for (final event in editable)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(event.title),
                  subtitle: Text(
                    '${_formatTime(_civilTime(event.startAt))}〜'
                    '${_formatTime(_civilTime(event.endAt))}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _openCalendarEvent(eventId: event.id),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _openCalendarEvent(
      {String? eventId, TimeWindow? initialWindow}) {
    if (!_canUseSchedule) return Future<void>.value();
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EventFormScreen(
          eventId: eventId,
          initialWindow: initialWindow,
          plannerContext: widget.scheduleContext,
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
      final schedule = ref.read(demoAppControllerProvider).asData?.value;
      final assignment = schedule?.assignments
          .where((item) => item.id == widget.assignmentId)
          .firstOrNull;
      if (!_canUseSchedule || schedule == null || assignment == null) {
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
      if (!mounted || !_canUseSchedule) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('作業時間を予定に追加しました。')),
      );
    } catch (_) {
      if (mounted && _canUseSchedule) {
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
    if (!mounted || chosen == null || !_canUseSchedule) return;
    setState(() => _loadingDraft = true);
    try {
      await _draftWrite;
      final previous = await _draftStore.forDay(_dayKey(chosen));
      if (!mounted || !_canUseSchedule) return;
      setState(() {
        _date = chosen;
        if (previous != null) _applyDraft(previous);
        _loadingDraft = false;
      });
    } catch (_) {
      if (!mounted || !_canUseSchedule) return;
      setState(() {
        _draftError = true;
        _loadingDraft = false;
      });
      return;
    }
    _rememberInputs();
  }

  Future<void> _chooseTime({required bool start}) async {
    final chosen = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (!mounted || chosen == null || !_canUseSchedule) return;
    setState(() {
      if (start) {
        _start = chosen;
      } else {
        _end = chosen;
      }
    });
    _rememberInputs();
  }

  TimeOfDay _civilTime(DateTime value) =>
      TimeOfDay.fromDateTime(JapanTime.civil(value).pickerDateTime);

  String _formatTime(TimeOfDay value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}
