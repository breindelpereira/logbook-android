import 'package:material_ui/material_ui.dart';
import '../models/log_models.dart';
import '../state/logbook_controller.dart';
import '../theme/logbook_theme.dart';

class EntryEditorSheet extends StatefulWidget {
  const EntryEditorSheet({
    super.key,
    required this.controller,
    this.existingEntry,
    this.initialLoggerId,
  });

  final LogbookController controller;
  final LogEntry? existingEntry;
  final String? initialLoggerId;

  static Future<bool> show(
    BuildContext context, {
    required LogbookController controller,
    LogEntry? existingEntry,
    String? initialLoggerId,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EntryEditorSheet(
        controller: controller,
        existingEntry: existingEntry,
        initialLoggerId: initialLoggerId,
      ),
    );
    return saved ?? false;
  }

  @override
  State<EntryEditorSheet> createState() => _EntryEditorSheetState();
}

class _ExtraRow {
  _ExtraRow({String key = '', String value = ''})
      : keyCtrl = TextEditingController(text: key),
        valCtrl = TextEditingController(text: value);

  final TextEditingController keyCtrl;
  final TextEditingController valCtrl;

  void dispose() {
    keyCtrl.dispose();
    valCtrl.dispose();
  }
}

class _EntryEditorSheetState extends State<EntryEditorSheet> {
  late String _loggerId;
  late DateTime _timestamp;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _tagsCtrl;
  late Map<String, dynamic> _values;
  final Map<String, TextEditingController> _fieldCtrls = {};
  final List<_ExtraRow> _extraRows = [];

  @override
  void initState() {
    super.initState();
    final e = widget.existingEntry;
    _loggerId = e?.loggerId ??
        widget.initialLoggerId ??
        widget.controller.activeOrDefaultLogger.id;
    _timestamp = e?.timestamp ?? DateTime.now();
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _tagsCtrl = TextEditingController(text: e?.tags.join(', ') ?? '');
    _values = Map<String, dynamic>.from(e?.values ?? {});
    if (e != null) {
      e.extra.forEach((k, v) => _extraRows.add(_ExtraRow(key: k, value: v)));
    }
    _syncFieldControllers();
  }

  void _syncFieldControllers() {
    final logger = widget.controller.getLogger(_loggerId);
    for (final f in logger?.fields ?? const <LogField>[]) {
      if (f.type == FieldType.text ||
          f.type == FieldType.number ||
          f.type == FieldType.url ||
          f.type == FieldType.textarea) {
        _fieldCtrls.putIfAbsent(
          f.id,
          () => TextEditingController(text: '${_values[f.id] ?? ''}'),
        );
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    _tagsCtrl.dispose();
    for (final c in _fieldCtrls.values) {
      c.dispose();
    }
    for (final r in _extraRows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _timestamp,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_timestamp),
    );
    if (!mounted) return;
    setState(() {
      _timestamp = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime?.hour ?? _timestamp.hour,
        pickedTime?.minute ?? _timestamp.minute,
      );
    });
  }

