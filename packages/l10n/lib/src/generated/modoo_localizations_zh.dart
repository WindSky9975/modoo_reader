// GENERATED CODE - DO NOT MODIFY BY HAND. Run: melos run gen:l10n

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'modoo_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class ModooLocalizationsZh extends ModooLocalizations {
  ModooLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appName => '墨读';

  @override
  String get bookshelfTitle => '书架';

  @override
  String get bookshelfEmptyTitle => '还没有书';

  @override
  String get bookshelfEmptyMessage => '导入一个 TXT 或 EPUB 文件开始阅读。';

  @override
  String get importBook => '导入书籍';

  @override
  String get importInProgress => '正在导入…';

  @override
  String importSucceeded(String title, int count) {
    return '已导入《$title》，共 $count 章';
  }

  @override
  String get importUnsupportedFormat => '这个文件格式暂时不支持。';

  @override
  String get importParseFailed => '文件内容解析失败，文件可能已损坏。';

  @override
  String get importStorageFailed => '保存文件失败，请检查存储空间。';

  @override
  String get importFailedGeneric => '导入失败，请重试。';

  @override
  String chaptersCount(int count) {
    return '$count 章';
  }

  @override
  String get delete => '删除';

  @override
  String get cancel => '取消';

  @override
  String get deleteBookTitle => '移除这本书？';

  @override
  String deleteBookMessage(String title) {
    return '《$title》会从书架移除，文件本身不会被删除。';
  }

  @override
  String get tocTitle => '目录';

  @override
  String get trashTitle => '回收站';

  @override
  String get trashEmpty => '回收站是空的';

  @override
  String get trashHint => '从书架移除的书会先来到这里，直到你清空回收站。';

  @override
  String get restoreBook => '恢复';

  @override
  String get deleteForever => '永久删除';

  @override
  String get emptyTrash => '清空回收站';

  @override
  String get emptyTrashMessage => '回收站里的书会被永久删除，进度、书签和批注也会一起消失。';

  @override
  String get purgeBookTitle => '永久删除这本书？';

  @override
  String purgeBookMessage(String title) {
    return '《$title》及其进度、书签、批注都会被删除，无法恢复。';
  }

  @override
  String get bookRestored => '已恢复';

  @override
  String get booksMovedToTrash => '已移入回收站';

  @override
  String selectionCount(int count) {
    return '已选择 $count 本';
  }

  @override
  String get selectAll => '全选';

  @override
  String get moveToTrash => '移入回收站';

  @override
  String get readerSettings => '排版';

  @override
  String get readerFontSize => '字号';

  @override
  String get readerLineHeight => '行距';

  @override
  String get readerParagraphSpacing => '段距';

  @override
  String get readerMargin => '页边距';

  @override
  String get readerFont => '字体';

  @override
  String get readerFontSystem => '默认';

  @override
  String get readerFontSerif => '衬线';

  @override
  String get readerFontMono => '等宽';

  @override
  String get readerTextAlign => '对齐';

  @override
  String get readerAlignStart => '左对齐';

  @override
  String get readerAlignJustify => '两端对齐';

  @override
  String get readerPunctuationSqueeze => '标点挤压';

  @override
  String get readerPunctuationSqueezeHint => '把，。、；：等全角标点压成半个字宽，行更紧凑';

  @override
  String get readerPageTurn => '翻页';

  @override
  String get pageTurnSlide => '左右';

  @override
  String get pageTurnVertical => '上下';

  @override
  String get pageTurnHorizontal => '左右';

  @override
  String get listen => '听书';

  @override
  String get listenComingSoon => '听书将在 M4 插件 SDK 之后提供';

  @override
  String get listenWaiting => '准备朗读…';

  @override
  String get listenLoadingNext => '正在加载下一章…';

  @override
  String listenFailed(String message) {
    return '朗读失败：$message';
  }

  @override
  String get listenPlay => '播放';

  @override
  String get listenPause => '暂停';

  @override
  String get listenStop => '停止';

  @override
  String get listenRate => '语速';

  @override
  String get listenSleep => '定时关闭';

  @override
  String listenSleepMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String get listenSleepArmed => '定时中';

  @override
  String get listenSleepOff => '关闭定时';

  @override
  String get pageTurnNone => '无动画';

  @override
  String get pageTurnCover => '覆盖';

  @override
  String get previousChapter => '上一章';

  @override
  String get nextChapter => '下一章';

  @override
  String get endOfChapter => '本章结束';

  @override
  String get bookmarksTitle => '书签';

  @override
  String get addBookmark => '添加书签';

  @override
  String get bookmarkAdded => '已添加书签';

  @override
  String get bookmarkDeleted => '书签已删除';

  @override
  String get bookmarkNoteHint => '备注（可选）';

  @override
  String get noBookmarks => '还没有书签';

  @override
  String get save => '保存';

  @override
  String get searchTitle => '搜索';

  @override
  String get searchHint => '搜索本书';

  @override
  String get searchNoResults => '没有找到匹配的内容';

  @override
  String searchResults(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count 个结果');
    return '$_temp0';
  }

  @override
  String get settingsTitle => '设置';

  @override
  String get backupSection => '数据';

  @override
  String get backupExport => '导出备份';

  @override
  String get backupExportHint => '把书库、进度、书签、批注和阅读设置导出到一个目录';

  @override
  String get backupRestore => '从备份恢复';

  @override
  String get backupRestoreHint => '选择之前导出的 modoo_reader.sqlite';

  @override
  String backupExported(int books, String path) {
    return '已导出 $books 本书到\n$path';
  }

  @override
  String backupFailed(String reason) {
    return '备份失败：$reason';
  }

  @override
  String get backupNotSqlite => '这个文件不是 SQLite 数据库';

  @override
  String get restoreConfirmTitle => '用备份覆盖当前书库？';

  @override
  String get restoreConfirmMessage => '当前书库会被替换，旧文件保留为 .before-restore 副本。恢复后需要重新打开应用。';

  @override
  String get restoreDone => '已恢复，请重新打开应用';

  @override
  String get settingsTheme => '主题';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get themePaper => '纸白';

  @override
  String get themeSepia => '米黄';

  @override
  String get themeNight => '夜间';

  @override
  String get themeAmoled => '纯黑';

  @override
  String get retry => '重试';

  @override
  String get readerEmptyChapter => '这一章没有文字，可能只有图片。';

  @override
  String get annotationsTitle => '批注';

  @override
  String get exportNotes => '导出 Markdown';

  @override
  String notesExported(String path) {
    return '已导出到 $path';
  }

  @override
  String get annotationsThisPage => '本页批注';

  @override
  String get annotationHint => '写下你的想法';

  @override
  String get annotationSaved => '已保存批注';

  @override
  String get annotationDeleted => '批注已删除';

  @override
  String get noAnnotations => '还没有批注';

  @override
  String get editAnnotation => '编辑批注';

  @override
  String get highlightParagraph => '划线';

  @override
  String paragraphNumber(int index) {
    return '第 $index 段';
  }

  @override
  String get statsTitle => '阅读统计';

  @override
  String get statsToday => '今日阅读';

  @override
  String get statsWeek => '近 7 天';

  @override
  String get statsTotal => '累计阅读';

  @override
  String get statsStreak => '连续阅读';

  @override
  String get statsCharacters => '累计字数';

  @override
  String statsMinutes(int count) {
    return '$count 分钟';
  }

  @override
  String statsHours(int hours, int minutes) {
    return '$hours 小时 $minutes 分';
  }

  @override
  String statsStreakDays(int days) {
    return '$days 天';
  }

  @override
  String statsCharactersCount(int count) {
    return '$count 字';
  }

  @override
  String get statsEmpty => '还没有阅读记录，读一会儿就会出现在这里。';

  @override
  String get statsLastDays => '最近 7 天';

  @override
  String get previousPage => '上一页';

  @override
  String get nextPage => '下一页';

  @override
  String readerPageLabel(String chapter, int page, int total) {
    return '$chapter，第 $page / $total 页';
  }

  @override
  String get readerGestureHint => '轻点显示菜单；上一页、下一页在操作菜单里';

  @override
  String get moreActions => '更多';

  @override
  String get errorGeneric => '出了点问题';

  @override
  String get syncSection => '同步';

  @override
  String get syncHint => '阅读进度会上传到你自己填写的 WebDAV 服务器，书籍文件不上传。';

  @override
  String get syncServer => '服务器地址';

  @override
  String get syncUsername => '用户名';

  @override
  String get syncPassword => '密码';

  @override
  String get syncNow => '立即同步';

  @override
  String get syncNotConfigured => '先填写服务器地址。';

  @override
  String syncDone(Object downloaded, Object revision, Object uploaded) {
    return '已上传 $uploaded 本，下载 $downloaded 本，版本 $revision。';
  }

  @override
  String syncBookmarksUp(Object count) {
    return '书签上传 $count 条';
  }

  @override
  String syncBookmarksDown(Object count) {
    return '书签下载 $count 条';
  }

  @override
  String syncNotesUp(Object count) {
    return '批注上传 $count 条';
  }

  @override
  String syncNotesDown(Object count) {
    return '批注下载 $count 条';
  }

  @override
  String get syncSettingsOut => '排版设置已上传';

  @override
  String get syncSettingsIn => '排版设置已更新为其他设备的';

  @override
  String syncFailed(Object reason) {
    return '同步失败：$reason';
  }

  @override
  String get sourcesSection => '书源';

  @override
  String get sourcesTitle => '书源';

  @override
  String get sourcesHint => '本应用不内置任何书源。规则是你自己的数据，导入后只在你的设备上运行。';

  @override
  String get sourcesEmpty => '还没有导入书源。一份 JSON 规则就是一个源。';

  @override
  String get sourcesImport => '导入规则';

  @override
  String get sourcesImportHint => '粘贴一份 JSON 规则，或一个规则数组。';

  @override
  String get sourcesInvalid => '规则读不出来';

  @override
  String sourcesInvalidReason(Object reason) {
    return '规则无效：$reason';
  }

  @override
  String sourcesSaved(Object count) {
    return '已导入 $count 条规则';
  }

  @override
  String get sourcesTest => '试抓';

  @override
  String get sourcesKeyword => '搜索关键词';

  @override
  String get sourcesNoResults => '这条规则没有返回结果';

  @override
  String sourcesFailed(Object message) {
    return '抓取失败：$message';
  }

  @override
  String get sourceDelete => '删除书源';

  @override
  String sourceDeleted(Object name) {
    return '已删除《$name》';
  }

  @override
  String get sourcesImportUrl => '从 URL 导入';

  @override
  String get sourcesUrlHint => '规则文件的地址，必须是 http 或 https';

  @override
  String get sourcesDisabled => '已停用';

  @override
  String get sourcesDebug => '书源调试';

  @override
  String get sourcesDebugRequest => '请求';

  @override
  String get sourcesDebugBody => '响应预览';

  @override
  String get sourcesDebugChapters => '章节';

  @override
  String sourcesDebugSize(Object count) {
    return '$count 字符';
  }

  @override
  String sourcesDebugTime(Object ms) {
    return '$ms 毫秒';
  }

  @override
  String get pluginsSection => '插件';

  @override
  String get pluginsTitle => '插件';

  @override
  String get pluginsHint => '插件在编译期打包进应用，这里只调整它们声明的设置。';

  @override
  String get pluginsRestartHint => '设置改动在下次启动后生效。';

  @override
  String pluginsCount(Object count) {
    return '$count 个插件';
  }

  @override
  String pluginsVersion(Object version) {
    return '版本 $version';
  }

  @override
  String get pluginsSettingsEmpty => '这个插件没有可调整的设置。';

  @override
  String get pluginStateActive => '已启用';

  @override
  String get pluginStateDisabled => '未启用';

  @override
  String get pluginStateIncompatible => '与本版本不兼容';

  @override
  String get pluginStateFailed => '加载失败';
}
