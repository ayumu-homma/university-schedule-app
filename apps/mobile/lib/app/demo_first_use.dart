import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;
import 'package:flutter/material.dart';

import '../features/timetable/data/local_schedule_repository.dart';
import '../local_db/app_database.dart';
import '../local_db/demo_seed.dart';
import 'theme/app_theme.dart';

enum DemoFirstUseChoice { sample, ownSchedule }

class DemoFirstUseStore {
  const DemoFirstUseStore(this.database);

  final AppDatabase database;

  Future<DemoFirstUseChoice?> load() => database.transaction(() async {
        final saved = await loadSavedChoice();
        if (saved != null) return saved;

        final legacyCalendar = await (database.select(database.calendars)
              ..where((row) =>
                  row.ownerUserId.equals(demoUserId) &
                  row.id.equals(demoPersonalCalendarId)))
            .getSingleOrNull();
        if (legacyCalendar == null) return null;

        await _record(DemoFirstUseChoice.sample);
        return DemoFirstUseChoice.sample;
      });

  Future<void> choose(DemoFirstUseChoice choice) =>
      database.transaction(() async {
        if (await loadSavedChoice() != null) return;
        await DriftDemoSeeder(database).seed(
          includeSampleSchedule: choice == DemoFirstUseChoice.sample,
        );
        await _record(choice);
      });

  Future<DemoFirstUseChoice?> loadSavedChoice() async {
    final row = await (database.select(database.demoInstallChoices)
          ..where((row) => row.ownerUserId.equals(demoUserId)))
        .getSingleOrNull();
    if (row == null) return null;
    return row.includeSampleSchedule
        ? DemoFirstUseChoice.sample
        : DemoFirstUseChoice.ownSchedule;
  }

  Future<void> _record(DemoFirstUseChoice choice) async {
    await database.into(database.demoInstallChoices).insert(
          DemoInstallChoicesCompanion(
            ownerUserId: const Value(demoUserId),
            includeSampleSchedule: Value(choice == DemoFirstUseChoice.sample),
          ),
        );
  }
}

class DemoFirstUseApp extends StatefulWidget {
  const DemoFirstUseApp({required this.store, required this.app, super.key});

  final DemoFirstUseStore store;
  final Widget app;

  @override
  State<DemoFirstUseApp> createState() => _DemoFirstUseAppState();
}

class _DemoFirstUseAppState extends State<DemoFirstUseApp> {
  bool _ready = false;
  bool _saving = false;
  bool _failed = false;

  Future<void> _choose(DemoFirstUseChoice choice) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.store.choose(choice);
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.app;
    return MaterialApp(
      title: 'Uni Schedule',
      theme: AppTheme.light(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(title: const Text('Uni Schedule')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  const Text('端末内で使えます。アカウント登録は不要です。'),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _saving
                        ? null
                        : () => _choose(DemoFirstUseChoice.sample),
                    child: const Text('見本を試す'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => _choose(DemoFirstUseChoice.ownSchedule),
                    child: const Text('自分の時間割を作る'),
                  ),
                  if (_failed) const Text('時間割を準備できませんでした。もう一度お試しください。'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