  Future<void> _save() async {
    final logger = widget.controller.getLogger(_loggerId);
    final finalValues = <String, dynamic>{};
    for (final f in logger?.fields ?? const <LogField>[]) {
      switch (f.type) {
        case FieldType.text:
        case FieldType.url:
        case FieldType.textarea:
          final txt = (_fieldCtrls[f.id]?.text ?? '').trim();
          if (txt.isNotEmpty) finalValues[f.id] = txt;
          break;
        case FieldType.number:
          final txt = (_fieldCtrls[f.id]?.text ?? '').trim();
          if (txt.isNotEmpty) {
            final num? parsed = num.tryParse(txt);
            finalValues[f.id] = parsed ?? txt;
          }
          break;
        case FieldType.boolean:
          if (_values.containsKey(f.id)) {
            finalValues[f.id] = _values[f.id] == true;
          }
          break;
        case FieldType.rating:
          final r = _values[f.id];
          if (r is num && r > 0) finalValues[f.id] = r.round();
          break;
        case FieldType.select:
          final s = '${_values[f.id] ?? ''}'.trim();
          if (s.isNotEmpty) finalValues[f.id] = s;
          break;
      }
    }

    final extra = <String, String>{};
    for (final row in _extraRows) {
      final k = row.keyCtrl.text.trim();
      final v = row.valCtrl.text.trim();
      if (k.isNotEmpty) extra[k] = v;
    }

    final tags = _tagsCtrl.text
        .split(RegExp(r'[,\s]+'))
        .map(sanitizeTag)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();

    final isNew = widget.existingEntry == null;
    final entry = LogEntry(
      id: widget.existingEntry?.id ?? makeId('ent'),
      loggerId: _loggerId,
      timestamp: _timestamp,
      title: _titleCtrl.text.trim(),
      values: finalValues,
      extra: extra,
      note: _noteCtrl.text.trim(),
      tags: tags,
    );

    await widget.controller.saveEntry(entry, isNew: isNew);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final existing = widget.existingEntry;
    if (existing == null) return;
    await widget.controller.deleteEntry(existing.id);
    if (mounted) {
      Navigator.of(context).pop(false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Entry deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: widget.controller.undoLastDelete,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final logger = widget.controller.getLogger(_loggerId);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.5,
        maxChildSize: 0.96,
        builder: (context, scrollCtrl) {
          return Column(
            children: [
              // Handle & Header
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
                child: Row(
                  children: [
                    Text(
                      widget.existingEntry == null ? 'New Entry' : 'Edit Entry',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    if (widget.existingEntry != null)
                      IconButton(
                        tooltip: 'Delete entry',
                        onPressed: _delete,
                        icon: Icon(Icons.delete_outline, color: scheme.error),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Form Body
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'LOGGER',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: widget.controller.loggers.map((l) {
                          final selected = l.id == _loggerId;
                          final color = LogbookTheme.loggerColor(context, l.colorIndex);
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              selected: selected,
                              avatar: CircleAvatar(radius: 5, backgroundColor: color),
                              label: Text(l.name),
                              onSelected: (_) {
                                setState(() {
                                  _loggerId = l.id;
                                  _syncFieldControllers();
                                });
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Date/Time picker tile
                    InkWell(
                      onTap: _pickDateTime,
                      borderRadius: BorderRadius.circular(10),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date & Time',
                          prefixIcon: Icon(Icons.schedule, size: 18),
                        ),
                        child: Text(
                          '${formatFullDate(_timestamp)} · ${formatTimeOfDay(_timestamp)}',
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _titleCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Title / Summary (optional)',
                        hintText: 'Short label for this entry',
                      ),
                    ),
                    if (logger != null && logger.fields.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'FIELDS',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...logger.fields.map((f) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildFieldInput(f, scheme),
                          )),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'CUSTOM KEY / VALUE DATA',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            letterSpacing: 0.8,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() => _extraRows.add(_ExtraRow())),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add field'),
                        ),
                      ],
                    ),
                    if (_extraRows.isEmpty)
                      Text(
                        'Attach any one-off data (e.g. serial_no = A492, place = Station).',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ..._extraRows.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final row = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: row.keyCtrl,
                                decoration: const InputDecoration(hintText: 'Key'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: row.valCtrl,
                                decoration: const InputDecoration(hintText: 'Value'),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _extraRows.removeAt(idx).dispose();
                                });
                              },
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _noteCtrl,
                      minLines: 2,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        hintText: 'Extra details, context, raw snippet…',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _tagsCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tags',
                        hintText: 'Comma or space separated (e.g. morning, focus)',
                        prefixIcon: Icon(Icons.tag, size: 18),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
              const Divider(height: 1),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Save Entry'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFieldInput(LogField f, ColorScheme scheme) {
    final unitLabel = f.unit.isNotEmpty ? '${f.label} (${f.unit})' : f.label;
    switch (f.type) {
      case FieldType.number:
        return TextField(
          controller: _fieldCtrls[f.id],
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: unitLabel,
            hintText: f.unit.isNotEmpty ? '0 ${f.unit}' : '0',
          ),
        );
      case FieldType.url:
        return TextField(
          controller: _fieldCtrls[f.id],
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: f.label,
            hintText: 'https://…',
            prefixIcon: const Icon(Icons.link, size: 18),
          ),
        );
      case FieldType.textarea:
        return TextField(
          controller: _fieldCtrls[f.id],
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: f.label,
            alignLabelWithHint: true,
          ),
        );
      case FieldType.boolean:
        final val = _values[f.id] == true;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outlineVariant),
            color: scheme.surfaceContainerLowest,
          ),
          child: SwitchListTile(
            dense: true,
            title: Text(f.label, style: const TextStyle(fontSize: 14)),
            value: val,
            onChanged: (next) => setState(() => _values[f.id] = next),
          ),
        );
      case FieldType.select:
        final current = '${_values[f.id] ?? ''}';
        final options = f.options.contains(current) || current.isEmpty
            ? f.options
            : [current, ...f.options];
        return DropdownButtonFormField<String>(
          initialValue: current.isEmpty ? null : current,
          decoration: InputDecoration(labelText: f.label),
          items: [
            const DropdownMenuItem(value: '', child: Text('None')),
            ...options.map((o) => DropdownMenuItem(value: o, child: Text(o))),
          ],
          onChanged: (v) => setState(() {
            if (v == null || v.isEmpty) {
              _values.remove(f.id);
            } else {
              _values[f.id] = v;
            }
          }),
        );
      case FieldType.rating:
        final current = (_values[f.id] is num) ? (_values[f.id] as num).round() : 0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              f.label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 6),
            Row(
              children: List.generate(5, (i) {
                final score = i + 1;
                final selected = score <= current;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() {
                      _values[f.id] = (current == score) ? 0 : score;
                    }),
                    child: Container(
                      width: 42,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: selected ? scheme.primary : scheme.surfaceContainerLowest,
                        border: Border.all(
                          color: selected ? scheme.primary : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        '$score',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        );
      case FieldType.text:
        return TextField(
          controller: _fieldCtrls[f.id],
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: f.label),
        );
    }
  }
}
