import 'package:material_ui/material_ui.dart';
import '../models/log_models.dart';
import '../state/logbook_controller.dart';
import '../theme/logbook_theme.dart';
import '../widgets/charts.dart';
import '../widgets/data_tools_sheet.dart';
import '../widgets/entry_editor_sheet.dart';
import '../widgets/logger_editor_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final LogbookController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0; // 0: Log, 1: Table, 2: Insights
  bool _searching = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _quickCtrl = TextEditingController();

  LogbookController get c => widget.controller;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _quickCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuickLog() async {
    final text = _quickCtrl.text.trim();
    if (text.isEmpty) return;
    final entry = await c.quickLog(text);
    if (!mounted) return;
    if (entry != null) {
      _quickCtrl.clear();
      FocusScope.of(context).unfocus();
      final target = c.getLogger(entry.loggerId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logged to ${target?.name ?? 'Logbook'}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openEntryEditor({LogEntry? entry}) async {
    await EntryEditorSheet.show(
      context,
      controller: c,
      existingEntry: entry,
      initialLoggerId: c.activeLoggerId,
    );
  }

  Future<void> _deleteWithUndo(LogEntry entry) async {
    await c.deleteEntry(entry.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Entry deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: c.undoLastDelete,
        ),
      ),
    );
  }

  void _showDateFilterMenu() async {
    final picked = await showModalBottomSheet<DateFilterRange>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ...DateFilterRange.values.map(
              (r) => ListTile(
                title: Text(r.label),
                trailing: c.dateFilter == r ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, r),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) c.setDateFilter(picked);
  }

  @override
  Widget build(BuildContext context) {
    final activeLogger = c.getLogger(c.activeLoggerId);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: c.setSearchQuery,
                decoration: const InputDecoration(
                  hintText: 'Search titles, keys, values, tags…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              )
            : Row(
                children: [
                  if (_tabIndex == 2)
                    const Text(
                      'Insights',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    )
                  else if (activeLogger != null) ...[
                    CircleAvatar(
                      radius: 5,
                      backgroundColor: LogbookTheme.loggerColor(context, activeLogger.colorIndex),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        activeLogger.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ] else
                    const Text(
                      'Logbook',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                ],
              ),
        actions: [
          if (_tabIndex != 2)
            IconButton(
              tooltip: _searching ? 'Close search' : 'Search',
              icon: Icon(_searching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _searching = !_searching;
                  if (!_searching) {
                    _searchCtrl.clear();
                    c.setSearchQuery('');
                  }
                });
              },
            ),
          if (_tabIndex != 2 && activeLogger != null)
            IconButton(
              tooltip: 'Edit logger schema',
              icon: const Icon(Icons.tune),
              onPressed: () => LoggerEditorSheet.show(
                context,
                controller: c,
                existingLogger: activeLogger,
              ),
            ),
          IconButton(
            tooltip: 'Data & Settings',
            icon: const Icon(Icons.more_vert),
            onPressed: () => DataToolsSheet.show(context, c),
          ),
        ],
        bottom: _tabIndex != 2
            ? PreferredSize(
                preferredSize: const Size.fromHeight(48),
                child: _LoggerChipBar(controller: c),
              )
            : null,
      ),
      body: _tabIndex == 0
          ? _buildFeedTab(theme, scheme, activeLogger)
          : _tabIndex == 1
              ? _buildTableTab(theme, scheme, activeLogger)
              : _buildInsightsTab(theme, scheme),
      floatingActionButton: _tabIndex == 2
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEntryEditor(),
              icon: const Icon(Icons.add),
              label: const Text('Log'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.notes_outlined),
            selectedIcon: Icon(Icons.notes),
            label: 'Log',
          ),
          NavigationDestination(
            icon: Icon(Icons.table_chart_outlined),
            selectedIcon: Icon(Icons.table_chart),
            label: 'Table',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Insights',
          ),
        ],
      ),
    );
  }

  Widget _buildQuickBar(ThemeData theme, ColorScheme scheme, LoggerSchema? activeLogger) {
    final target = activeLogger ?? c.activeOrDefaultLogger;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quickCtrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _submitQuickLog(),
                    decoration: InputDecoration(
                      hintText: 'Quick log to ${target.name}…',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                    ),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _submitQuickLog,
                  child: const Text('Log'),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2, right: 4),
              child: Text(
                'Use key=value for fields and #tag to categorize',
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterRow(ThemeData theme, ColorScheme scheme, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ActionChip(
            avatar: const Icon(Icons.calendar_today, size: 14),
            label: Text(c.dateFilter.label),
            visualDensity: VisualDensity.compact,
            onPressed: _showDateFilterMenu,
          ),
          ActionChip(
            avatar: Icon(c.sortNewestFirst ? Icons.arrow_downward : Icons.arrow_upward, size: 14),
            label: Text(c.sortNewestFirst ? 'Newest' : 'Oldest'),
            visualDensity: VisualDensity.compact,
            onPressed: c.toggleSortOrder,
          ),
          if (c.tagFilter != null)
            InputChip(
              label: Text('#${c.tagFilter}'),
              visualDensity: VisualDensity.compact,
              onDeleted: () => c.toggleTagFilter(c.tagFilter!),
            ),
          Text(
            '$count ${count == 1 ? 'entry' : 'entries'}',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedTab(ThemeData theme, ColorScheme scheme, LoggerSchema? activeLogger) {
    final entries = c.filteredEntries;

    // Group entries by dayKey preserving sort order
    final grouped = <String, List<LogEntry>>{};
    for (final e in entries) {
      grouped.putIfAbsent(dayKey(e.timestamp), () => []).add(e);
    }
    final groups = grouped.entries.toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 92),
      children: [
        _buildQuickBar(theme, scheme, activeLogger),
        _buildFilterRow(theme, scheme, entries.length),
        if (entries.isEmpty)
          _EmptyState(
            hasFilters: c.hasActiveFilters,
            onNewEntry: () => _openEntryEditor(),
            onClearFilters: () {
              _searchCtrl.clear();
              c.clearFilters();
            },
          )
        else
          ...groups.map((group) {
            final sampleDt = group.value.first.timestamp;
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Row(
                      children: [
                        Text(
                          formatDayHeading(sampleDt).toUpperCase(),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${group.value.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < group.value.length; i++) ...[
                          if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
                          _EntryTile(
                            entry: group.value[i],
                            logger: c.getLogger(group.value[i].loggerId),
                            onTap: () => _openEntryEditor(entry: group.value[i]),
                            onDuplicate: () async {
                              await c.duplicateEntry(group.value[i]);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Entry duplicated')),
                                );
                              }
                            },
                            onDelete: () => _deleteWithUndo(group.value[i]),
                            onTagTap: c.toggleTagFilter,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildTableTab(ThemeData theme, ColorScheme scheme, LoggerSchema? activeLogger) {
    final entries = c.filteredEntries;
    final fields = activeLogger?.fields ?? const <LogField>[];

    return ListView(
      padding: const EdgeInsets.only(bottom: 92),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  activeLogger != null
                      ? '${activeLogger.name} table'
                      : 'All entries table',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: entries.isEmpty
                    ? null
                    : () async {
                        final ok = await c.exportCsvToFile();
                        if (mounted && ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Exported ${entries.length} rows to CSV')),
                          );
                        }
                      },
                icon: const Icon(Icons.download, size: 16),
                label: const Text('CSV'),
              ),
            ],
          ),
        ),
        _buildFilterRow(theme, scheme, entries.length),
        if (entries.isEmpty)
          _EmptyState(
            hasFilters: c.hasActiveFilters,
            onNewEntry: () => _openEntryEditor(),
            onClearFilters: () {
              _searchCtrl.clear();
              c.clearFilters();
            },
          )
        else
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                sortColumnIndex: _tableSortIndex(activeLogger),
                sortAscending: c.tableSortAsc,
                headingRowColor: WidgetStatePropertyAll(scheme.surfaceContainerLow),
                horizontalMargin: 14,
                columnSpacing: 18,
                columns: [
                  DataColumn(
                    label: const Text('Date'),
                    onSort: (_, _) => c.sortTableBy('timestamp'),
                  ),
                  if (activeLogger == null)
                    DataColumn(
                      label: const Text('Logger'),
                      onSort: (_, _) => c.sortTableBy('logger'),
                    ),
                  DataColumn(
                    label: const Text('Summary'),
                    onSort: (_, _) => c.sortTableBy('title'),
                  ),
                  ...fields.map(
                    (f) => DataColumn(
                      label: Text(f.unit.isNotEmpty ? '${f.label} (${f.unit})' : f.label),
                      numeric: f.type == FieldType.number,
                      onSort: (_, _) => c.sortTableBy(f.id),
                    ),
                  ),
                  DataColumn(label: Text(activeLogger != null ? 'Custom' : 'Data')),
                  const DataColumn(label: Text('Tags')),
                ],
                rows: entries.map((e) {
                  final logger = c.getLogger(e.loggerId);
                  final extraText =
                      e.extra.entries.map((kv) => '${kv.key}=${kv.value}').join(', ');
                  final allData = [
                    for (final f in logger?.fields ?? const <LogField>[])
                      if (e.values[f.id] != null && e.values[f.id] != '')
                        '${f.label}: ${f.formatValue(e.values[f.id])}',
                    ...e.extra.entries.map((kv) => '${kv.key}=${kv.value}'),
                  ].join(' · ');

                  return DataRow(
                    onSelectChanged: (_) => _openEntryEditor(entry: e),
                    cells: [
                      DataCell(Text('${formatShortDate(e.timestamp)} ${formatTimeOfDay(e.timestamp)}')),
                      if (activeLogger == null)
                        DataCell(Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 4,
                              backgroundColor: LogbookTheme.loggerColor(context, logger?.colorIndex ?? 0),
                            ),
                            const SizedBox(width: 6),
                            Text(logger?.name ?? 'Log'),
                          ],
                        )),
                      DataCell(ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 180),
                        child: Text(
                          e.title.isNotEmpty ? e.title : (e.note.isNotEmpty ? e.note : '—'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      )),
                      ...fields.map((f) {
                        final raw = e.values[f.id];
                        final formatted = f.formatValue(raw);
                        return DataCell(Text(formatted.isEmpty ? '—' : formatted));
                      }),
                      DataCell(ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          (activeLogger != null ? extraText : allData).isEmpty
                              ? '—'
                              : (activeLogger != null ? extraText : allData),
                          overflow: TextOverflow.ellipsis,
                        ),
                      )),
                      DataCell(Text(e.tags.isEmpty ? '—' : e.tags.map((t) => '#$t').join(' '))),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
      ],
    );
  }

  int? _tableSortIndex(LoggerSchema? activeLogger) {
    final col = c.tableSortColumn;
    if (col == 'timestamp') return 0;
    if (activeLogger == null) {
      if (col == 'logger') return 1;
      if (col == 'title') return 2;
      return null;
    }
    if (col == 'title') return 1;
    final idx = activeLogger.fields.indexWhere((f) => f.id == col);
    return idx >= 0 ? idx + 2 : null;
  }

  Widget _buildInsightsTab(ThemeData theme, ColorScheme scheme) {
    final streak = c.computeStreak();
    final last7 = c.entriesLast7Days;
    final metrics = c.numericMetrics;
    final activeMetric = c.activeMetric;
    final loggerCounts = c.loggers
        .map((l) => MapEntry(l, c.countForLogger(l.id)))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxCount = loggerCounts.isEmpty
        ? 1
        : loggerCounts.map((e) => e.value).reduce((a, b) => a > b ? a : b).clamp(1, 1 << 30);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
      children: [
        // 2x2 Summary grid
        Row(
          children: [
            Expanded(child: _StatCard(label: 'Total Entries', value: '${c.entries.length}')),
            const SizedBox(width: 10),
            Expanded(child: _StatCard(label: 'Last 7 Days', value: '$last7')),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Current Streak',
                value: '$streak ${streak == 1 ? 'day' : 'days'}',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: _StatCard(label: 'Active Tags', value: '${c.topTags.length}')),
          ],
        ),
        const SizedBox(height: 14),
        // Numeric Field Trend Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Numeric Field Trends',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick any number or rating field to chart over time',
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                if (metrics.isNotEmpty && activeMetric != null) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: activeMetric.key,
                    isExpanded: true,
                    items: metrics
                        .map(
                          (m) => DropdownMenuItem(
                            value: m.key,
                            child: Text(
                              '${m.logger.name} — ${m.field.label}${m.field.unit.isNotEmpty ? ' (${m.field.unit})' : ''}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) c.setSelectedMetric(v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniStat(
                          label: 'Latest',
                          value: '${formatCompactNumber(activeMetric.latest)}${activeMetric.field.unit.isNotEmpty ? ' ${activeMetric.field.unit}' : ''}',
                        ),
                      ),
                      Expanded(
                        child: _MiniStat(
                          label: 'Avg',
                          value: formatCompactNumber(activeMetric.avg),
                        ),
                      ),
                      Expanded(
                        child: _MiniStat(
                          label: 'Total',
                          value: formatCompactNumber(activeMetric.sum),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  MetricTrendChart(
                    points: activeMetric.points,
                    color: LogbookTheme.loggerColor(context, activeMetric.logger.colorIndex),
                    unit: activeMetric.field.unit,
                  ),
                ] else ...[
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      'Log a number or rating field to see trends here.',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Heatmap Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Logging Activity',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Text(
                      'Last 12 weeks',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ActivityHeatmap(
                  dailyCounts: c.dailyCounts,
                  activeColor: scheme.primary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Breakdown by Logger
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Entries by Logger',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                ...loggerCounts.map((pair) {
                  final l = pair.key;
                  final count = pair.value;
                  final color = LogbookTheme.loggerColor(context, l.colorIndex);
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      c.setActiveLogger(l.id);
                      setState(() => _tabIndex = 0);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l.name,
                                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                                ),
                              ),
                              Text(
                                '$count',
                                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: count / maxCount,
                              minHeight: 7,
                              backgroundColor: scheme.surfaceContainerHigh,
                              valueColor: AlwaysStoppedAnimation(color),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LoggerChipBar extends StatelessWidget {
  const _LoggerChipBar({required this.controller});

  final LogbookController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text('All (${controller.entries.length})'),
              selected: controller.activeLoggerId == null,
              onSelected: (_) => controller.setActiveLogger(null),
            ),
          ),
          ...controller.loggers.map((l) {
            final selected = controller.activeLoggerId == l.id;
            final color = LogbookTheme.loggerColor(context, l.colorIndex);
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                avatar: CircleAvatar(radius: 4.5, backgroundColor: color),
                label: Text('${l.name} (${controller.countForLogger(l.id)})'),
                selected: selected,
                onSelected: (_) => controller.setActiveLogger(l.id),
              ),
            );
          }),
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: const Text('New'),
            onPressed: () => LoggerEditorSheet.show(context, controller: controller),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.logger,
    required this.onTap,
    required this.onDuplicate,
    required this.onDelete,
    required this.onTagTap,
  });

  final LogEntry entry;
  final LoggerSchema? logger;
  final VoidCallback onTap;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final ValueChanged<String> onTagTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = LogbookTheme.loggerColor(context, logger?.colorIndex ?? 0);

    final pills = <Widget>[];
    for (final f in logger?.fields ?? const <LogField>[]) {
      final raw = entry.values[f.id];
      if (raw == null || raw == '') continue;
      final formatted = f.formatValue(raw);
      pills.add(_DataPill(label: '${f.label}:', value: formatted));
    }
    entry.extra.forEach((k, v) {
      pills.add(_DataPill(label: '$k=', value: v, isCustom: true));
    });

    final title = entry.title.isNotEmpty
        ? entry.title
        : (pills.isEmpty && entry.note.isNotEmpty ? entry.note : '');
    final showNote = entry.note.isNotEmpty && (entry.title.isNotEmpty || pills.isNotEmpty);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(radius: 3, backgroundColor: color),
                            const SizedBox(width: 5),
                            Text(
                              logger?.name ?? 'Log',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatTimeOfDay(entry.timestamp),
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                  if (title.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (pills.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: pills),
                  ],
                  if (showNote) ...[
                    const SizedBox(height: 6),
                    Text(
                      entry.note,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (entry.tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: entry.tags
                          .map(
                            (t) => GestureDetector(
                              onTap: () => onTagTap(t),
                              child: Text(
                                '#$t',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_horiz, size: 18, color: scheme.onSurfaceVariant),
              onSelected: (action) {
                if (action == 'edit') onTap();
                if (action == 'dup') onDuplicate();
                if (action == 'del') onDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'dup', child: Text('Duplicate')),
                PopupMenuItem(value: 'del', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DataPill extends StatelessWidget {
  const _DataPill({
    required this.label,
    required this.value,
    this.isCustom = false,
  });

  final String label;
  final String value;
  final bool isCustom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isCustom ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: isCustom ? scheme.outline.withValues(alpha: 0.4) : scheme.outlineVariant,
        ),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                fontFamily: isCustom ? 'monospace' : null,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasFilters,
    required this.onNewEntry,
    required this.onClearFilters,
  });

  final bool hasFilters;
  final VoidCallback onNewEntry;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 40,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            hasFilters ? 'No matching entries' : 'Nothing logged yet',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            hasFilters
                ? 'Try clearing your search or date filter.'
                : 'Use the quick bar above or tap + Log to add your first entry.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(onPressed: onNewEntry, child: const Text('+ New Entry')),
              if (hasFilters)
                OutlinedButton(onPressed: onClearFilters, child: const Text('Reset Filters')),
            ],
          ),
        ],
      ),
    );
  }
}
