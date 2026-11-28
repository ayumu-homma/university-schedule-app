import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:university_schedule_mobile/app/theme/app_theme.dart';
import 'package:university_schedule_mobile/features/settings/presentation/assignment_conflict_preview.dart';
import 'package:university_schedule_mobile/local_db/app_database.dart';

void main() {
  for (final (deviceHour, serverHour) in [(19, 18), (18, 19)]) {
    testWidgets('shows device $deviceHour and server $serverHour before choice',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final mutation = _conflict(
        _payload(deviceHour),
        _payload(serverHour),
      );
      final choices = <bool?>[];
      await _open(
        tester,
        mutation,
        choices,
        theme: deviceHour == 19 ? AppTheme.light() : AppTheme.dark(),
        textScale: 2,
      );
      expect(find.text('架空課題'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('この端末の締切')).dy,
        lessThan(tester.getTopLeft(find.text('2026/12/15 $deviceHour:00')).dy),
      );
      expect(
        tester.getTopLeft(find.text('サーバーの締切')).dy,
        lessThan(tester.getTopLeft(find.text('2026/12/15 $serverHour:00')).dy),
      );
      expect(find.text('fictional-internal-id'), findsNothing);
      expect(tester.takeException(), isNull);
      expect(choices, isEmpty);

      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
      expect(choices, [false]);
      await tester.tap(find.text('開く'));
      await tester.pumpAndSettle();
      expect(find.text('2026/12/15 $serverHour:00'), findsOneWidget);
      await tester.tap(find.text('サーバー版を使用'));
      await tester.pumpAndSettle();
      expect(choices, [false, true]);
    });
  }

  testWidgets('unusable server snapshot leaves the edit intact',
      (tester) async {
    final choices = <bool?>[];
    await _open(
      tester,
      _conflict(_payload(19), '{"dueAt":"2026-12-15T09:00:00"}'),
      choices,
    );
    expect(find.text('2026/12/15 19:00'), findsOneWidget);
    expect(find.text('確認できません'), findsOneWidget);
    expect(find.text('サーバー版を使用'), findsNothing);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(choices, [false]);
  });

  test('names a canonical deletion without presenting an outdated deadline',
      () {
    final preview = AssignmentConflictPreview.fromMutation(
      _conflict(_payload(19), '{"deletedAt":"2026-12-15T09:00:00Z"}'),
    );
    expect(preview.title, '架空課題');
    expect(preview.serverDeadline, 'サーバーで削除済み');
    expect(preview.canConfirm, isTrue);
  });
}

Future<void> _open(
  WidgetTester tester,
  SyncQueueEntry mutation,
  List<bool?> choices, {
  ThemeData? theme,
  double textScale = 1,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async => choices.add(await showDialog<bool>(
            context: context,
            builder: (_) => SyncConflictResolutionDialog(
              assignment: AssignmentConflictPreview.fromMutation(mutation),
            ),
          )),
          child: const Text('開く'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('開く'));
  await tester.pumpAndSettle();
}

String _payload(int japanHour) => jsonEncode({
      'title': '架空課題',
      'dueAt': DateTime.utc(2026, 12, 15, japanHour - 9).toIso8601String(),
    });

SyncQueueEntry _conflict(String deviceJson, String? serverJson) =>
    SyncQueueEntry(
      clientMutationId: 'fictional-conflict',
      ownerUserId: 'fictional-owner',
      entityType: 'assignment',
      entityId: 'fictional-internal-id',
      operation: 'update',
      payloadJson: deviceJson,
      serverPayloadJson: serverJson,
      createdAt: DateTime.utc(2026, 12, 15),
      enqueueSequence: 1,
      status: 'conflict',
      attemptCount: 1,
    );
