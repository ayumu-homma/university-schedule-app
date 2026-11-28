import 'dart:convert';

import 'document_candidate_codec.dart';
import 'document_import.dart';
import 'japan_time.dart';

class SanitizedDocumentInput {
  const SanitizedDocumentInput({
    required this.sourceId,
    required this.contentHash,
    required this.mediaType,
    required this.byteLength,
    required this.pageCount,
    required this.sanitizedText,
    required this.uploadedAt,
    this.timezone = DocumentCandidateBatchCodec.timezone,
  });

  final String sourceId;
  final String contentHash;
  final DocumentMediaType mediaType;
  final int byteLength;
  final int pageCount;
  final String sanitizedText;
  final DateTime uploadedAt;
  final String timezone;
}

abstract interface class DocumentScheduleExtractor {
  Future<ScheduleCandidateBatch> extract(SanitizedDocumentInput input);
}

/// Enforces the same bounded, fail-closed contract around fake and production
/// adapters. Prompt-like text remains inert document data; this boundary never
/// exposes URL fetching, tools, or executable instructions.
class GuardedDocumentScheduleExtractor implements DocumentScheduleExtractor {
  const GuardedDocumentScheduleExtractor(this.delegate);

  static const maxFileBytes = 10 * 1024 * 1024;
  static const maxPageCount = 80;
  static const maxTextCharacters = 200000;

  final DocumentScheduleExtractor delegate;

  @override
  Future<ScheduleCandidateBatch> extract(SanitizedDocumentInput input) async {
    _validateInput(input);
    final untrusted = await delegate.extract(input);
    final validated = const DocumentCandidateBatchCodec().decodeObject(
      const DocumentCandidateBatchCodec().toJson(untrusted),
    );
    if (validated.sourceId != input.sourceId ||
        validated.contentHash != input.contentHash ||
        validated.timezone != input.timezone) {
      throw const DocumentCandidateValidationException(
        DocumentCandidateValidationIssue.inconsistentCandidate,
        path: r'$',
      );
    }
    return validated;
  }

  static void _validateInput(SanitizedDocumentInput input) {
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._:-]{0,127}$')
            .hasMatch(input.sourceId) ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(input.contentHash) ||
        input.byteLength < 1 ||
        input.byteLength > maxFileBytes ||
        input.pageCount < 1 ||
        input.pageCount > maxPageCount ||
        input.sanitizedText.isEmpty ||
        input.sanitizedText.runes.length > maxTextCharacters ||
        input.sanitizedText.contains('\u0000') ||
        input.timezone != DocumentCandidateBatchCodec.timezone ||
        _activeMarkup.hasMatch(input.sanitizedText)) {
      throw const DocumentCandidateValidationException(
        DocumentCandidateValidationIssue.unsafeContent,
        path: r'$input',
      );
    }
  }

  static final _activeMarkup = RegExp(
    r'<\s*/?\s*(?:script|iframe|object|embed)[^>]*>|'
    r'\bon(?:load|error|click)\s*=|javascript\s*:',
    caseSensitive: false,
  );
}

/// Extracts explicit assignment deadlines from a user-selected plain-text file.
class LocalTextAssignmentExtractor implements DocumentScheduleExtractor {
  const LocalTextAssignmentExtractor();

  static final _titleLabel = RegExp(r'^課題(?:名)?[ \u3000]*[:：](.*)$');
  static final _deadlineLabel = RegExp(r'^(?:締切|提出期限)[ \u3000]*[:：](.*)$');
  static final _controlCharacters = RegExp(r'[\x00-\x1f]');

  static final _numericDate = RegExp(
    r'^(?<year>\d{4})([/\-])(?<month>\d{1,2})\2(?<day>\d{1,2})(?=$|[ T\u3000])',
  );
  static final _japaneseDate = RegExp(
    r'^(?<year>\d{4})年[ \u3000]*(?<month>\d{1,2})月[ \u3000]*(?<day>\d{1,2})日',
  );
  static final _dateWithoutYear = RegExp(
    r'^(?:\d{1,2}[/\-]\d{1,2}(?=$|[ T\u3000])|\d{1,2}月[ \u3000]*\d{1,2}日)',
  );
  static final _clockTime = RegExp(
    r'^(?:[ \u3000]*|T)(?:'
    r'(?<hour>\d{1,2}):(?<minute>\d{2})|'
    r'(?<japaneseHour>\d{1,2})時[ \u3000]*(?<japaneseMinute>\d{1,2})分'
    r')(?:[ \u3000]*(?:JST|日本時間))?$',
  );

