import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/log_models.dart';

abstract class StorageService {
  Future<String?> loadRawJson();
  Future<void> saveRawJson(String jsonString);
  Future<bool> shareText(String text, {String subject = 'Logbook Export'});
  Future<bool> saveExportFile({
    required String filename,
    required String mimeType,
    required String content,
  });
  Future<String?> pickJsonFile();
}

class AndroidStorageService implements StorageService {
  static const MethodChannel _channel = MethodChannel('com.logbook.app/platform');

  @override
  Future<String?> loadRawJson() async {
    try {
      return await _channel.invokeMethod<String>('loadData');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> saveRawJson(String jsonString) async {
    try {
      await _channel.invokeMethod<bool>('saveData', {'content': jsonString});
    } on PlatformException {
      // Keep running in memory if storage call fails.
    } on MissingPluginException {
      // Fallback for non-Android test hosts.
    }
  }

  @override
  Future<bool> shareText(String text, {String subject = 'Logbook Export'}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {
        'text': text,
        'subject': subject,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> saveExportFile({
    required String filename,
    required String mimeType,
    required String content,
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('saveFile', {
        'filename': filename,
        'mimeType': mimeType,
        'content': content,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> pickJsonFile() async {
    try {
      return await _channel.invokeMethod<String>('openFile');
    } catch (_) {
      return null;
    }
  }
}

class MemoryStorageService implements StorageService {
  MemoryStorageService([this.raw]);

  String? raw;
  String? lastSharedText;
  String? lastSavedFile;
  String? mockPickResult;

  @override
  Future<String?> loadRawJson() async => raw;

  @override
  Future<void> saveRawJson(String jsonString) async {
    raw = jsonString;
  }

  @override
  Future<bool> shareText(String text, {String subject = 'Logbook Export'}) async {
    lastSharedText = text;
    return true;
  }

  @override
  Future<bool> saveExportFile({
    required String filename,
    required String mimeType,
    required String content,
  }) async {
    lastSavedFile = content;
    return true;
  }

  @override
  Future<String?> pickJsonFile() async => mockPickResult;
}

String buildPrettyJson(LogbookData data) {
  return const JsonEncoder.withIndent('  ').convert(data.toJson());
}

String csvEscape(dynamic val) {
  final s = val == null ? '' : val.toString();
  if (RegExp(r'[",\n\r]').hasMatch(s)) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String buildCsvExport({
  required List<LogEntry> entries,
  required List<LoggerSchema> loggers,
  LoggerSchema? specificLogger,
}) {
  final loggerMap = {for (final l in loggers) l.id: l};
  final extraKeys = <String>{};
  for (final e in entries) {
    extraKeys.addAll(e.extra.keys);
  }
  final extraList = extraKeys.toList()..sort();

  final headers = <String>[
    'Timestamp',
    'Logger',
    'Title',
    if (specificLogger != null)
      ...specificLogger.fields.map(
        (f) => f.unit.isNotEmpty ? '${f.label} (${f.unit})' : f.label,
      )
    else
      'Fields',
    ...extraList.map((k) => 'extra:$k'),
    'Tags',
    'Note',
  ];

  final lines = <String>[headers.map(csvEscape).join(',')];

  for (final e in entries) {
    final logger = loggerMap[e.loggerId];
    final row = <dynamic>[
      e.timestamp.toIso8601String(),
      logger?.name ?? '',
      e.title,
    ];
    if (specificLogger != null) {
      for (final f in specificLogger.fields) {
        row.add(e.values[f.id] ?? '');
      }
    } else {
      final pairs = <String>[];
      for (final f in logger?.fields ?? const <LogField>[]) {
        final v = e.values[f.id];
        if (v != null && v != '') {
          pairs.add('${f.label}=$v');
        }
      }
      row.add(pairs.join('; '));
    }
    for (final k in extraList) {
      row.add(e.extra[k] ?? '');
    }
    row.add(e.tags.join(' '));
    row.add(e.note);
    lines.add(row.map(csvEscape).join(','));
  }

  return lines.join('\n');
}
