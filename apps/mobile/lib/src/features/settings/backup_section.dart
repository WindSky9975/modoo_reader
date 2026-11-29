import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_l10n/modoo_l10n.dart';

import '../../providers/app_providers.dart';
import 'backup_service.dart';

/// Export and restore rows of the settings page.
///
/// The data section lives apart from [SettingsPage] because both rows are
/// stateful (busy flag, snackbars) while the rest of the page is not.
final class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

final class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        ListTile(
          leading: const Icon(Icons.save_alt_outlined),
          title: Text(context.l10n.backupExport),
          subtitle: Text(context.l10n.backupExportHint),
          enabled: !_busy,
          onTap: _export,
        ),
        ListTile(
          leading: const Icon(Icons.settings_backup_restore_outlined),
          title: Text(context.l10n.backupRestore),
          subtitle: Text(context.l10n.backupRestoreHint),
          enabled: !_busy,
          onTap: _restore,
        ),
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }

  Future<void> _export() async {
    final String? directory = await FilePicker.getDirectoryPath();
    if (directory == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final BackupInfo info = await ref.read(backupServiceProvider).export(Directory(directory));
      if (!mounted) return;
      _show(context.l10n.backupExported(info.bookCount, info.directory.path), isError: false);
    } on Object catch (error) {
      if (!mounted) return;
      _show(context.l10n.backupFailed(error.toString()), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final FilePickerResult? picked = await FilePicker.pickFiles(
      type: FileType.any,
      withData: false,
    );
    final String? path = picked?.paths.whereType<String>().firstOrNull;
    if (path == null || !mounted) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(context.l10n.restoreConfirmTitle),
        content: Text(context.l10n.restoreConfirmMessage),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.l10n.restoreBook),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).restore(File(path));
      if (!mounted) return;
      _show(context.l10n.restoreDone, isError: false);
    } on FormatException {
      if (!mounted) return;
      _show(context.l10n.backupFailed(context.l10n.backupNotSqlite), isError: true);
    } on Object catch (error) {
      if (!mounted) return;
      _show(context.l10n.backupFailed(error.toString()), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _show(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }
}
