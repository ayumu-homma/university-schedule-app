import 'package:shared_domain/document_import_trusted.dart'
    show SanitizedDocumentInput;
import 'package:shared_domain/shared_domain.dart';

/// The local demo recognizes only the exact bundled PDF. The simulator compares
/// its proposals with fixed excerpts from that PDF, without running OCR or AI.
class LocalDemoPdf {
  static const assetPath = 'assets/document_import/sample_schedule.pdf';
  static const contentHash =
      '02ff7069675b7e5c84228c5102c24d0c156b631f31cd28ed5d6f8b0ffdd81b1b';

  static const reportTitle = '観察レポート';
  static const reportSource = '提出期限：2026/12/14 17:00 JST';
  static const memoTitle = '発表メモ';
  static const memoSource = '提出期限：未定';
  static const examTitle = '確認テスト';
  static const examSource = '2026/12/16 10:40〜12:10 JST・教室A101';
  static const pageText = '架空ゼミの日程\n'
      '見本資料  /  2026年12月\n\n'
      '$reportTitle\n$reportSource\n\n'
      '$memoTitle\n$memoSource\n\n'
      '$examTitle\n$examSource\n\n'
      'すべて架空の日程です。';

  static ScheduleCandidateBatch extract(SanitizedDocumentInput input) {
    final candidates = [
      _candidate(
        input,
        id: 'report',
        type: DocumentCandidateType.assignment,
        title: reportTitle,
        excerpt: reportSource,
        // A known simulated date error for the human review exercise.
        dueAt: JapanTime.at(year: 2026, month: 12, day: 15, hour: 17),
        warnings: const [DocumentCandidateWarning.lowConfidence],
      ),
      _candidate(
        input,
        id: 'memo',
        type: DocumentCandidateType.assignment,
        title: memoTitle,
        excerpt: memoSource,
        warnings: const [DocumentCandidateWarning.missingDate],
      ),
      _candidate(
        input,
        id: 'exam',
        type: DocumentCandidateType.exam,
        title: examTitle,
        excerpt: examSource,
        startAt:
            JapanTime.at(year: 2026, month: 12, day: 16, hour: 10, minute: 40),
        endAt:
            JapanTime.at(year: 2026, month: 12, day: 16, hour: 12, minute: 10),
        location: 'A101',
      ),
    ];
    return ScheduleCandidateBatch(
      schemaVersion: DocumentCandidateBatchCodec.schemaVersion,
      sourceId: input.sourceId,
      contentHash: input.contentHash,
      timezone: input.timezone,
      candidates: candidates,
    );
  }

  static DocumentScheduleCandidate _candidate(
    SanitizedDocumentInput input, {
    required String id,
    required DocumentCandidateType type,
    required String title,
    required String excerpt,
    DateTime? dueAt,
    DateTime? startAt,
    DateTime? endAt,
    String? location,
    List<DocumentCandidateWarning> warnings = const [],
  }) {
    return DocumentScheduleCandidate(
      candidateId: 'sample-pdf:${input.contentHash}:$id',
      type: type,
      title: title,
      courseHint: const DocumentCourseHint(),
      allDay: false,
      dueAt: dueAt,
      startAt: startAt,
      endAt: endAt,
      location: location,
      timezone: input.timezone,
      confidence: DocumentCandidateConfidence(
        overall: warnings.isEmpty ? 0.95 : 0.5,
        course: 0,
        dateTime: warnings.isEmpty ? 0.95 : 0.5,
      ),
      evidence: [
        DocumentCandidateEvidence(
            pageNumber: 1, section: title, excerpt: excerpt)
      ],
      warnings: warnings,
      requiresUserConfirmation: true,
    );
  }
}
