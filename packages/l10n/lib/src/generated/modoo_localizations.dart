// GENERATED CODE - DO NOT MODIFY BY HAND. Run: melos run gen:l10n
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'modoo_localizations_en.dart';
import 'modoo_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ModooLocalizations
/// returned by `ModooLocalizations.of(context)`.
///
/// Applications need to include `ModooLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/modoo_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ModooLocalizations.localizationsDelegates,
///   supportedLocales: ModooLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the ModooLocalizations.supportedLocales
/// property.
abstract class ModooLocalizations {
  ModooLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ModooLocalizations of(BuildContext context) {
    return Localizations.of<ModooLocalizations>(context, ModooLocalizations)!;
  }

  static const LocalizationsDelegate<ModooLocalizations> delegate = _ModooLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('zh')];

  /// Product name shown on the launcher and about page.
  ///
  /// In zh, this message translates to:
  /// **'墨读'**
  String get appName;

  /// Title of the shelf tab.
  ///
  /// In zh, this message translates to:
  /// **'书架'**
  String get bookshelfTitle;

  /// Empty shelf headline.
  ///
  /// In zh, this message translates to:
  /// **'还没有书'**
  String get bookshelfEmptyTitle;

  /// Empty shelf explanation.
  ///
  /// In zh, this message translates to:
  /// **'导入一个 TXT 或 EPUB 文件开始阅读。'**
  String get bookshelfEmptyMessage;

  /// Button that opens the file picker.
  ///
  /// In zh, this message translates to:
  /// **'导入书籍'**
  String get importBook;

  /// Shown while a picked file is being imported.
  ///
  /// In zh, this message translates to:
  /// **'正在导入…'**
  String get importInProgress;

  /// Confirmation after an import finished.
  ///
  /// In zh, this message translates to:
  /// **'已导入《{title}》，共 {count} 章'**
  String importSucceeded(String title, int count);

  /// Import failed: no plugin handles the extension.
  ///
  /// In zh, this message translates to:
  /// **'这个文件格式暂时不支持。'**
  String get importUnsupportedFormat;

  /// Import failed: the file was readable but invalid.
  ///
  /// In zh, this message translates to:
  /// **'文件内容解析失败，文件可能已损坏。'**
  String get importParseFailed;

  /// Import failed: copying the book into the library failed.
  ///
  /// In zh, this message translates to:
  /// **'保存文件失败，请检查存储空间。'**
  String get importStorageFailed;

  /// Import failed for an unexpected reason.
  ///
  /// In zh, this message translates to:
  /// **'导入失败，请重试。'**
  String get importFailedGeneric;

  /// Chapter count shown next to a shelf item.
  ///
  /// In zh, this message translates to:
  /// **'{count} 章'**
  String chaptersCount(int count);

  /// Destructive action label.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// Dismiss a dialog without doing anything.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// Confirmation dialog title for removing a book.
  ///
  /// In zh, this message translates to:
  /// **'移除这本书？'**
  String get deleteBookTitle;

  /// Confirmation dialog body; explains that the file stays.
  ///
  /// In zh, this message translates to:
  /// **'《{title}》会从书架移除，文件本身不会被删除。'**
  String deleteBookMessage(String title);

  /// Title of the table of contents sheet.
  ///
  /// In zh, this message translates to:
  /// **'目录'**
  String get tocTitle;

  /// Title of the trash screen.
  ///
  /// In zh, this message translates to:
  /// **'回收站'**
  String get trashTitle;

  /// Empty state of the trash screen.
  ///
  /// In zh, this message translates to:
  /// **'回收站是空的'**
  String get trashEmpty;

  /// Explains what the trash holds.
  ///
  /// In zh, this message translates to:
  /// **'从书架移除的书会先来到这里，直到你清空回收站。'**
  String get trashHint;

  /// Put a trashed book back on the shelf.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get restoreBook;

  /// Delete a trashed book for good.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get deleteForever;

  /// Delete every trashed book at once.
  ///
  /// In zh, this message translates to:
  /// **'清空回收站'**
  String get emptyTrash;

  /// Confirmation body for emptying the trash.
  ///
  /// In zh, this message translates to:
  /// **'回收站里的书会被永久删除，进度、书签和批注也会一起消失。'**
  String get emptyTrashMessage;

  /// Confirmation title for deleting one trashed book.
  ///
  /// In zh, this message translates to:
  /// **'永久删除这本书？'**
  String get purgeBookTitle;

  /// Confirmation body for deleting one trashed book.
  ///
  /// In zh, this message translates to:
  /// **'《{title}》及其进度、书签、批注都会被删除，无法恢复。'**
  String purgeBookMessage(String title);

  /// Snackbar after a book comes back from the trash.
  ///
  /// In zh, this message translates to:
  /// **'已恢复'**
  String get bookRestored;

  /// Snackbar after books are moved to the trash.
  ///
  /// In zh, this message translates to:
  /// **'已移入回收站'**
  String get booksMovedToTrash;

  /// Title of the shelf while selecting books.
  ///
  /// In zh, this message translates to:
  /// **'已选择 {count} 本'**
  String selectionCount(int count);

  /// Select every book on the shelf.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get selectAll;

  /// Move the selected books to the trash.
  ///
  /// In zh, this message translates to:
  /// **'移入回收站'**
  String get moveToTrash;

  /// Title of the reader typography sheet.
  ///
  /// In zh, this message translates to:
  /// **'排版'**
  String get readerSettings;

  /// Label of the font size slider.
  ///
  /// In zh, this message translates to:
  /// **'字号'**
  String get readerFontSize;

  /// Label of the line height slider.
  ///
  /// In zh, this message translates to:
  /// **'行距'**
  String get readerLineHeight;

  /// Label of the paragraph spacing slider.
  ///
  /// In zh, this message translates to:
  /// **'段距'**
  String get readerParagraphSpacing;

  /// Label of the page margin slider.
  ///
  /// In zh, this message translates to:
  /// **'页边距'**
  String get readerMargin;

  /// Label of the font family selector.
  ///
  /// In zh, this message translates to:
  /// **'字体'**
  String get readerFont;

  /// Font family option: the platform default.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get readerFontSystem;

  /// Font family option: serif.
  ///
  /// In zh, this message translates to:
  /// **'衬线'**
  String get readerFontSerif;

  /// Font family option: monospace.
  ///
  /// In zh, this message translates to:
  /// **'等宽'**
  String get readerFontMono;

  /// Label of the text alignment selector.
  ///
  /// In zh, this message translates to:
  /// **'对齐'**
  String get readerTextAlign;

  /// Text alignment option: ragged right.
  ///
  /// In zh, this message translates to:
  /// **'左对齐'**
  String get readerAlignStart;

  /// Text alignment option: both edges flush.
  ///
  /// In zh, this message translates to:
  /// **'两端对齐'**
  String get readerAlignJustify;

  /// No description provided for @readerPunctuationSqueeze.
  ///
  /// In zh, this message translates to:
  /// **'标点挤压'**
  String get readerPunctuationSqueeze;

  /// No description provided for @readerPunctuationSqueezeHint.
  ///
  /// In zh, this message translates to:
  /// **'把，。、；：等全角标点压成半个字宽，行更紧凑'**
  String get readerPunctuationSqueezeHint;

  /// Label of the page turn mode selector.
  ///
  /// In zh, this message translates to:
  /// **'翻页'**
  String get readerPageTurn;

  /// Page turn mode: animated horizontal slide.
  ///
  /// In zh, this message translates to:
  /// **'左右'**
  String get pageTurnSlide;

  /// Page turn mode: animated vertical slide.
  ///
  /// In zh, this message translates to:
  /// **'上下'**
  String get pageTurnVertical;

  /// Page turn mode: animated horizontal slide.
  ///
  /// In zh, this message translates to:
  /// **'左右'**
  String get pageTurnHorizontal;

  /// Label of the text-to-speech action in the reader.
  ///
  /// In zh, this message translates to:
  /// **'听书'**
  String get listen;

  /// Shown when text-to-speech is not available yet.
  ///
  /// In zh, this message translates to:
  /// **'听书将在 M4 插件 SDK 之后提供'**
  String get listenComingSoon;

  /// Shown in the listen sheet before the first sentence starts.
  ///
  /// In zh, this message translates to:
  /// **'准备朗读…'**
  String get listenWaiting;

  /// Shown in the listen sheet while the next chapter is loaded.
  ///
  /// In zh, this message translates to:
  /// **'正在加载下一章…'**
  String get listenLoadingNext;

  /// Shown when the platform speech engine reports an error.
  ///
  /// In zh, this message translates to:
  /// **'朗读失败：{message}'**
  String listenFailed(String message);

  /// Start or resume reading aloud.
  ///
  /// In zh, this message translates to:
  /// **'播放'**
  String get listenPlay;

  /// Pause reading aloud.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get listenPause;

  /// Stop reading aloud and dismiss progress.
  ///
  /// In zh, this message translates to:
  /// **'停止'**
  String get listenStop;

  /// Label of the speech rate slider.
  ///
  /// In zh, this message translates to:
  /// **'语速'**
  String get listenRate;

  /// Tooltip of the sleep timer button in the listen sheet.
  ///
  /// In zh, this message translates to:
  /// **'定时关闭'**
  String get listenSleep;

  /// Sleep timer choice: stop reading aloud after this many minutes.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分钟'**
  String listenSleepMinutes(int minutes);

  /// Shown next to the sleep timer icon while a timer is armed.
  ///
  /// In zh, this message translates to:
  /// **'定时中'**
  String get listenSleepArmed;

  /// Sleep timer choice: cancel the armed timer.
  ///
  /// In zh, this message translates to:
  /// **'关闭定时'**
  String get listenSleepOff;

  /// Page turn mode: jump straight to the next page.
  ///
  /// In zh, this message translates to:
  /// **'无动画'**
  String get pageTurnNone;

  /// Page turn mode: the new page is uncovered from underneath.
  ///
  /// In zh, this message translates to:
  /// **'覆盖'**
  String get pageTurnCover;

  /// Jump to the previous chapter.
  ///
  /// In zh, this message translates to:
  /// **'上一章'**
  String get previousChapter;

  /// Jump to the next chapter.
  ///
  /// In zh, this message translates to:
  /// **'下一章'**
  String get nextChapter;

  /// Shown at the end of the last chapter.
  ///
  /// In zh, this message translates to:
  /// **'本章结束'**
  String get endOfChapter;

  /// Title of the bookmark list sheet.
  ///
  /// In zh, this message translates to:
  /// **'书签'**
  String get bookmarksTitle;

  /// Action that bookmarks the current page.
  ///
  /// In zh, this message translates to:
  /// **'添加书签'**
  String get addBookmark;

  /// Snack bar after bookmarking the current page.
  ///
  /// In zh, this message translates to:
  /// **'已添加书签'**
  String get bookmarkAdded;

  /// Snack bar after deleting a bookmark.
  ///
  /// In zh, this message translates to:
  /// **'书签已删除'**
  String get bookmarkDeleted;

  /// Placeholder of the bookmark note field.
  ///
  /// In zh, this message translates to:
  /// **'备注（可选）'**
  String get bookmarkNoteHint;

  /// Empty state of the bookmark list.
  ///
  /// In zh, this message translates to:
  /// **'还没有书签'**
  String get noBookmarks;

  /// Confirm button of dialogs that store input.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// Tooltip of the in-book search button.
  ///
  /// In zh, this message translates to:
  /// **'搜索'**
  String get searchTitle;

  /// Placeholder of the in-book search field.
  ///
  /// In zh, this message translates to:
  /// **'搜索本书'**
  String get searchHint;

  /// Shown when a search returns nothing.
  ///
  /// In zh, this message translates to:
  /// **'没有找到匹配的内容'**
  String get searchNoResults;

  /// Number of search hits.
  ///
  /// In zh, this message translates to:
  /// **'{count, plural, other{{count} 个结果}}'**
  String searchResults(int count);

  /// Title of the settings tab.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// Settings section holding backup and restore.
  ///
  /// In zh, this message translates to:
  /// **'数据'**
  String get backupSection;

  /// Settings row that copies the library database into a folder.
  ///
  /// In zh, this message translates to:
  /// **'导出备份'**
  String get backupExport;

  /// Subtitle of the export row.
  ///
  /// In zh, this message translates to:
  /// **'把书库、进度、书签、批注和阅读设置导出到一个目录'**
  String get backupExportHint;

  /// Settings row that replaces the library with a backup file.
  ///
  /// In zh, this message translates to:
  /// **'从备份恢复'**
  String get backupRestore;

  /// Subtitle of the restore row.
  ///
  /// In zh, this message translates to:
  /// **'选择之前导出的 modoo_reader.sqlite'**
  String get backupRestoreHint;

  /// Snackbar after a successful export.
  ///
  /// In zh, this message translates to:
  /// **'已导出 {books} 本书到\n{path}'**
  String backupExported(int books, String path);

  /// Snackbar when the export or restore threw.
  ///
  /// In zh, this message translates to:
  /// **'备份失败：{reason}'**
  String backupFailed(String reason);

  /// Reason shown when a picked restore file is not a database.
  ///
  /// In zh, this message translates to:
  /// **'这个文件不是 SQLite 数据库'**
  String get backupNotSqlite;

  /// Confirmation before a restore.
  ///
  /// In zh, this message translates to:
  /// **'用备份覆盖当前书库？'**
  String get restoreConfirmTitle;

  /// Body of the restore confirmation.
  ///
  /// In zh, this message translates to:
  /// **'当前书库会被替换，旧文件保留为 .before-restore 副本。恢复后需要重新打开应用。'**
  String get restoreConfirmMessage;

  /// Snackbar after a successful restore.
  ///
  /// In zh, this message translates to:
  /// **'已恢复，请重新打开应用'**
  String get restoreDone;

  /// Label of the theme selector.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get settingsTheme;

  /// Theme option: follow the platform setting.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get themeSystem;

  /// Theme option: white paper.
  ///
  /// In zh, this message translates to:
  /// **'纸白'**
  String get themePaper;

  /// Theme option: sepia.
  ///
  /// In zh, this message translates to:
  /// **'米黄'**
  String get themeSepia;

  /// Theme option: dark.
  ///
  /// In zh, this message translates to:
  /// **'夜间'**
  String get themeNight;

  /// Theme option: black background for OLED screens.
  ///
  /// In zh, this message translates to:
  /// **'纯黑'**
  String get themeAmoled;

  /// Generic retry button.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;

  /// Shown when a chapter's text is empty, e.g. a cover or an image-only page.
  ///
  /// In zh, this message translates to:
  /// **'这一章没有文字，可能只有图片。'**
  String get readerEmptyChapter;

  /// Title of the paragraph notes list.
  ///
  /// In zh, this message translates to:
  /// **'批注'**
  String get annotationsTitle;

  /// Button that writes the notes and bookmarks of a book to a Markdown file.
  ///
  /// In zh, this message translates to:
  /// **'导出 Markdown'**
  String get exportNotes;

  /// Snackbar after the notes were written.
  ///
  /// In zh, this message translates to:
  /// **'已导出到 {path}'**
  String notesExported(String path);

  /// Menu item that opens the notes of the current page.
  ///
  /// In zh, this message translates to:
  /// **'本页批注'**
  String get annotationsThisPage;

  /// Hint of the note text field.
  ///
  /// In zh, this message translates to:
  /// **'写下你的想法'**
  String get annotationHint;

  /// Snackbar after a note is stored.
  ///
  /// In zh, this message translates to:
  /// **'已保存批注'**
  String get annotationSaved;

  /// Snackbar after a note is removed.
  ///
  /// In zh, this message translates to:
  /// **'批注已删除'**
  String get annotationDeleted;

  /// Empty state of the notes list.
  ///
  /// In zh, this message translates to:
  /// **'还没有批注'**
  String get noAnnotations;

  /// Title of the note editor when a note already exists.
  ///
  /// In zh, this message translates to:
  /// **'编辑批注'**
  String get editAnnotation;

  /// Tooltip of the button that underlines a paragraph.
  ///
  /// In zh, this message translates to:
  /// **'划线'**
  String get highlightParagraph;

  /// Label of a paragraph inside the notes sheet.
  ///
  /// In zh, this message translates to:
  /// **'第 {index} 段'**
  String paragraphNumber(int index);

  /// Title of the statistics screen.
  ///
  /// In zh, this message translates to:
  /// **'阅读统计'**
  String get statsTitle;

  /// Reading time today.
  ///
  /// In zh, this message translates to:
  /// **'今日阅读'**
  String get statsToday;

  /// Reading time over the trailing seven days.
  ///
  /// In zh, this message translates to:
  /// **'近 7 天'**
  String get statsWeek;

  /// Reading time since the app was installed.
  ///
  /// In zh, this message translates to:
  /// **'累计阅读'**
  String get statsTotal;

  /// Consecutive days with reading.
  ///
  /// In zh, this message translates to:
  /// **'连续阅读'**
  String get statsStreak;

  /// Characters read over all sessions.
  ///
  /// In zh, this message translates to:
  /// **'累计字数'**
  String get statsCharacters;

  /// Duration shorter than an hour.
  ///
  /// In zh, this message translates to:
  /// **'{count} 分钟'**
  String statsMinutes(int count);

  /// Duration of an hour or more.
  ///
  /// In zh, this message translates to:
  /// **'{hours} 小时 {minutes} 分'**
  String statsHours(int hours, int minutes);

  /// Length of the current streak.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天'**
  String statsStreakDays(int days);

  /// Characters read, compact form.
  ///
  /// In zh, this message translates to:
  /// **'{count} 字'**
  String statsCharactersCount(int count);

  /// Empty state of the statistics screen.
  ///
  /// In zh, this message translates to:
  /// **'还没有阅读记录，读一会儿就会出现在这里。'**
  String get statsEmpty;

  /// Heading above the per-day bars.
  ///
  /// In zh, this message translates to:
  /// **'最近 7 天'**
  String get statsLastDays;

  /// Semantics action that turns back one page.
  ///
  /// In zh, this message translates to:
  /// **'上一页'**
  String get previousPage;

  /// Semantics action that turns forward one page.
  ///
  /// In zh, this message translates to:
  /// **'下一页'**
  String get nextPage;

  /// Screen reader label of the page currently on screen.
  ///
  /// In zh, this message translates to:
  /// **'{chapter}，第 {page} / {total} 页'**
  String readerPageLabel(String chapter, int page, int total);

  /// Hint announced with the reading page.
  ///
  /// In zh, this message translates to:
  /// **'轻点显示菜单；上一页、下一页在操作菜单里'**
  String get readerGestureHint;

  /// Tooltip of the overflow menu button.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get moreActions;

  /// Generic error headline; details stay in the log.
  ///
  /// In zh, this message translates to:
  /// **'出了点问题'**
  String get errorGeneric;

  /// No description provided for @syncSection.
  ///
  /// In zh, this message translates to:
  /// **'同步'**
  String get syncSection;

  /// No description provided for @syncHint.
  ///
  /// In zh, this message translates to:
  /// **'阅读进度会上传到你自己填写的 WebDAV 服务器，书籍文件不上传。'**
  String get syncHint;

  /// No description provided for @syncServer.
  ///
  /// In zh, this message translates to:
  /// **'服务器地址'**
  String get syncServer;

  /// No description provided for @syncUsername.
  ///
  /// In zh, this message translates to:
  /// **'用户名'**
  String get syncUsername;

  /// No description provided for @syncPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get syncPassword;

  /// No description provided for @syncNow.
  ///
  /// In zh, this message translates to:
  /// **'立即同步'**
  String get syncNow;

  /// No description provided for @syncNotConfigured.
  ///
  /// In zh, this message translates to:
  /// **'先填写服务器地址。'**
  String get syncNotConfigured;

  /// No description provided for @syncDone.
  ///
  /// In zh, this message translates to:
  /// **'已上传 {uploaded} 本，下载 {downloaded} 本，版本 {revision}。'**
  String syncDone(Object downloaded, Object revision, Object uploaded);

  /// No description provided for @syncBookmarksUp.
  ///
  /// In zh, this message translates to:
  /// **'书签上传 {count} 条'**
  String syncBookmarksUp(Object count);

  /// No description provided for @syncBookmarksDown.
  ///
  /// In zh, this message translates to:
  /// **'书签下载 {count} 条'**
  String syncBookmarksDown(Object count);

  /// No description provided for @syncNotesUp.
  ///
  /// In zh, this message translates to:
  /// **'批注上传 {count} 条'**
  String syncNotesUp(Object count);

  /// No description provided for @syncNotesDown.
  ///
  /// In zh, this message translates to:
  /// **'批注下载 {count} 条'**
  String syncNotesDown(Object count);

  /// No description provided for @syncSettingsOut.
  ///
  /// In zh, this message translates to:
  /// **'排版设置已上传'**
  String get syncSettingsOut;

  /// No description provided for @syncSettingsIn.
  ///
  /// In zh, this message translates to:
  /// **'排版设置已更新为其他设备的'**
  String get syncSettingsIn;

  /// No description provided for @syncFailed.
  ///
  /// In zh, this message translates to:
  /// **'同步失败：{reason}'**
  String syncFailed(Object reason);

  /// No description provided for @sourcesSection.
  ///
  /// In zh, this message translates to:
  /// **'书源'**
  String get sourcesSection;

  /// No description provided for @sourcesTitle.
  ///
  /// In zh, this message translates to:
  /// **'书源'**
  String get sourcesTitle;

  /// No description provided for @sourcesHint.
  ///
  /// In zh, this message translates to:
  /// **'本应用不内置任何书源。规则是你自己的数据，导入后只在你的设备上运行。'**
  String get sourcesHint;

  /// No description provided for @sourcesEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有导入书源。一份 JSON 规则就是一个源。'**
  String get sourcesEmpty;

  /// No description provided for @sourcesImport.
  ///
  /// In zh, this message translates to:
  /// **'导入规则'**
  String get sourcesImport;

  /// No description provided for @sourcesImportHint.
  ///
  /// In zh, this message translates to:
  /// **'粘贴一份 JSON 规则，或一个规则数组。'**
  String get sourcesImportHint;

  /// No description provided for @sourcesInvalid.
  ///
  /// In zh, this message translates to:
  /// **'规则读不出来'**
  String get sourcesInvalid;

  /// No description provided for @sourcesInvalidReason.
  ///
  /// In zh, this message translates to:
  /// **'规则无效：{reason}'**
  String sourcesInvalidReason(Object reason);

  /// No description provided for @sourcesSaved.
  ///
  /// In zh, this message translates to:
  /// **'已导入 {count} 条规则'**
  String sourcesSaved(Object count);

  /// No description provided for @sourcesTest.
  ///
  /// In zh, this message translates to:
  /// **'试抓'**
  String get sourcesTest;

  /// No description provided for @sourcesKeyword.
  ///
  /// In zh, this message translates to:
  /// **'搜索关键词'**
  String get sourcesKeyword;

  /// No description provided for @sourcesNoResults.
  ///
  /// In zh, this message translates to:
  /// **'这条规则没有返回结果'**
  String get sourcesNoResults;

  /// No description provided for @sourcesFailed.
  ///
  /// In zh, this message translates to:
  /// **'抓取失败：{message}'**
  String sourcesFailed(Object message);

  /// No description provided for @sourceDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除书源'**
  String get sourceDelete;

  /// No description provided for @sourceDeleted.
  ///
  /// In zh, this message translates to:
  /// **'已删除《{name}》'**
  String sourceDeleted(Object name);

  /// No description provided for @sourcesImportUrl.
  ///
  /// In zh, this message translates to:
  /// **'从 URL 导入'**
  String get sourcesImportUrl;

  /// No description provided for @sourcesUrlHint.
  ///
  /// In zh, this message translates to:
  /// **'规则文件的地址，必须是 http 或 https'**
  String get sourcesUrlHint;

  /// No description provided for @sourcesDisabled.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get sourcesDisabled;

  /// No description provided for @sourcesDebug.
  ///
  /// In zh, this message translates to:
  /// **'书源调试'**
  String get sourcesDebug;

  /// No description provided for @sourcesDebugRequest.
  ///
  /// In zh, this message translates to:
  /// **'请求'**
  String get sourcesDebugRequest;

  /// No description provided for @sourcesDebugBody.
  ///
  /// In zh, this message translates to:
  /// **'响应预览'**
  String get sourcesDebugBody;

  /// No description provided for @sourcesDebugChapters.
  ///
  /// In zh, this message translates to:
  /// **'章节'**
  String get sourcesDebugChapters;

  /// No description provided for @sourcesDebugSize.
  ///
  /// In zh, this message translates to:
  /// **'{count} 字符'**
  String sourcesDebugSize(Object count);

  /// No description provided for @sourcesDebugTime.
  ///
  /// In zh, this message translates to:
  /// **'{ms} 毫秒'**
  String sourcesDebugTime(Object ms);

  /// No description provided for @pluginsSection.
  ///
  /// In zh, this message translates to:
  /// **'插件'**
  String get pluginsSection;

  /// No description provided for @pluginsTitle.
  ///
  /// In zh, this message translates to:
  /// **'插件'**
  String get pluginsTitle;

  /// No description provided for @pluginsHint.
  ///
  /// In zh, this message translates to:
  /// **'插件在编译期打包进应用，这里只调整它们声明的设置。'**
  String get pluginsHint;

  /// No description provided for @pluginsRestartHint.
  ///
  /// In zh, this message translates to:
  /// **'设置改动在下次启动后生效。'**
  String get pluginsRestartHint;

  /// No description provided for @pluginsCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个插件'**
  String pluginsCount(Object count);

  /// No description provided for @pluginsVersion.
  ///
  /// In zh, this message translates to:
  /// **'版本 {version}'**
  String pluginsVersion(Object version);

  /// No description provided for @pluginsSettingsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这个插件没有可调整的设置。'**
  String get pluginsSettingsEmpty;

  /// No description provided for @pluginStateActive.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get pluginStateActive;

  /// No description provided for @pluginStateDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未启用'**
  String get pluginStateDisabled;

  /// No description provided for @pluginStateIncompatible.
  ///
  /// In zh, this message translates to:
  /// **'与本版本不兼容'**
  String get pluginStateIncompatible;

  /// No description provided for @pluginStateFailed.
  ///
  /// In zh, this message translates to:
  /// **'加载失败'**
  String get pluginStateFailed;
}

class _ModooLocalizationsDelegate extends LocalizationsDelegate<ModooLocalizations> {
  const _ModooLocalizationsDelegate();

  @override
  Future<ModooLocalizations> load(Locale locale) {
    return SynchronousFuture<ModooLocalizations>(lookupModooLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_ModooLocalizationsDelegate old) => false;
}

ModooLocalizations lookupModooLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return ModooLocalizationsEn();
    case 'zh':
      return ModooLocalizationsZh();
  }

  throw FlutterError(
    'ModooLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
