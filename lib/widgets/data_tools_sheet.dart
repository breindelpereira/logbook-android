import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../state/logbook_controller.dart';

class DataToolsSheet extends StatelessWidget {
  const DataToolsSheet({super.key, required this.controller});

  final LogbookController controller;

  static Future<void> show(BuildContext context, LogbookController controller) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => DataToolsSheet(controller: controller),
    );
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _showPasteImportDialog(BuildContext context, {required bool replace}) async {
    final textCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(replace ? 'Replace from JSON' : 'Merge from JSON'),
        content: TextField(
          controller: textCtrl,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            hintText: 'Paste Logbook JSON backup here…',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
        ],
      ),
    );
    final raw = textCtrl.text;
    textCtrl.dispose();
    if (ok == true && raw.trim().isNotEmpty && context.mounted) {
      try {
        final count = await controller.importJsonString(raw, replace: replace);
        if (context.mounted) {
          Navigator.pop(context);
          _toast(context, 'Imported $count entries');
        }
      } catch (e) {
        if (context.mounted) _toast(context, 'Invalid JSON: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bytes = controller.storageBytes;
    final sizeLabel = bytes < 1024 ? '$bytes B' : '${(bytes / 1024).toStringAsFixed(1)} KB';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Data & Settings',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                '$sizeLabel stored on device',
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'APPEARANCE',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('Auto'), icon: Icon(Icons.brightness_auto, size: 16)),
              ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined, size: 16)),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined, size: 16)),
            ],
            selected: {controller.themeMode},
            onSelectionChanged: (s) => controller.setThemeMode(s.first),
          ),
          const SizedBox(height: 20),
          Text(
            'EXPORT',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () async {
                  final ok = await controller.exportJsonToFile();
                  if (context.mounted && ok) {
                    Navigator.pop(context);
                    _toast(context, 'Saved JSON backup');
                  }
                },
                icon: const Icon(Icons.save_alt, size: 18),
                label: const Text('Save JSON'),
              ),
              FilledButton.tonalIcon(
                onPressed: () async {
                  final ok = await controller.exportCsvToFile();
                  if (context.mounted && ok) {
                    Navigator.pop(context);
                    _toast(context, 'Saved CSV export');
                  }
                },
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('Save CSV'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await controller.shareJson();
                },
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Share JSON'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await controller.shareCsv();
                },
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Share CSV'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: controller.buildJsonExport()));
                  if (context.mounted) {
                    Navigator.pop(context);
                    _toast(context, 'Copied JSON backup to clipboard');
                  }
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy JSON'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'IMPORT BACKUP',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () async {
                  try {
                    final count = await controller.importJsonFromPicker(replace: false);
                    if (context.mounted && count != null) {
                      Navigator.pop(context);
                      _toast(context, 'Merged $count entries');
                    }
                  } catch (e) {
                    if (context.mounted) _toast(context, 'Import failed: $e');
                  }
                },
                icon: const Icon(Icons.folder_open, size: 18),
                label: const Text('Open JSON (Merge)'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showPasteImportDialog(context, replace: false),
                icon: const Icon(Icons.paste, size: 16),
                label: const Text('Paste JSON'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'RESET WORKSPACE',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await controller.restoreSampleData();
                    if (context.mounted) {
                      Navigator.pop(context);
                      _toast(context, 'Sample data restored');
                    }
                  },
                  child: const Text('Restore Samples'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear all data?'),
                        content: const Text(
                          'This removes all entries and custom loggers, leaving only a blank General logger.',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.error,
                              foregroundColor: scheme.onError,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Clear All'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await controller.clearAllData();
                      if (context.mounted) {
                        Navigator.pop(context);
                        _toast(context, 'Workspace cleared');
                      }
                    }
                  },
                  child: const Text('Clear All'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'All logs are stored privately in local app storage on this Android device.',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
