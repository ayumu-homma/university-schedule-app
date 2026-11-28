import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_domain/shared_domain.dart';

import '../../../local_db/app_database.dart';

class AssignmentConflictPreview {
  const AssignmentConflictPreview._(
    this.title,
    this.localDeadline,
    this.serverDeadline,
  );

  factory AssignmentConflictPreview.fromMutation(SyncQueueEntry mutation) {
    final local = _payload(mutation.payloadJson);
    final server = _payload(mutation.serverPayloadJson);
    return AssignmentConflictPreview._(
      _title(local) ?? _title(server) ?? '課題の変更',
      _deadline(local, deletedLabel: 'この端末で削除済み'),
      _deadline(server, deletedLabel: 'サーバーで削除済み'),
    );
  }

  final String title;
  final String? localDeadline;
  final String? serverDeadline;

  bool get canConfirm => localDeadline != null && serverDeadline != null;

  static Map<String, Object?>? _payload(String? json) {
    if (json == null) return null;
    try {
      final decoded = jsonDecode(json);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static String? _title(Map<String, Object?>? payload) {
    final value = payload?['title'];
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  static DateTime? _dateTime(Object? value) {
    if (value is! String) return null;
    final parsed = DateTime.tryParse(value.trim());
    return parsed?.isUtc == true ? parsed : null;
  }

  static String? _deadline(
    Map<String, Object?>? payload, {
    required String deletedLabel,
  }) {
    final deletedAt = payload?['deletedAt'];
    if (deletedAt != null) {
      return _dateTime(deletedAt) == null ? null : deletedLabel;
    }
    final instant = _dateTime(payload?['dueAt']);
    if (instant == null) return null;
    final civil = JapanTime.civil(instant);
    final minute = civil.minute.toString().padLeft(2, '0');
    return '${civil.year}/${civil.month}/${civil.day} ${civil.hour}:$minute';
  }
}

class SyncConflictResolutionDialog extends StatelessWidget {
  const SyncConflictResolutionDialog({super.key, this.assignment});

  final AssignmentConflictPreview? assignment;

  @override
  Widget build(BuildContext context) {
    final preview = assignment;
    final canConfirm = preview?.canConfirm ?? true;
    return AlertDialog(
      scrollable: true,
      title: const Text('サーバー版を使用しますか？'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (preview != null) ...[
            Text(preview.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            const Text('この端末の締切'),
            Text(preview.localDeadline ?? '確認できません'),
            const SizedBox(height: 8),
            const Text('サーバーの締切'),
            Text(preview.serverDeadline ?? '確認できません'),
            const SizedBox(height: 12),
          ],
          Text(
            canConfirm
                ? 'この端末の競合中の変更を破棄し、サーバーに保存された版へ戻します。'
                : '締切を確認できないため、変更を残したまま閉じます。',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('キャンセル'),
        ),
        if (canConfirm)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('サーバー版を使用'),
          ),
      ],
    );
  }
}
