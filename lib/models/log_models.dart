import 'dart:math';

enum FieldType {
  text('Text'),
  number('Number'),
  rating('Rating (1–5)'),
  boolean('Yes / No'),
  select('Dropdown'),
  url('Link (URL)'),
  textarea('Long text');

  const FieldType(this.label);
  final String label;

  static FieldType fromName(String? raw) {
    for (final t in FieldType.values) {
      if (t.name == raw) return t;
    }
    return FieldType.text;
  }
}

class LogField {
  const LogField({
    required this.id,
    required this.label,
    required this.type,
    this.unit = '',
    this.options = const [],
  });

  final String id;
  final String label;
  final FieldType type;
  final String unit;
  final List<String> options;

  LogField copyWith({
    String? id,
    String? label,
    FieldType? type,
    String? unit,
    List<String>? options,
  }) {
    return LogField(
      id: id ?? this.id,
      label: label ?? this.label,
      type: type ?? this.type,
      unit: unit ?? this.unit,
      options: options ?? this.options,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'type': type.name,
    'unit': unit,
    'options': options,
  };

  factory LogField.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    return LogField(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? json['id'] as String
          : makeId('fld'),
      label: (json['label'] as String?) ?? 'Field',
      type: FieldType.fromName(json['type'] as String?),
      unit: (json['unit'] as String?) ?? '',
      options: rawOptions is List
          ? rawOptions.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
          : const [],
    );
  }

  String formatValue(dynamic raw) {
    if (raw == null || raw == '') return '';
    switch (type) {
      case FieldType.boolean:
        final b = raw == true || raw.toString().toLowerCase() == 'true';
        return b ? 'Yes' : 'No';
      case FieldType.rating:
        final num? n = raw is num ? raw : num.tryParse(raw.toString());
        if (n == null) return raw.toString();
        final stars = n.round().clamp(0, 5);
        return '$stars/5 ${'★' * stars}${'☆' * (5 - stars)}';
      case FieldType.number:
        final formatted = formatCompactNumber(raw);
        return unit.isNotEmpty ? '$formatted $unit' : formatted;
      default:
        return raw.toString();
    }
  }
}

class LoggerSchema {
  const LoggerSchema({
    required this.id,
    required this.name,
    this.description = '',
    this.colorIndex = 0,
    this.fields = const [],
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String description;
  final int colorIndex;
  final List<LogField> fields;
  final bool isDefault;

  LoggerSchema copyWith({
    String? id,
    String? name,
    String? description,
    int? colorIndex,
    List<LogField>? fields,
    bool? isDefault,
  }) {
    return LoggerSchema(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      colorIndex: colorIndex ?? this.colorIndex,
      fields: fields ?? this.fields,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'color': colorIndex,
    'isDefault': isDefault,
    'fields': fields.map((f) => f.toJson()).toList(),
  };

  factory LoggerSchema.fromJson(Map<String, dynamic> json) {
    final rawFields = json['fields'];
    return LoggerSchema(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? json['id'] as String
          : makeId('log'),
      name: (json['name'] as String?) ?? 'Logger',
      description: (json['description'] as String?) ?? '',
      colorIndex: (json['color'] is int)
          ? json['color'] as int
          : int.tryParse('${json['color']}') ?? 0,
      isDefault: json['isDefault'] == true,
      fields: rawFields is List
          ? rawFields
              .whereType<Map<String, dynamic>>()
              .map(LogField.fromJson)
              .toList()
          : const [],
    );
  }
}

class LogEntry {
  const LogEntry({
    required this.id,
    required this.loggerId,
    required this.timestamp,
    this.title = '',
    this.values = const {},
    this.extra = const {},
    this.note = '',
    this.tags = const [],
  });

  final String id;
  final String loggerId;
  final DateTime timestamp;
  final String title;
  final Map<String, dynamic> values;
  final Map<String, String> extra;
  final String note;
  final List<String> tags;

  LogEntry copyWith({
    String? id,
    String? loggerId,
    DateTime? timestamp,
    String? title,
    Map<String, dynamic>? values,
    Map<String, String>? extra,
    String? note,
    List<String>? tags,
  }) {
    return LogEntry(
      id: id ?? this.id,
      loggerId: loggerId ?? this.loggerId,
      timestamp: timestamp ?? this.timestamp,
      title: title ?? this.title,
      values: values ?? this.values,
      extra: extra ?? this.extra,
      note: note ?? this.note,
      tags: tags ?? this.tags,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'loggerId': loggerId,
    'timestamp': timestamp.toIso8601String(),
    'title': title,
    'values': values,
    'extra': extra,
    'note': note,
    'tags': tags,
  };

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    final rawValues = json['values'];
    final rawExtra = json['extra'];
    final rawTags = json['tags'];
    return LogEntry(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? json['id'] as String
          : makeId('ent'),
      loggerId: (json['loggerId'] as String?) ?? 'log_general',
      timestamp: DateTime.tryParse('${json['timestamp'] ?? ''}') ?? DateTime.now(),
      title: (json['title'] as String?) ?? '',
      values: rawValues is Map
          ? rawValues.map((k, v) => MapEntry(k.toString(), v))
          : const {},
      extra: rawExtra is Map
          ? rawExtra.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''))
          : const {},
      note: (json['note'] as String?) ?? '',
      tags: rawTags is List
          ? rawTags.map((e) => sanitizeTag(e.toString())).where((s) => s.isNotEmpty).toSet().toList()
          : const [],
    );
  }
}

class LogbookData {
  const LogbookData({
    required this.loggers,
    required this.entries,
    this.themeMode = 'system',
  });

