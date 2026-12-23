import 'package:material_ui/material_ui.dart';
import '../models/log_models.dart';
import '../state/logbook_controller.dart';
import '../theme/logbook_theme.dart';

class LoggerEditorSheet extends StatefulWidget {
  const LoggerEditorSheet({
    super.key,
    required this.controller,
    this.existingLogger,
  });

  final LogbookController controller;
  final LoggerSchema? existingLogger;

  static Future<void> show(
    BuildContext context, {
    required LogbookController controller,
    LoggerSchema? existingLogger,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => LoggerEditorSheet(
        controller: controller,
        existingLogger: existingLogger,
      ),
    );
  }

  @override
  State<LoggerEditorSheet> createState() => _LoggerEditorSheetState();
}

class _DraftField {
  _DraftField({
    required this.id,
    required String label,
    required this.type,
    String unit = '',
    List<String> options = const [],
  })  : labelCtrl = TextEditingController(text: label),
        unitCtrl = TextEditingController(text: unit),
        optionsCtrl = TextEditingController(text: options.join(', '));

  final String id;
  final TextEditingController labelCtrl;
  FieldType type;
  final TextEditingController unitCtrl;
  final TextEditingController optionsCtrl;

  void dispose() {
    labelCtrl.dispose();
    unitCtrl.dispose();
    optionsCtrl.dispose();
  }
}

class _LoggerEditorSheetState extends State<LoggerEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late int _colorIndex;
  final List<_DraftField> _fields = [];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingLogger;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    _colorIndex = existing?.colorIndex ??
        (widget.controller.loggers.length % LogbookTheme.loggerPalette.length);
    if (existing != null) {
      for (final f in existing.fields) {
        _fields.add(_DraftField(
          id: f.id,
          label: f.label,
          type: f.type,
          unit: f.unit,
          options: f.options,
        ));
      }
    } else {
      _fields.add(_DraftField(id: makeId('fld'), label: 'Value', type: FieldType.text));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a logger name')),
      );
      return;
    }

    final builtFields = <LogField>[];
    for (final f in _fields) {
      final label = f.labelCtrl.text.trim();
      if (label.isEmpty) continue;
      builtFields.add(LogField(
        id: f.id,
        label: label,
        type: f.type,
        unit: f.type == FieldType.number ? f.unitCtrl.text.trim() : '',
        options: f.type == FieldType.select
            ? f.optionsCtrl.text
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList()
            : const [],
      ));
    }

    final isNew = widget.existingLogger == null;
    final schema = LoggerSchema(
      id: widget.existingLogger?.id ?? makeId('log'),
      name: name,
      description: _descCtrl.text.trim(),
      colorIndex: _colorIndex,
      fields: builtFields,
      isDefault: widget.existingLogger?.isDefault ?? false,
    );
    await widget.controller.saveLogger(schema, isNew: isNew);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existingLogger;
    if (existing == null || widget.controller.loggers.length <= 1) return;
    final count = widget.controller.countForLogger(existing.id);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${existing.name}"?'),
        content: Text(
          count > 0
              ? 'This will permanently delete this logger and its $count entries.'
              : 'This logger will be removed.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.deleteLogger(existing.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.86,
        minChildSize: 0.5,
        maxChildSize: 0.96,
        builder: (context, scrollCtrl) {
          return Column(
            children: [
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
                      widget.existingLogger == null ? 'New Logger' : 'Edit Logger Schema',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    if (widget.existingLogger != null &&
                        widget.controller.loggers.length > 1)
                      IconButton(
                        tooltip: 'Delete logger',
                        onPressed: _confirmDelete,
                        icon: Icon(Icons.delete_outline, color: scheme.error),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(16),
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Logger name',
                        hintText: 'e.g. Blood Pressure, Coffee, Car Mileage',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _descCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                        hintText: 'What do you track here?',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'COLOR',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(LogbookTheme.loggerPalette.length, (idx) {
                        final color = LogbookTheme.loggerColor(context, idx);
                        final selected = _colorIndex == idx;
                        return Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => setState(() => _colorIndex = idx),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color,
                                border: selected
                                    ? Border.all(color: scheme.onSurface, width: 2.5)
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                                  : null,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'SCHEMA FIELDS',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            letterSpacing: 0.8,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _fields.add(_DraftField(
                                id: makeId('fld'),
                                label: '',
                                type: FieldType.text,
                              ));
                            });
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add field'),
                        ),
                      ],
                    ),
                    if (_fields.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Text(
                          'Freeform logger — entries can still carry notes, tags, and custom key/value pairs.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ..._fields.asMap().entries.map((item) {
                      final idx = item.key;
                      final f = item.value;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: f.labelCtrl,
                                      decoration: const InputDecoration(
                                        hintText: 'Field label (e.g. Amount)',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    tooltip: 'Move up',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: idx == 0
                                        ? null
                                        : () {
                                            setState(() {
                                              final moved = _fields.removeAt(idx);
                                              _fields.insert(idx - 1, moved);
                                            });
                                          },
                                    icon: const Icon(Icons.arrow_upward, size: 18),
                                  ),
                                  IconButton(
                                    tooltip: 'Move down',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: idx == _fields.length - 1
                                        ? null
                                        : () {
                                            setState(() {
                                              final moved = _fields.removeAt(idx);
                                              _fields.insert(idx + 1, moved);
                                            });
                                          },
                                    icon: const Icon(Icons.arrow_downward, size: 18),
                                  ),
                                  IconButton(
                                    tooltip: 'Remove field',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      setState(() {
                                        _fields.removeAt(idx).dispose();
                                      });
                                    },
                                    icon: Icon(Icons.close, size: 18, color: scheme.error),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<FieldType>(
                                initialValue: f.type,
                                decoration: const InputDecoration(labelText: 'Type'),
                                items: FieldType.values
                                    .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                                    .toList(),
                                onChanged: (next) {
                                  if (next != null) setState(() => f.type = next);
                                },
                              ),
                              if (f.type == FieldType.number) ...[
                                const SizedBox(height: 8),
                                TextField(
                                  controller: f.unitCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Unit (optional)',
                                    hintText: 'e.g. kg, ml, hrs, ₹',
                                  ),
                                ),
                              ],
                              if (f.type == FieldType.select) ...[
                                const SizedBox(height: 8),
                                TextField(
                                  controller: f.optionsCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Options (comma-separated)',
                                    hintText: 'e.g. Low, Medium, High',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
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
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Save Logger'),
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
}
