import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../models/log_models.dart';
import '../services/storage_service.dart';

enum DateFilterRange {
  all('All time'),
  today('Today'),
  last7('Last 7 days'),
  last30('Last 30 days');

  const DateFilterRange(this.label);
  final String label;
}

class LogbookController extends ChangeNotifier {
  LogbookController({StorageService? storage})
      : _storage = storage ?? AndroidStorageService();

  final StorageService _storage;

  bool isLoaded = false;
  List<LoggerSchema> loggers = [];
  List<LogEntry> entries = [];
  String? activeLoggerId; // null = All Entries
  String searchQuery = '';
  String? tagFilter;
  DateFilterRange dateFilter = DateFilterRange.all;
  bool sortNewestFirst = true;
  String tableSortColumn = 'timestamp';
  bool tableSortAsc = false;
  String? selectedMetricKey;
  ThemeMode themeMode = ThemeMode.system;

  LogEntry? _lastDeletedEntry;
  int? _lastDeletedIndex;

  Future<void> init() async {
    final raw = await _storage.loadRawJson();
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final data = LogbookData.fromJson(decoded);
        loggers = data.loggers.isNotEmpty
            ? data.loggers
            : [
                const LoggerSchema(
                  id: 'log_general',
                  name: 'General',
                  description: 'Quick notes & custom logs',
                  colorIndex: 0,
                  isDefault: true,
                ),
              ];
        entries = data.entries;
        themeMode = _parseThemeMode(data.themeMode);
        isLoaded = true;
        notifyListeners();
        return;
      } catch (_) {
        // Corrupt file falls back cleanly to demo seed data.
      }
    }
    final seed = seedDemoData();
    loggers = seed.loggers;
    entries = seed.entries;
    isLoaded = true;
    await _persist();
    notifyListeners();
  }

  ThemeMode _parseThemeMode(String raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  String _themeModeString() {
    switch (themeMode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  LogbookData get snapshot => LogbookData(
        loggers: loggers,
        entries: entries,
        themeMode: _themeModeString(),
      );

  Future<void> _persist() async {
    final raw = jsonEncode(snapshot.toJson());
    await _storage.saveRawJson(raw);
  }

  int get storageBytes {
    try {
      return utf8.encode(jsonEncode(snapshot.toJson())).length;
    } catch (_) {
      return 0;
    }
  }

  LoggerSchema? getLogger(String? id) {
    if (id == null) return null;
    for (final l in loggers) {
      if (l.id == id) return l;
    }
    return null;
  }

  LoggerSchema get activeOrDefaultLogger =>
      getLogger(activeLoggerId) ?? loggers.first;

  int countForLogger(String loggerId) =>
      entries.where((e) => e.loggerId == loggerId).length;

  void setActiveLogger(String? id) {
    activeLoggerId = id;
    tableSortColumn = 'timestamp';
    tableSortAsc = !sortNewestFirst;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    searchQuery = q;
    notifyListeners();
  }

  void toggleTagFilter(String tag) {
    final clean = sanitizeTag(tag);
    tagFilter = (tagFilter == clean) ? null : clean;
    notifyListeners();
  }

  void clearFilters() {
    searchQuery = '';
    tagFilter = null;
    dateFilter = DateFilterRange.all;
    notifyListeners();
  }

  void setDateFilter(DateFilterRange range) {
    dateFilter = range;
    notifyListeners();
  }

  void toggleSortOrder() {
    sortNewestFirst = !sortNewestFirst;
    tableSortColumn = 'timestamp';
    tableSortAsc = !sortNewestFirst;
    notifyListeners();
  }

  void sortTableBy(String column) {
    if (tableSortColumn == column) {
      tableSortAsc = !tableSortAsc;
    } else {
      tableSortColumn = column;
      tableSortAsc = column != 'timestamp';
    }
    notifyListeners();
  }

  void setSelectedMetric(String key) {
    selectedMetricKey = key;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    await _persist();
  }

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      tagFilter != null ||
      dateFilter != DateFilterRange.all;

  List<LogEntry> get filteredEntries {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final q = searchQuery.trim().toLowerCase();

    final list = entries.where((e) {
      if (activeLoggerId != null && e.loggerId != activeLoggerId) return false;

      if (tagFilter != null) {
        final hasTag = e.tags.any((t) => t.toLowerCase() == tagFilter);
        if (!hasTag) return false;
      }

      if (dateFilter != DateFilterRange.all) {
        final cutoff = switch (dateFilter) {
          DateFilterRange.today => startOfToday,
          DateFilterRange.last7 => startOfToday.subtract(const Duration(days: 6)),
          DateFilterRange.last30 => startOfToday.subtract(const Duration(days: 29)),
          DateFilterRange.all => DateTime(1970),
        };
        if (e.timestamp.isBefore(cutoff)) return false;
      }

      if (q.isNotEmpty) {
        final loggerName = getLogger(e.loggerId)?.name ?? '';
        final buffer = StringBuffer()
          ..write(e.title)
          ..write(' ')
          ..write(e.note)
          ..write(' ')
          ..write(loggerName)
          ..write(' ')
          ..write(e.tags.join(' '));
        e.values.forEach((k, v) => buffer.write(' $k $v'));
        e.extra.forEach((k, v) => buffer.write(' $k $v'));
        if (!buffer.toString().toLowerCase().contains(q)) return false;
      }

      return true;
    }).toList();

    final dir = tableSortAsc ? 1 : -1;
    list.sort((a, b) {
      if (tableSortColumn == 'timestamp') {
        return a.timestamp.compareTo(b.timestamp) * dir;
      }
      if (tableSortColumn == 'title') {
        return a.title.toLowerCase().compareTo(b.title.toLowerCase()) * dir;
      }
      if (tableSortColumn == 'logger') {
        final la = getLogger(a.loggerId)?.name ?? '';
        final lb = getLogger(b.loggerId)?.name ?? '';
        return la.toLowerCase().compareTo(lb.toLowerCase()) * dir;
      }
      final va = a.values[tableSortColumn];
      final vb = b.values[tableSortColumn];
      final na = va is num ? va : num.tryParse('${va ?? ''}');
      final nb = vb is num ? vb : num.tryParse('${vb ?? ''}');
      if (na != null && nb != null) return na.compareTo(nb) * dir;
      return '${va ?? ''}'.toLowerCase().compareTo('${vb ?? ''}'.toLowerCase()) * dir;
    });

    return list;
  }

  List<MapEntry<String, int>> get topTags {
    final counts = <String, int>{};
    for (final e in entries) {
      for (final t in e.tags) {
        if (t.isNotEmpty) counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final list = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  // --- CRUD: Entries ---
  Future<LogEntry?> quickLog(String rawInput, {String? loggerId}) async {
    final target = getLogger(loggerId) ?? activeOrDefaultLogger;
    final parsed = parseQuickInput(rawInput, target);
    if (parsed.isEmpty) return null;

    final entry = LogEntry(
      id: makeId('ent'),
      loggerId: target.id,
      timestamp: DateTime.now(),
      title: parsed.title,
      values: parsed.values,
      extra: parsed.extra,
      tags: parsed.tags,
    );
    entries.insert(0, entry);
    notifyListeners();
    await _persist();
    return entry;
  }

  Future<void> saveEntry(LogEntry entry, {bool isNew = false}) async {
    if (isNew) {
      entries.insert(0, entry);
    } else {
      final idx = entries.indexWhere((e) => e.id == entry.id);
      if (idx != -1) {
        entries[idx] = entry;
      } else {
        entries.insert(0, entry);
      }
    }
    notifyListeners();
    await _persist();
  }

  Future<void> duplicateEntry(LogEntry source) async {
    final copy = source.copyWith(
      id: makeId('ent'),
      timestamp: DateTime.now(),
      values: Map<String, dynamic>.from(source.values),
      extra: Map<String, String>.from(source.extra),
      tags: List<String>.from(source.tags),
    );
    entries.insert(0, copy);
    notifyListeners();
    await _persist();
  }

  Future<bool> deleteEntry(String id) async {
    final idx = entries.indexWhere((e) => e.id == id);
    if (idx == -1) return false;
    _lastDeletedEntry = entries[idx];
    _lastDeletedIndex = idx;
    entries.removeAt(idx);
    notifyListeners();
    await _persist();
    return true;
  }

  Future<void> undoLastDelete() async {
    final entry = _lastDeletedEntry;
    if (entry == null) return;
    final idx = (_lastDeletedIndex ?? 0).clamp(0, entries.length);
    entries.insert(idx, entry);
    _lastDeletedEntry = null;
    _lastDeletedIndex = null;
    notifyListeners();
    await _persist();
  }

  // --- CRUD: Loggers ---
  Future<void> saveLogger(LoggerSchema logger, {bool isNew = false}) async {
    if (isNew) {
      loggers.add(logger);
      activeLoggerId = logger.id;
    } else {
      final idx = loggers.indexWhere((l) => l.id == logger.id);
      if (idx != -1) {
        loggers[idx] = logger;
      }
    }
    notifyListeners();
    await _persist();
  }

  Future<bool> deleteLogger(String id) async {
    if (loggers.length <= 1) return false;
    loggers.removeWhere((l) => l.id == id);
    entries.removeWhere((e) => e.loggerId == id);
    if (activeLoggerId == id) activeLoggerId = null;
    notifyListeners();
    await _persist();
    return true;
  }

  // --- Analytics ---
  int get entriesLast7Days {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return entries.where((e) => e.timestamp.isAfter(cutoff)).length;
  }

  int computeStreak({DateTime? now}) {
    final activeDays = entries.map((e) => dayKey(e.timestamp)).toSet();
    if (activeDays.isEmpty) return 0;
    var cursor = (now ?? DateTime.now()).toLocal();
    cursor = DateTime(cursor.year, cursor.month, cursor.day);
    if (!activeDays.contains(dayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (activeDays.contains(dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Map<String, int> get dailyCounts {
    final map = <String, int>{};
    for (final e in entries) {
      final k = dayKey(e.timestamp);
      map[k] = (map[k] ?? 0) + 1;
    }
    return map;
  }

  List<NumericMetric> get numericMetrics {
    final list = <NumericMetric>[];
    for (final logger in loggers) {
      for (final field in logger.fields) {
        if (field.type == FieldType.number || field.type == FieldType.rating) {
          final pts = entries
              .where((e) => e.loggerId == logger.id)
              .map((e) {
                final raw = e.values[field.id];
                if (raw == null || raw == '') return null;
                final num? val = raw is num ? raw : num.tryParse(raw.toString());
                if (val == null || !val.isFinite) return null;
                return MetricPoint(
                  timestamp: e.timestamp,
                  value: val.toDouble(),
                  label: e.title.isNotEmpty ? e.title : field.label,
                );
              })
              .whereType<MetricPoint>()
              .toList()
            ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

          if (pts.isNotEmpty) {
            list.add(
              NumericMetric(
                logger: logger,
                field: field,
                points: pts.length > 24 ? pts.sublist(pts.length - 24) : pts,
              ),
            );
          }
        }
      }
    }
    return list;
  }

  NumericMetric? get activeMetric {
    final list = numericMetrics;
    if (list.isEmpty) return null;
    if (selectedMetricKey != null) {
      for (final m in list) {
        if (m.key == selectedMetricKey) return m;
      }
    }
    return list.first;
  }

  // --- Export / Import ---
  String buildJsonExport() => buildPrettyJson(snapshot);

  String buildCurrentCsv() => buildCsvExport(
        entries: filteredEntries,
        loggers: loggers,
        specificLogger: getLogger(activeLoggerId),
      );

  Future<bool> exportJsonToFile() {
    final stamp = dayKey(DateTime.now());
    return _storage.saveExportFile(
      filename: 'logbook-backup-$stamp.json',
      mimeType: 'application/json',
      content: buildJsonExport(),
    );
  }

  Future<bool> exportCsvToFile() {
    final stamp = dayKey(DateTime.now());
    final active = getLogger(activeLoggerId);
    final slug = active != null ? slugKey(active.name) : 'all-entries';
    return _storage.saveExportFile(
      filename: 'logbook-$slug-$stamp.csv',
      mimeType: 'text/csv',
      content: buildCurrentCsv(),
    );
  }

  Future<bool> shareJson() =>
      _storage.shareText(buildJsonExport(), subject: 'Logbook JSON Backup');

  Future<bool> shareCsv() =>
      _storage.shareText(buildCurrentCsv(), subject: 'Logbook CSV Export');

  Future<int?> importJsonFromPicker({required bool replace}) async {
    final raw = await _storage.pickJsonFile();
    if (raw == null || raw.trim().isEmpty) return null;
    return importJsonString(raw, replace: replace);
  }

  Future<int> importJsonString(String raw, {required bool replace}) async {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final incoming = LogbookData.fromJson(decoded);
    if (replace) {
      loggers = incoming.loggers.isNotEmpty
          ? incoming.loggers
          : [
              const LoggerSchema(
                id: 'log_general',
                name: 'General',
                description: 'Quick notes & custom logs',
                isDefault: true,
              ),
            ];
      entries = incoming.entries;
      activeLoggerId = null;
    } else {
      final lMap = {for (final l in loggers) l.id: l};
      for (final l in incoming.loggers) {
        lMap[l.id] = l;
      }
      loggers = lMap.values.toList();

      final eMap = {for (final e in entries) e.id: e};
      for (final e in incoming.entries) {
        eMap[e.id] = e;
      }
      entries = eMap.values.toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
    notifyListeners();
    await _persist();
    return incoming.entries.length;
  }

  Future<void> restoreSampleData() async {
    final seed = seedDemoData();
    loggers = seed.loggers;
    entries = seed.entries;
    activeLoggerId = null;
    tagFilter = null;
    searchQuery = '';
    dateFilter = DateFilterRange.all;
    notifyListeners();
    await _persist();
  }

  Future<void> clearAllData() async {
    loggers = [
      const LoggerSchema(
        id: 'log_general',
        name: 'General',
        description: 'Quick notes & custom logs',
        colorIndex: 0,
        isDefault: true,
      ),
    ];
    entries = [];
    activeLoggerId = null;
    tagFilter = null;
    searchQuery = '';
    dateFilter = DateFilterRange.all;
    notifyListeners();
    await _persist();
  }
}