  final List<LoggerSchema> loggers;
  final List<LogEntry> entries;
  final String themeMode; // 'system' | 'light' | 'dark'

  Map<String, dynamic> toJson() => {
    'app': 'Logbook',
    'version': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'themeMode': themeMode,
    'loggers': loggers.map((l) => l.toJson()).toList(),
    'entries': entries.map((e) => e.toJson()).toList(),
  };

  factory LogbookData.fromJson(Map<String, dynamic> json) {
    final rawLoggers = json['loggers'];
    final rawEntries = json['entries'];
    if (rawLoggers is! List || rawEntries is! List) {
      throw const FormatException('Backup must contain "loggers" and "entries" lists.');
    }
    return LogbookData(
      themeMode: (json['themeMode'] as String?) ?? 'system',
      loggers: rawLoggers
          .whereType<Map>()
          .map((m) => LoggerSchema.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      entries: rawEntries
          .whereType<Map>()
          .map((m) => LogEntry.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
    );
  }
}

class ParsedQuickLog {
  const ParsedQuickLog({
    required this.title,
    required this.values,
    required this.extra,
    required this.tags,
  });

  final String title;
  final Map<String, dynamic> values;
  final Map<String, String> extra;
  final List<String> tags;

  bool get isEmpty =>
      title.isEmpty && values.isEmpty && extra.isEmpty && tags.isEmpty;
}

class NumericMetric {
  const NumericMetric({
    required this.logger,
    required this.field,
    required this.points,
  });

  final LoggerSchema logger;
  final LogField field;
  final List<MetricPoint> points;

  String get key => '${logger.id}::${field.id}';
  double get latest => points.isEmpty ? 0 : points.last.value;
  double get sum => points.fold(0.0, (acc, p) => acc + p.value);
  double get avg => points.isEmpty ? 0 : sum / points.length;
  double get minVal => points.isEmpty ? 0 : points.map((p) => p.value).reduce(min);
  double get maxVal => points.isEmpty ? 0 : points.map((p) => p.value).reduce(max);
}

class MetricPoint {
  const MetricPoint({
    required this.timestamp,
    required this.value,
    required this.label,
  });

  final DateTime timestamp;
  final double value;
  final String label;
}

final Random _rand = Random();

String makeId(String prefix) {
  final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r = _rand.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return '${prefix}_${ts}_$r';
}

String slugKey(String input) {
  return input
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
}

String sanitizeTag(String raw) {
  return raw
      .replaceFirst(RegExp(r'^#+'), '')
      .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '')
      .trim()
      .toLowerCase();
}

String formatCompactNumber(dynamic val) {
  final num? n = val is num ? val : num.tryParse(val.toString());
  if (n == null || !n.isFinite) return val.toString();
  if (n == n.roundToDouble()) {
    final s = n.round().toString();
    return s.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
  }
  final fixed = n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  final parts = fixed.split('.');
  parts[0] = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return parts.join('.');
}

String dayKey(DateTime dt) {
  final l = dt.toLocal();
  final y = l.year.toString().padLeft(4, '0');
  final m = l.month.toString().padLeft(2, '0');
  final d = l.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String formatShortDate(DateTime dt) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final l = dt.toLocal();
  return '${months[l.month - 1]} ${l.day}';
}

String formatFullDate(DateTime dt) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final l = dt.toLocal();
  return '${months[l.month - 1]} ${l.day}, ${l.year}';
}

String formatTimeOfDay(DateTime dt) {
  final l = dt.toLocal();
  final hour12 = l.hour % 12 == 0 ? 12 : l.hour % 12;
  final minStr = l.minute.toString().padLeft(2, '0');
  final period = l.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:$minStr $period';
}

String formatDayHeading(DateTime dt, {DateTime? now}) {
  final ref = (now ?? DateTime.now()).toLocal();
  final today = DateTime(ref.year, ref.month, ref.day);
  final l = dt.toLocal();
  final target = DateTime(l.year, l.month, l.day);
  final diff = today.difference(target).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final wd = weekdays[target.weekday - 1];
  if (target.year == today.year) {
    return '$wd, ${formatShortDate(target)}';
  }
  return '$wd, ${formatFullDate(target)}';
}

ParsedQuickLog parseQuickInput(String text, LoggerSchema? logger) {
  final tags = <String>[];
  final kv = <String, String>{};

  // Extract #tags
  final tagRegex = RegExp(r'(^|\s)#([a-zA-Z0-9_-]+)');
  var cleaned = text.replaceAllMapped(tagRegex, (m) {
    final tag = sanitizeTag(m.group(2) ?? '');
    if (tag.isNotEmpty) tags.add(tag);
    return m.group(1) ?? '';
  });

  // Extract key=value or key="quoted value" without stealing URL query params (?foo=bar)
  final kvRegex = RegExp(
    r'''(^|[\s,])([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s,;]+))''',
  );
  cleaned = cleaned.replaceAllMapped(kvRegex, (m) {
    final key = m.group(2) ?? '';
    final val = m.group(3) ?? m.group(4) ?? m.group(5) ?? '';
    if (key.isNotEmpty) kv[key] = val;
    return m.group(1) ?? '';
  });

  cleaned = cleaned
      .replaceAll(RegExp(r'^[\s,;]+|[\s,;]+$'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  final values = <String, dynamic>{};
  final extra = <String, String>{};
  final fields = logger?.fields ?? const <LogField>[];

  kv.forEach((rawKey, rawVal) {
    final norm = slugKey(rawKey);
    LogField? matched;
    for (final f in fields) {
      if (slugKey(f.id) == norm || slugKey(f.label) == norm) {
        matched = f;
        break;
      }
    }
    if (matched != null) {
      switch (matched.type) {
        case FieldType.number:
        case FieldType.rating:
          final numStr = rawVal.replaceAll(RegExp(r'[^0-9.-]'), '');
          final parsed = double.tryParse(numStr);
          values[matched.id] = parsed ?? rawVal;
          break;
        case FieldType.boolean:
          values[matched.id] =
              RegExp(r'^(true|yes|y|1|done)$', caseSensitive: false).hasMatch(rawVal);
          break;
        default:
          values[matched.id] = rawVal;
      }
    } else {
      extra[rawKey] = rawVal;
    }
  });

  return ParsedQuickLog(
    title: cleaned,
    values: values,
    extra: extra,
    tags: tags.toSet().toList(),
  );
}

LogbookData seedDemoData({DateTime? now}) {
  final base = (now ?? DateTime.now()).toLocal();
  DateTime ago(int days, int hour, int minute) {
    final d = base.subtract(Duration(days: days));
    return DateTime(d.year, d.month, d.day, hour, minute);
  }

  final loggers = <LoggerSchema>[
    const LoggerSchema(
      id: 'log_general',
      name: 'General',
      description: 'Quick notes, snippets & arbitrary key/value logs',
      colorIndex: 0,
      isDefault: true,
      fields: [],
    ),
    const LoggerSchema(
      id: 'log_habits',
      name: 'Daily Check-in',
      description: 'Sleep, hydration, mood & daily exercise',
      colorIndex: 1,
      fields: [
        LogField(id: 'sleep', label: 'Sleep', type: FieldType.number, unit: 'hrs'),
        LogField(id: 'water', label: 'Water', type: FieldType.number, unit: 'ml'),
        LogField(id: 'mood', label: 'Mood', type: FieldType.rating),
        LogField(id: 'exercised', label: 'Exercised', type: FieldType.boolean),
      ],
    ),
    const LoggerSchema(
      id: 'log_expenses',
      name: 'Expenses',
      description: 'Spending log with category & payment method',
      colorIndex: 2,
      fields: [
        LogField(id: 'amount', label: 'Amount', type: FieldType.number, unit: '₹'),
        LogField(
          id: 'category',
          label: 'Category',
          type: FieldType.select,
          options: ['Food', 'Transport', 'Groceries', 'Utilities', 'Tech', 'Other'],
        ),
        LogField(
          id: 'method',
          label: 'Method',
          type: FieldType.select,
          options: ['UPI', 'Card', 'Cash'],
        ),
      ],
    ),
    const LoggerSchema(
      id: 'log_workouts',
      name: 'Workouts',
      description: 'Exercise, weight, sets × reps & effort',
      colorIndex: 3,
      fields: [
        LogField(id: 'exercise', label: 'Exercise', type: FieldType.text),
        LogField(id: 'weight', label: 'Weight', type: FieldType.number, unit: 'kg'),
        LogField(id: 'sets_reps', label: 'Sets × Reps', type: FieldType.text),
        LogField(id: 'rpe', label: 'Effort', type: FieldType.rating),
      ],
    ),
    const LoggerSchema(
      id: 'log_reading',
      name: 'Reading & Media',
      description: 'Books, articles, podcasts & key takeaways',
      colorIndex: 4,
      fields: [
        LogField(
          id: 'format',
          label: 'Format',
          type: FieldType.select,
          options: ['Book', 'Article', 'Podcast', 'Video'],
        ),
        LogField(id: 'minutes', label: 'Duration', type: FieldType.number, unit: 'min'),
        LogField(id: 'rating', label: 'Rating', type: FieldType.rating),
        LogField(id: 'link', label: 'URL', type: FieldType.url),
      ],
    ),
  ];

  final entries = <LogEntry>[
    LogEntry(
      id: 'ent_seed_1',
      loggerId: 'log_habits',
      timestamp: ago(0, 7, 30),
      title: 'Morning Check-in',
      values: {'sleep': 7.5, 'water': 600, 'mood': 4, 'exercised': true},
      extra: {'caffeine': '1 cup filter coffee'},
      note: 'Woke up before the alarm. Solid focus block planned.',
      tags: ['morning', 'energy'],
    ),
    LogEntry(
      id: 'ent_seed_2',
      loggerId: 'log_expenses',
      timestamp: ago(0, 8, 45),
      title: 'Filter coffee & dosa',
      values: {'amount': 185, 'category': 'Food', 'method': 'UPI'},
      extra: {'place': 'Corner Cafe'},
      tags: ['food', 'breakfast'],
    ),
    LogEntry(
      id: 'ent_seed_3',
      loggerId: 'log_general',
      timestamp: ago(1, 16, 20),
      title: 'Router restart fixed drop',
      extra: {'ping_before': '184ms', 'ping_after': '14ms', 'isp': 'Fiber'},
      note: 'Switched 5GHz channel from auto to 36; packet loss dropped to 0%.',
      tags: ['home', 'network'],
    ),
    LogEntry(
      id: 'ent_seed_4',
      loggerId: 'log_workouts',
      timestamp: ago(1, 18, 10),
      title: 'Upper Body Session',
      values: {'exercise': 'Bench Press', 'weight': 65, 'sets_reps': '4 × 8', 'rpe': 4},
      extra: {'rest_sec': '90'},
      note: 'Last set felt strong. Ready to bump +2.5 kg next week.',
      tags: ['strength', 'gym'],
    ),
    LogEntry(
      id: 'ent_seed_5',
      loggerId: 'log_habits',
      timestamp: ago(1, 8, 0),
      title: 'Morning Check-in',
      values: {'sleep': 6.8, 'water': 2100, 'mood': 4, 'exercised': true},
      note: 'Hit hydration target before dinner.',
      tags: ['morning'],
    ),
    LogEntry(
      id: 'ent_seed_6',
      loggerId: 'log_expenses',
      timestamp: ago(2, 19, 15),
      title: 'Weekly produce basket',
      values: {'amount': 940, 'category': 'Groceries', 'method': 'UPI'},
      note: 'Fruits, greens, oats, eggs.',
      tags: ['groceries'],
    ),
    LogEntry(
      id: 'ent_seed_7',
      loggerId: 'log_reading',
      timestamp: ago(2, 22, 0),
      title: 'The Design of Everyday Things',
      values: {'format': 'Book', 'minutes': 42, 'rating': 5},
      extra: {'chapter': 'Ch. 2', 'page': '68'},
      note: 'Clear breakdown of conceptual models and affordances vs signifiers.',
      tags: ['design', 'reading'],
    ),
    LogEntry(
      id: 'ent_seed_8',
      loggerId: 'log_habits',
      timestamp: ago(2, 7, 45),
      title: 'Morning Check-in',
      values: {'sleep': 7.2, 'water': 1850, 'mood': 3, 'exercised': false},
      note: 'Rest day, lots of meetings.',
      tags: ['rest'],
    ),
    LogEntry(
      id: 'ent_seed_9',
      loggerId: 'log_expenses',
      timestamp: ago(3, 13, 10),
      title: 'Lunch bowl',
      values: {'amount': 320, 'category': 'Food', 'method': 'Card'},
      tags: ['food'],
    ),
    LogEntry(
      id: 'ent_seed_10',
      loggerId: 'log_habits',
      timestamp: ago(3, 8, 5),
      title: 'Morning Check-in',
      values: {'sleep': 8.1, 'water': 2400, 'mood': 5, 'exercised': true},
      note: 'Best sleep of the week.',
      tags: ['morning', 'energy'],
    ),
    LogEntry(
      id: 'ent_seed_11',
      loggerId: 'log_workouts',
      timestamp: ago(4, 17, 40),
      title: 'Leg Day',
      values: {'exercise': 'Back Squat', 'weight': 80, 'sets_reps': '3 × 6', 'rpe': 5},
      extra: {'warmup': '10m bike'},
      note: 'Depth felt consistent across all sets.',
      tags: ['strength', 'gym'],
    ),
    LogEntry(
      id: 'ent_seed_12',
      loggerId: 'log_habits',
      timestamp: ago(4, 7, 50),
      title: 'Morning Check-in',
      values: {'sleep': 6.4, 'water': 1700, 'mood': 3, 'exercised': true},
      tags: ['morning'],
    ),
    LogEntry(
      id: 'ent_seed_13',
      loggerId: 'log_expenses',
      timestamp: ago(5, 11, 20),
      title: 'USB-C hub cable',
      values: {'amount': 1299, 'category': 'Tech', 'method': 'Card'},
      extra: {'warranty': '1 year'},
      note: 'Replaced frayed travel cable.',
      tags: ['gear'],
    ),
    LogEntry(
      id: 'ent_seed_14',
      loggerId: 'log_habits',
      timestamp: ago(5, 8, 15),
      title: 'Morning Check-in',
      values: {'sleep': 7.0, 'water': 2000, 'mood': 4, 'exercised': false},
      tags: ['morning'],
    ),
    LogEntry(
      id: 'ent_seed_15',
      loggerId: 'log_habits',
      timestamp: ago(6, 8, 30),
      title: 'Morning Check-in',
      values: {'sleep': 7.8, 'water': 2250, 'mood': 5, 'exercised': true},
      note: 'Long outdoor walk in the evening.',
      tags: ['weekend', 'energy'],
    ),
  ];

  return LogbookData(loggers: loggers, entries: entries);
}
