import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:modoo_domain/modoo_domain.dart';
import 'package:modoo_l10n/modoo_l10n.dart';
import 'package:modoo_ui/modoo_ui.dart';

import '../../providers/app_providers.dart';

/// Where soft-deleted books wait.
///
/// Deleting from the shelf only sets `deletedAt` (ADR: progress, bookmarks and
/// notes point at the book row), so this screen is the only place that can
/// destroy data for real — hence the two separate destructive actions.
class TrashPage extends ConsumerWidget {
  const TrashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Book>> trash = ref.watch(deletedBooksProvider);
    final List<Book> books = trash.value ?? const <Book>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.trashTitle),
        actions: <Widget>[
          if (books.isNotEmpty)
            TextButton(
              onPressed: () => _emptyTrash(context, ref, books),
              child: Text(context.l10n.emptyTrash),
            ),
        ],
      ),
      body: trash.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => ModooEmptyState(
          title: context.l10n.errorGeneric,
          message: '$error',
          icon: Icons.error_outline,
          action: FilledButton(
            onPressed: () => ref.invalidate(deletedBooksProvider),
            child: Text(context.l10n.retry),
          ),
        ),
        data: (List<Book> books) {
          if (books.isEmpty) {
            return ModooEmptyState(
              title: context.l10n.trashEmpty,
              message: context.l10n.trashHint,
              icon: Icons.delete_outline,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            itemCount: books.length,
            separatorBuilder: (BuildContext context, int index) => const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) {
              final Book book = books[index];
              return ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  '${book.formatId.toUpperCase()} · '
                  '${context.l10n.chaptersCount(book.chapterCount)}',
                ),
                trailing: PopupMenuButton<_TrashAction>(
                  onSelected: (_TrashAction action) => switch (action) {
                    _TrashAction.restore => _restore(context, ref, book),
                    _TrashAction.purge => _purge(context, ref, book),
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<_TrashAction>>[
                    PopupMenuItem<_TrashAction>(
                      value: _TrashAction.restore,
                      child: ListTile(
                        leading: const Icon(Icons.restore),
                        title: Text(context.l10n.restoreBook),
                      ),
                    ),
                    PopupMenuItem<_TrashAction>(
                      value: _TrashAction.purge,
                      child: ListTile(
                        leading: const Icon(Icons.delete_forever),
                        title: Text(context.l10n.deleteForever),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _restore(BuildContext context, WidgetRef ref, Book book) async {
    await ref.read(bookRepositoryProvider).restore(book.id);
    if (!context.mounted) return;
    _snack(context, context.l10n.bookRestored);
  }

  Future<void> _purge(BuildContext context, WidgetRef ref, Book book) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: Text(context.l10n.purgeBookTitle),
            content: Text(context.l10n.purgeBookMessage(book.title)),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(context.l10n.deleteForever),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    await ref.read(bookRepositoryProvider).purge(book.id);
    await _deleteFile(book);
  }

  Future<void> _emptyTrash(BuildContext context, WidgetRef ref, List<Book> books) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: Text(context.l10n.emptyTrash),
            content: Text(context.l10n.emptyTrashMessage),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(context.l10n.emptyTrash),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    final BookRepository repository = ref.read(bookRepositoryProvider);
    for (final Book book in books) {
      await repository.purge(book.id);
      await _deleteFile(book);
    }
  }

  /// The library copy of a purged book has no owner left, so drop it too.
  ///
  /// A missing or unreadable file is not worth surfacing: the row is already
  /// gone and the user asked for the book to disappear.
  static Future<void> _deleteFile(Book book) async {
    try {
      final File file = File(book.filePath);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Ignored on purpose; see above.
    }
  }

  static void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

enum _TrashAction { restore, purge }
