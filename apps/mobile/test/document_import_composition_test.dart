import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_domain/shared_domain.dart';
import 'package:university_schedule_mobile/core/config/app_config.dart';
import 'package:university_schedule_mobile/core/config/app_config_provider.dart';
import 'package:university_schedule_mobile/features/document_import/application/document_import_controller.dart';
import 'package:university_schedule_mobile/features/document_import/data/document_import_gateway.dart';
import 'package:university_schedule_mobile/features/document_import/domain/document_import_models.dart';
import 'package:university_schedule_mobile/features/timetable/data/local_schedule_repository.dart'
    show appDatabaseProvider;
import 'package:university_schedule_mobile/local_db/app_database.dart'
    show AppDatabase;

void main() {
  group('document import composition', () {
    test(
      'disabled feature fails closed without reading the Supabase client',
      () async {
        final container = ProviderContainer(
          overrides: [
            appConfigProvider.overrideWithValue(
              AppConfig.validated(
                environment: 'local',
                demoMode: false,
                supabaseUrl: 'http://127.0.0.1:54321',
                supabasePublishableKey: 'local-public-client-key',
                documentImportEnabled: false,
              ),
            ),
            supabaseClientProvider.overrideWith(
              (ref) => throw StateError(
                'A disabled feature must not compose a Supabase gateway.',
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        expect(container.read(documentImportAvailableProvider), isFalse);
        final gateway = container.read(documentImportGatewayProvider);

        await expectLater(
          gateway.analyze(_fixtureFile()),
          throwsA(
            isA<DocumentImportFailure>().having(
              (error) => error.category,
              'category',
              DocumentImportErrorCategory.configurationMissing,
            ),
          ),
        );
      },
    );

    test('demo mode reads selected text without a network client', () async {
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(AppConfig.demoForTesting()),
          documentImportOwnerIdProvider.overrideWithValue('owner-a'),
          supabaseClientProvider.overrideWith(
            (ref) => throw StateError(
              'Demo composition must not read the Supabase client.',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(documentImportAvailableProvider), isTrue);
      final gateway = container.read(documentImportGatewayProvider);
      expect(gateway, isA<LocalTextDocumentImportGateway>());

      final first = await gateway.analyze(_fixtureFile());
      final replay = await gateway.analyze(_fixtureFile());
      final revised =
          await gateway.analyze(_fixtureFile(deadline: '2026/12/15 17:00'));

      expect(first.batch.sourceId, replay.batch.sourceId);
      expect(
        first.batch.candidates.map((candidate) => candidate.candidateId),
        orderedEquals(
          replay.batch.candidates.map((candidate) => candidate.candidateId),
        ),
      );
      final original = first.batch.candidates.single;
      expect(original.title, '架空演習レポート');
      expect(original.dueAt, DateTime.utc(2026, 12, 14, 8));
      expect(revised.batch.sourceId, isNot(first.batch.sourceId));
      expect(
          revised.batch.candidates.single.dueAt, DateTime.utc(2026, 12, 15, 8));
      expect(original.evidence.single.excerpt, contains('課題名：架空演習レポート'));
    });

    test('staging and release configurations reject demo composition', () {
      expect(
        () => AppConfig.validated(
          environment: 'staging',
          demoMode: true,
          webBaseUrl: 'https://staging.example.edu',
        ),
        throwsA(isA<AppConfigException>()),
      );
      expect(
        () => AppConfig.validated(
          environment: 'local',
          demoMode: true,
          isReleaseMode: true,
        ),
        throwsA(isA<AppConfigException>()),
      );
    });

    test('confirmation waits for the selected TXT edit to finish', () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(AppConfig.demoForTesting()),
          appDatabaseProvider.overrideWithValue(database),
          documentImportOwnerIdProvider.overrideWithValue('owner-a'),
        ],
      );
      addTearDown(container.dispose);
      await container.read(documentImportControllerProvider.future);
      final controller =
          container.read(documentImportControllerProvider.notifier);
      await controller.analyzeFile(_fixtureFile());
      final review = container
          .read(documentImportControllerProvider)
          .requireValue
          .batch!
          .candidates
          .single;
      await controller.setSelected(review.localId, true);
      final revised = DateTime.utc(2026, 12, 15, 8);
      final editing = controller.edit(
        review.localId,
        DocumentCandidateEdit(
            candidate: review.candidate.copyWith(dueAt: revised)),
      );
      expect(
          container.read(documentImportControllerProvider).requireValue.isBusy,
          isTrue);
      await controller.confirmSelected();
      expect(await database.select(database.assignments).get(), isEmpty);
      await editing;
      await controller.confirmSelected();
      final registered =
          await database.select(database.assignments).getSingle();
      expect(registered.dueAt.toUtc(), revised);
    });
  });
}

DocumentSelectedFile _fixtureFile({String deadline = '2026/12/14 17:00'}) {
  final bytes = Uint8List.fromList(
    utf8.encode('課題名：架空演習レポート\n提出期限：$deadline\n'),
  );
  return DocumentSelectedFile.validate(
    extension: 'txt',
    declaredSize: bytes.length,
    bytes: bytes,
  );
}
