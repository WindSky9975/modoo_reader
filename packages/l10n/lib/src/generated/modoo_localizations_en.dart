// GENERATED CODE - DO NOT MODIFY BY HAND. Run: melos run gen:l10n

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'modoo_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class ModooLocalizationsEn extends ModooLocalizations {
  ModooLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Modoo';

  @override
  String get bookshelfTitle => 'Shelf';

  @override
  String get bookshelfEmptyTitle => 'No books yet';

  @override
  String get bookshelfEmptyMessage => 'Import a TXT or EPUB file to start reading.';

  @override
  String get importBook => 'Import book';

  @override
  String get importInProgress => 'Importing…';

  @override
  String importSucceeded(String title, int count) {
    return 'Imported \"$title\" with $count chapters';
  }

  @override
  String get importUnsupportedFormat => 'This file format is not supported yet.';

  @override
  String get importParseFailed => 'The file could not be parsed; it may be damaged.';

  @override
  String get importStorageFailed => 'Could not save the file. Check the free space.';

  @override
  String get importFailedGeneric => 'Import failed. Please try again.';

  @override
  String chaptersCount(int count) {
    return '$count chapters';
  }

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get deleteBookTitle => 'Remove this book?';

  @override
  String deleteBookMessage(String title) {
    return '\"$title\" will be removed from the shelf. The file stays on disk.';
  }

  @override
  String get tocTitle => 'Contents';

  @override
  String get trashTitle => 'Trash';

  @override
  String get trashEmpty => 'The trash is empty';

  @override
  String get trashHint => 'Books removed from the shelf wait here until you empty the trash.';

  @override
  String get restoreBook => 'Restore';

  @override
  String get deleteForever => 'Delete forever';

  @override
  String get emptyTrash => 'Empty trash';

  @override
  String get emptyTrashMessage =>
      'Every book in the trash is deleted for good, together with its progress, bookmarks and notes.';

  @override
  String get purgeBookTitle => 'Delete this book for good?';

  @override
  String purgeBookMessage(String title) {
    return '\"$title\" and its progress, bookmarks and notes will be gone.';
  }

  @override
  String get bookRestored => 'Restored';

  @override
  String get booksMovedToTrash => 'Moved to the trash';

  @override
  String selectionCount(int count) {
    return '$count selected';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get moveToTrash => 'Move to trash';

  @override
  String get readerSettings => 'Typography';

  @override
  String get readerFontSize => 'Font size';

  @override
  String get readerLineHeight => 'Line height';

  @override
  String get readerParagraphSpacing => 'Paragraph spacing';

  @override
  String get readerMargin => 'Margins';

  @override
  String get readerFont => 'Font';

  @override
  String get readerFontSystem => 'Default';

  @override
  String get readerFontSerif => 'Serif';

  @override
  String get readerFontMono => 'Mono';

  @override
  String get readerTextAlign => 'Alignment';

  @override
  String get readerAlignStart => 'Left';

  @override
  String get readerAlignJustify => 'Justified';

  @override
  String get readerPunctuationSqueeze => 'Punctuation squeeze';

  @override
  String get readerPunctuationSqueezeHint =>
      'Squeeze full-width ，。、；： to half width for tighter lines';

  @override
  String get readerPageTurn => 'Page turn';

  @override
  String get pageTurnSlide => 'Horizontal';

  @override
  String get pageTurnVertical => 'Vertical';

  @override
  String get pageTurnHorizontal => 'Horizontal';

  @override
  String get listen => 'Listen';

  @override
  String get listenComingSoon => 'Text to speech arrives with the plugin SDK (M4)';

  @override
  String get listenWaiting => 'Getting ready…';

  @override
  String get listenLoadingNext => 'Loading next chapter…';

  @override
  String listenFailed(String message) {
    return 'Reading failed: $message';
  }

  @override
  String get listenPlay => 'Play';

  @override
  String get listenPause => 'Pause';

  @override
  String get listenStop => 'Stop';

  @override
  String get listenRate => 'Rate';

  @override
  String get listenSleep => 'Sleep timer';

  @override
  String listenSleepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get listenSleepArmed => 'Timer on';

  @override
  String get listenSleepOff => 'Cancel timer';

  @override
  String get pageTurnNone => 'None';

  @override
  String get pageTurnCover => 'Cover';

  @override
  String get previousChapter => 'Previous';

  @override
  String get nextChapter => 'Next';

  @override
  String get endOfChapter => 'End of the book';

  @override
  String get bookmarksTitle => 'Bookmarks';

  @override
  String get addBookmark => 'Bookmark this page';

  @override
  String get bookmarkAdded => 'Bookmark added';

  @override
  String get bookmarkDeleted => 'Bookmark deleted';

  @override
  String get bookmarkNoteHint => 'Note (optional)';

  @override
  String get noBookmarks => 'No bookmarks yet';

  @override
  String get save => 'Save';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchHint => 'Search this book';

  @override
  String get searchNoResults => 'No matches';

  @override
  String searchResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get backupSection => 'Data';

  @override
  String get backupExport => 'Export backup';

  @override
  String get backupExportHint =>
      'Copy the library, progress, bookmarks, notes and settings into a folder';

  @override
  String get backupRestore => 'Restore from backup';

  @override
  String get backupRestoreHint => 'Pick a modoo_reader.sqlite exported earlier';

  @override
  String backupExported(int books, String path) {
    return 'Exported $books books to\n$path';
  }

  @override
  String backupFailed(String reason) {
    return 'Backup failed: $reason';
  }

  @override
  String get backupNotSqlite => 'That file is not a SQLite database';

  @override
  String get restoreConfirmTitle => 'Replace the library with this backup?';

  @override
  String get restoreConfirmMessage =>
      'The current library is replaced; the old file is kept as a .before-restore copy. Reopen the app afterwards.';

  @override
  String get restoreDone => 'Restored — reopen the app';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get themeSystem => 'Follow system';

  @override
  String get themePaper => 'Paper';

  @override
  String get themeSepia => 'Sepia';

  @override
  String get themeNight => 'Night';

  @override
  String get themeAmoled => 'Black';

  @override
  String get retry => 'Retry';

  @override
  String get readerEmptyChapter => 'This chapter has no text, it may only contain images.';

  @override
  String get annotationsTitle => 'Notes';

  @override
  String get exportNotes => 'Export Markdown';

  @override
  String notesExported(String path) {
    return 'Saved to $path';
  }

  @override
  String get annotationsThisPage => 'Notes on this page';

  @override
  String get annotationHint => 'Write down your thoughts';

  @override
  String get annotationSaved => 'Note saved';

  @override
  String get annotationDeleted => 'Note deleted';

  @override
  String get noAnnotations => 'No notes yet';

  @override
  String get editAnnotation => 'Edit note';

  @override
  String get highlightParagraph => 'Highlight';

  @override
  String paragraphNumber(int index) {
    return 'Paragraph $index';
  }

  @override
  String get statsTitle => 'Reading stats';

  @override
  String get statsToday => 'Today';

  @override
  String get statsWeek => 'Last 7 days';

  @override
  String get statsTotal => 'All time';

  @override
  String get statsStreak => 'Streak';

  @override
  String get statsCharacters => 'Characters';

  @override
  String statsMinutes(int count) {
    return '$count min';
  }

  @override
  String statsHours(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String statsStreakDays(int days) {
    return '$days days';
  }

  @override
  String statsCharactersCount(int count) {
    return '$count chars';
  }

  @override
  String get statsEmpty => 'No reading yet. Read for a while and it shows up here.';

  @override
  String get statsLastDays => 'Last 7 days';

  @override
  String get previousPage => 'Previous page';

  @override
  String get nextPage => 'Next page';

  @override
  String readerPageLabel(String chapter, int page, int total) {
    return '$chapter, page $page of $total';
  }

  @override
  String get readerGestureHint =>
      'Double tap for controls; previous and next page are in the actions menu';

  @override
  String get moreActions => 'More';

  @override
  String get errorGeneric => 'Something went wrong';

  @override
  String get syncSection => 'Sync';

  @override
  String get syncHint =>
      'Progress is uploaded to your own WebDAV server. Book files never leave the device.';

  @override
  String get syncServer => 'Server URL';

  @override
  String get syncUsername => 'Username';

  @override
  String get syncPassword => 'Password';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncNotConfigured => 'Add the server URL first.';

  @override
  String syncDone(Object downloaded, Object revision, Object uploaded) {
    return 'Sent $uploaded, received $downloaded. Revision $revision.';
  }

  @override
  String syncBookmarksUp(Object count) {
    return '$count bookmarks sent';
  }

  @override
  String syncBookmarksDown(Object count) {
    return '$count bookmarks received';
  }

  @override
  String syncNotesUp(Object count) {
    return '$count notes sent';
  }

  @override
  String syncNotesDown(Object count) {
    return '$count notes received';
  }

  @override
  String get syncSettingsOut => 'Layout settings sent';

  @override
  String get syncSettingsIn => 'Layout settings taken from another device';

  @override
  String syncFailed(Object reason) {
    return 'Sync failed: $reason';
  }

  @override
  String get sourcesSection => 'Sources';

  @override
  String get sourcesTitle => 'Sources';

  @override
  String get sourcesHint =>
      'No sources ship with this app. A rule is your own data and only ever runs on your device.';

  @override
  String get sourcesEmpty => 'No sources yet. One JSON rule is one source.';

  @override
  String get sourcesImport => 'Import a rule';

  @override
  String get sourcesImportHint => 'Paste one rule object, or an array of them.';

  @override
  String get sourcesInvalid => 'This rule cannot be read';

  @override
  String sourcesInvalidReason(Object reason) {
    return 'Invalid rule: $reason';
  }

  @override
  String sourcesSaved(Object count) {
    return 'Imported $count rule(s)';
  }

  @override
  String get sourcesTest => 'Try it';

  @override
  String get sourcesKeyword => 'Search keyword';

  @override
  String get sourcesNoResults => 'This rule returned nothing';

  @override
  String sourcesFailed(Object message) {
    return 'Fetch failed: $message';
  }

  @override
  String get sourceDelete => 'Delete source';

  @override
  String sourceDeleted(Object name) {
    return 'Deleted $name';
  }

  @override
  String get sourcesImportUrl => 'Import from a URL';

  @override
  String get sourcesUrlHint => 'Address of a rule file; must be http or https';

  @override
  String get sourcesDisabled => 'disabled';

  @override
  String get sourcesDebug => 'Source debug';

  @override
  String get sourcesDebugRequest => 'Request';

  @override
  String get sourcesDebugBody => 'Response preview';

  @override
  String get sourcesDebugChapters => 'Chapters';

  @override
  String sourcesDebugSize(Object count) {
    return '$count characters';
  }

  @override
  String sourcesDebugTime(Object ms) {
    return '$ms ms';
  }

  @override
  String get pluginsSection => 'Plugins';

  @override
  String get pluginsTitle => 'Plugins';

  @override
  String get pluginsHint =>
      'Plugins are compiled into the app; this page only edits the settings they declare.';

  @override
  String get pluginsRestartHint => 'Changes take effect on the next launch.';

  @override
  String pluginsCount(Object count) {
    return '$count plugins';
  }

  @override
  String pluginsVersion(Object version) {
    return 'Version $version';
  }

  @override
  String get pluginsSettingsEmpty => 'This plugin has no adjustable settings.';

  @override
  String get pluginStateActive => 'Active';

  @override
  String get pluginStateDisabled => 'Off';

  @override
  String get pluginStateIncompatible => 'Incompatible with this build';

  @override
  String get pluginStateFailed => 'Failed to load';
}