  @override
  Future<ScheduleCandidateBatch> extract(SanitizedDocumentInput input) async {
    if (input.mediaType != DocumentMediaType.plainText ||
        input.pageCount != 1 ||
        input.sanitizedText.length >
            GuardedDocumentScheduleExtractor.maxTextCharacters * 2) {
      throw const DocumentCandidateValidationException(
        DocumentCandidateValidationIssue.unsafeContent,
        path: r'$input',
      );
    }
    GuardedDocumentScheduleExtractor._validateInput(input);

    final lines = const LineSplitter().convert(input.sanitizedText);
    final candidates = <DocumentScheduleCandidate>[];
    for (var index = 1;
        index < lines.length &&
            candidates.length < DocumentCandidateBatchCodec.maxCandidates;
        index++) {
      final deadlineLine = _reviewLine(lines[index]);
      final deadline = _deadlineLabel.firstMatch(deadlineLine);
      if (deadline == null) continue;

      // Both labels must be adjacent so a deadline cannot cross a section.
      final titleLine = _reviewLine(lines[index - 1]);
      final titleLabel = _titleLabel.firstMatch(titleLine);
      if (titleLabel == null) continue;
      final title = titleLabel.group(1)!.trim();
      if (title.isEmpty) continue;

      final (dueAt, warnings) = _parseDeadline(deadline.group(1)!.trim());
      final titleExcerpt = _prefix(
        titleLine,
        DocumentCandidateBatchCodec.maxEvidenceExcerptCharacters ~/ 2,
      );
      final deadlineExcerpt = _prefix(
        deadlineLine,
        DocumentCandidateBatchCodec.maxEvidenceExcerptCharacters -
            titleExcerpt.runes.length -
            1,
      );
      candidates.add(
        DocumentScheduleCandidate(
          candidateId: 'txt:${input.contentHash}:assignment:$index',
          type: DocumentCandidateType.assignment,
          title: _prefix(title, DocumentCandidateBatchCodec.maxTitleCharacters),
          courseHint: const DocumentCourseHint(),
          dueAt: dueAt,
          allDay: false,
          timezone: input.timezone,
          confidence: DocumentCandidateConfidence(
            overall: dueAt == null ? 0.5 : 1,
            course: 0,
            dateTime: dueAt == null ? 0 : 1,
          ),
          evidence: [
            DocumentCandidateEvidence(
              pageNumber: 1,
              section: '課題',
              excerpt: '$titleExcerpt\n$deadlineExcerpt',
            ),
          ],
          warnings: warnings,
          requiresUserConfirmation: true,
        ),
      );
    }

    return ScheduleCandidateBatch(
      schemaVersion: DocumentCandidateBatchCodec.schemaVersion,
      sourceId: input.sourceId,
      contentHash: input.contentHash,
      timezone: input.timezone,
      candidates: List.unmodifiable(candidates),
    );
  }

  static (DateTime?, List<DocumentCandidateWarning>) _parseDeadline(
    String value,
  ) {
    final date =
        _numericDate.firstMatch(value) ?? _japaneseDate.firstMatch(value);
    if (date == null) {
      return (
        null,
        _dateWithoutYear.hasMatch(value)
            ? const [DocumentCandidateWarning.missingYear]
            : const [DocumentCandidateWarning.missingDate],
      );
    }

    final year = int.parse(date.namedGroup('year')!);
    final month = int.parse(date.namedGroup('month')!);
    final day = int.parse(date.namedGroup('day')!);
    final civilDate = DateTime.utc(year, month, day);
    if (year == 0 || civilDate.month != month || civilDate.day != day) {
      return (null, const [DocumentCandidateWarning.missingDate]);
    }

    final time = _clockTime.firstMatch(value.substring(date.end));
    if (time != null) {
      final hour = int.parse(
        time.namedGroup('hour') ?? time.namedGroup('japaneseHour')!,
      );
      final minute = int.parse(
        time.namedGroup('minute') ?? time.namedGroup('japaneseMinute')!,
      );
      if (hour < 24 && minute < 60) {
        return (
          JapanTime.at(
              year: year, month: month, day: day, hour: hour, minute: minute),
          const [],
        );
      }
    }

    // The codec requires an unresolved-date warning when no due instant exists.
    return (
      null,
      const [
        DocumentCandidateWarning.missingTime,
        DocumentCandidateWarning.missingDate,
      ],
    );
  }

