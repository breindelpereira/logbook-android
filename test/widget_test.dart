import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:logbook_android/main.dart';
import 'package:logbook_android/models/log_models.dart';
import 'package:logbook_android/services/storage_service.dart';
import 'package:logbook_android/state/logbook_controller.dart';

void main() {
  group('parseQuickInput', () {
    test('extracts schema values, custom keys, and tags cleanly', () {
      const habits = LoggerSchema(
        id: 'log_habits',
        name: 'Daily Check-in',
        fields: [
          LogField(id: 'sleep', label: 'Sleep', type: FieldType.number, unit: 'hrs'),
          LogField(id: 'water', label: 'Water', type: FieldType.number, unit: 'ml'),
          LogField(id: 'mood', label: 'Mood', type: FieldType.rating),
          LogField(id: 'exercised', label: 'Exercised', type: FieldType.boolean),
        ],
      );
      final parsed = parseQuickInput(
        'Morning check sleep=7.5 water=500ml mood=4 exercised=yes custom="cold brew" #daily #health',
        habits,
      );
      expect(parsed.title, 'Morning check');
      expect(parsed.values['sleep'], 7.5);
      expect(parsed.values['water'], 500.0);
      expect(parsed.values['mood'], 4.0);
      expect(parsed.values['exercised'], true);
      expect(parsed.extra['custom'], 'cold brew');
      expect(parsed.tags, containsAll(['daily', 'health']));
    });

    test('does not steal URL query parameters as key=value pairs', () {
      const general = LoggerSchema(id: 'log_general', name: 'General');
      final parsed = parseQuickInput(
        'Read https://example.com/post?ref=home&id=42 #reading',
        general,
      );
      expect(parsed.extra, isEmpty);
      expect(parsed.tags, ['reading']);
      expect(parsed.title, contains('https://example.com/post?ref=home&id=42'));
    });
  });

  group('LogbookController & Serialization', () {
    test('persists, deletes with undo, exports CSV and round-trips JSON', () async {
      final storage = MemoryStorageService();
      final ctrl = LogbookController(storage: storage);
      await ctrl.init();

      final initialCount = ctrl.entries.length;
      expect(initialCount, greaterThanOrEqualTo(10));
      expect(ctrl.computeStreak(), greaterThanOrEqualTo(5));

      final created = await ctrl.quickLog(
        'Espresso amount=120 category=Food #coffee',
        loggerId: 'log_expenses',
      );
      expect(created, isNotNull);
      expect(ctrl.entries.length, initialCount + 1);
      expect(storage.raw, isNotNull);

      await ctrl.deleteEntry(created!.id);
      expect(ctrl.entries.length, initialCount);

      await ctrl.undoLastDelete();
      expect(ctrl.entries.length, initialCount + 1);

      final csv = ctrl.buildCurrentCsv();
      expect(csv, contains('Timestamp,Logger,Title'));
      expect(csv, contains('Espresso'));

      final backupJson = ctrl.buildJsonExport();
      final parsed = LogbookData.fromJson(jsonDecode(backupJson) as Map<String, dynamic>);
      expect(parsed.loggers.length, ctrl.loggers.length);
      expect(parsed.entries.length, ctrl.entries.length);
    });
  });

  group('LogbookApp UI', () {
    testWidgets('renders feed, logs an entry, and switches tabs cleanly', (tester) async {
      final storage = MemoryStorageService();
      final ctrl = LogbookController(storage: storage);
      await ctrl.init();

      await tester.pumpWidget(LogbookApp(controller: ctrl));
      await tester.pumpAndSettle();

      expect(find.text('Logbook'), findsOneWidget);
      expect(find.text('Morning Check-in'), findsWidgets);

      // Quick log an item
      await tester.enterText(
        find.byType(TextField).first,
        'Water bottle refilled=750 #hydration',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Log'));
      await tester.pumpAndSettle();

      expect(find.text('Water bottle'), findsOneWidget);
      expect(find.text('#hydration'), findsOneWidget);

      // Switch to Table tab
      await tester.tap(find.text('Table'));
      await tester.pumpAndSettle();
      expect(find.text('All entries table'), findsOneWidget);

      // Switch to Insights tab
      await tester.tap(find.text('Insights'));
      await tester.pumpAndSettle();
      expect(find.text('Numeric Field Trends'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Logging Activity'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Logging Activity'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Entries by Logger'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Entries by Logger'), findsOneWidget);
    });
  });
}