  static String _reviewLine(String line) =>
      line.replaceAll(_controlCharacters, ' ').trim();

  static String _prefix(String value, int length) =>
      String.fromCharCodes(value.runes.take(length)).trimRight();
}

/// Secret-free deterministic composition used by unit tests, local demo mode,
/// screenshots, and CI. It is never silently substituted for the production
/// server adapter.
class DeterministicDocumentScheduleExtractor
    implements DocumentScheduleExtractor {
  const DeterministicDocumentScheduleExtractor();

  @override
  Future<ScheduleCandidateBatch> extract(SanitizedDocumentInput input) async {
    return ScheduleCandidateBatch(
      schemaVersion: DocumentCandidateBatchCodec.schemaVersion,
      sourceId: input.sourceId,
      contentHash: input.contentHash,
      timezone: input.timezone,
      candidates: [
        DocumentScheduleCandidate(
          candidateId: '${input.sourceId}:assignment:1',
          type: DocumentCandidateType.assignment,
          title: '第8回アルゴリズムレポート',
          courseHint: const DocumentCourseHint(
            name: 'アルゴリズムとデータ構造Ⅰ',
            code: 'CS-201',
          ),
          dueAt: DateTime.utc(2026, 8, 20, 14, 59),
          allDay: false,
          timezone: input.timezone,
          submissionUrl: 'https://lms.example.edu/assignments/synthetic-8',
          notes: 'ソートアルゴリズムの計算量を比較する。',
          confidence: const DocumentCandidateConfidence(
            overall: 0.96,
            course: 0.94,
            dateTime: 0.98,
          ),
          evidence: const [
            DocumentCandidateEvidence(
              pageNumber: 12,
              section: '課題',
              excerpt: '第8回レポートの提出期限は8月20日23時59分です。',
            ),
          ],
          warnings: const [],
          requiresUserConfirmation: true,
        ),
        DocumentScheduleCandidate(
          candidateId: '${input.sourceId}:assignment:2',
          type: DocumentCandidateType.assignment,
          title: 'セキュリティ演習ワークシート',
          courseHint: const DocumentCourseHint(name: '情報セキュリティ'),
          dueAt: DateTime.utc(2026, 8, 23, 15),
          allDay: true,
          timezone: input.timezone,
          notes: '時刻は資料に明記されていないため要確認。',
          confidence: const DocumentCandidateConfidence(
            overall: 0.82,
            course: 0.91,
            dateTime: 0.7,
          ),
          evidence: const [
            DocumentCandidateEvidence(
              pageNumber: 15,
              section: '演習',
              excerpt: 'ワークシートは8月24日までに提出すること。',
            ),
          ],
          warnings: const [DocumentCandidateWarning.missingTime],
          requiresUserConfirmation: true,
        ),
        DocumentScheduleCandidate(
          candidateId: '${input.sourceId}:exam:1',
          type: DocumentCandidateType.exam,
          title: '達成度確認',
          courseHint: const DocumentCourseHint(name: '情報セキュリティ'),
          allDay: false,
          startAt: DateTime.utc(2026, 8, 27, 1, 35),
          endAt: DateTime.utc(2026, 8, 27, 3, 5),
          location: 'B203',
          timezone: input.timezone,
          confidence: const DocumentCandidateConfidence(
            overall: 0.93,
            course: 0.9,
            dateTime: 0.95,
          ),
          evidence: const [
            DocumentCandidateEvidence(
              pageNumber: 18,
              section: '試験',
              excerpt: '8月27日10時35分からB203教室で達成度確認を実施します。',
            ),
          ],
          warnings: const [],
          requiresUserConfirmation: true,
        ),
      ],
    );
  }
}
