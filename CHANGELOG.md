# Changelog

本文件记录所有值得注意的变更。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号遵循 [SemVer](https://semver.org/lang/zh-CN/)：`0.x` 阶段允许破坏性变更，但必须在条目里写明迁移方式。

分类固定为：`Added` / `Changed` / `Deprecated` / `Removed` / `Fixed` / `Security`。
用户可见的行为变化必须单独写一条，不能混在「重构」里。

---

## [Unreleased]

## [0.2.1] - 2026-12-26

### Added

- **听书朗读高亮与逐句跟随**：正在朗读的句子在正文里以淡色背景标出，阅读页按当前句跳到对应页；
  后台或离开阅读页时控制器的章节续读不再依赖阅读页存活，章末自动续下一章。
- **听书通知栏切章**：媒体通知栏新增上一章 / 下一章，面板标题与正在朗读的句子跨章后继续更新。

### Changed

- **听书速度与断句优化**：语速倍率改为按平台 0.0–1.0 正确换算，0.5–2.0 档全部可用；
  超长句子优先在逗号、句号等子句处断开，不再硬切到 80 字；按文本中文字符比例自动选择
  `zh-CN` / `en-US`，长句不拆 UTF-16 代理对；空章节自动跳过。

### Fixed

- **暂停/停止后不再被迟到的完成回调续读**：用播放 generation 使旧的完成/错误回调失效；
  播放面板显示控制器中的当前句，切换章节后不会因原章节文本过期而显示空白。
- **拖动进度条不再卡死**：拖动期间不再实时触发章节排版与跳页，只更新滑块与整书页码标签；
  松手后才跳到目标页。后台整书页数统计在拖动和当前章分页期间暂停，避免抢占主线程。

## [0.2.0] - 2026-12-20

### Added

- **插件设置（M4）**：插件在 `manifest.settings` 里声明 `BoolSetting` / `IntSetting` /
  `SelectSetting` / `TextSetting`，宿主按类型自动渲染成开关、滑杆、分段按钮与输入框，值存进
  `app_settings['plugin_settings']`。宿主给每个插件一份只含自己设置、已合并默认值的视图，
  `readSetting` 读不到别人的键；未知键与非法值（类型不对、越界）回落默认值，所以插件改字段名、
  删字段都不用写迁移。设置在下次启动生效。
- **插件页**：设置 → 插件，列出本构建里的每个插件（名称、id、版本、状态），并就地编辑它声明的设置。
- **书源调试面板（M4）**：书源列表每条规则多了个「调试」按钮，进去可以按关键词逐步走
  搜索 → 目录 → 正文，每一步都显示**实际请求的 URL、响应字符数、耗时与响应开头**。
  规则「没结果」的三种原因（页面没取到、选择器没命中、命中的元素没有 `href`）因此在界面里
  可以区分，不需要抓包。面板复用 `RuleBookSource` 本身，避免「调试走的路径和阅读时不一样」。
- **JSON 搜索（M4）**：规则可声明 `searchListSelector` / `searchTitleSelector` / `searchUrlSelector`
  三个 `@json:` 字段，直接读返回 JSON 的搜索接口；三者必须同时给出，相对链接按搜索 URL 解析。
  之前 `@json:` 在引擎里无处可用，文档却写着「用于搜索页」——现在两者一致了。
- **示例 TTS 插件（M4）**：`plugins/example_tts` 是一个可读的 `TtsEngine` 实现——不发声，
  只记录"本该读什么"，并按 `started` → `completed` 推进；带一个 `settleMs` 设置演示
  `readSetting` 与 `bind<TtsEngine>`。插件作者可直接拿它当脚手架改造。
- **插件脚手架修正**：`tool/new_plugin.dart` 生成的包现在自带 `resolution: workspace`、
  插件 id 符合 `modoo.<能力>.<名字>`（如 `modoo.format.fb2`），后续步骤不再提已弃用的 melos。
- **听书定时关闭（M4）**：听书面板右侧多了个月亮按钮，可选 15 / 30 / 60 分钟后自动停止，
  并可在面板上看到"定时中"。定时只在本次会话内有效（不写入设置、不跨进程恢复）——一个重启后
  仍在倒计时的定时器，只会在读者换到别的书时突然静音，且无法解释。
- **后台听书与通知栏控制（M4）**：切到后台或锁屏后继续朗读，通知栏显示当前章节与
  上一句/播放暂停/停止，章末自动续读并同步更新标题。新增依赖 `audio_service`（MIT，
  传递依赖已登记 `THIRD_PARTY.md`）；前台服务类型为 `mediaPlayback`。
  已知限制：通知里的"播放"只能**恢复**被暂停的章节，不能从零开始朗读某本书——那需要
  知道当前书与偏移，仍由应用内决定。
- **全文搜索结果高亮（M5）**：搜索面板的每条结果把命中的片段标成强调色，不用再自己
  从上下文里找。命中位置由引擎给出（`SearchHit.snippetMatchStart`）而不是 UI 再找一遍：
  snippet 经过 `trim()`，一旦命中本身以空白开头，重新查找就会偏移。渲染抽到
  `packages/ui` 的 `snippetSpan`，便于测试复用。
- **阅读页页数、章节标题与跨章翻页动画**：底栏/顶栏的进度显示改为「当前页/本章页数」与保留
  两位小数的百分比（如 `1/6 · 0.10%`）；每章首页顶部渲染章节标题（`chapter.title`），分页时
  把标题高度作为 `firstPageInset` 预留给首页（`pageCacheVersion` 升到 3，旧缓存自动失效）；
  章节边界向前/向后翻页复用章节内翻页动画（滑动 / 覆盖 / 垂直），不再硬切到加载圈。

### Fixed

- **拖动进度条实时跳页并显示整书页码**：按住滑块拖动时不再等松手才跳转——同章直接 `jumpToPage`，
  跨章按最新目标串行预分页并立即替换当前页；拖动过程中顶栏与进度条右侧显示「整书当前页/整书总页数」
  （总页数由后台按当前排版统计，未完成时先显示整书当前页）。松手后恢复两位小数百分比显示。过期
  预览任务按 epoch 丢弃。拖动期间同章移动不会因为目标偏移变化而重复整章排版（先应用结果再按最新
  偏移定位）；后台整书页数统计在拖动时暂停，拖动预览也不写分页缓存，避免拖拽卡顿。
- **菜单栏打开时点击左右区域只收起菜单**：点击屏幕中部唤起顶栏/底栏后，左右两侧点击不再翻页，
  只把菜单栏收起；只有菜单栏隐藏时左右点击才翻页。
- **减少正文上下留白**：`_verticalPadding` 从 20 减到 4，`_topPaddingFor` / `_bottomPaddingFor`
  改成 `max(_verticalPadding, insets.top + 4)` 与 `max(0, insets.bottom - 24)`，测量与绘制共用
  同一套 inset，页面可多放一行左右正文。
- **跨章翻页出现一帧错页（Flash）**：章节边界翻页提交时沿用旧 `PageView` 控制器，会在一帧内把
  新章节渲染在旧页的滚动位置上（页数与内容对不上，看起来像刷新）。现在每次分章切换都挂一个新的
  `PageController` 并让 `PageView` 按章重建，直接落在目标页；同时下方进度条只保留右侧两位小数
  百分比（去掉左侧页数显示）。
- **章节目录支持快速拖动**：目录抽屉的章节列表加上常显的右侧可拖动滚动条，长目录里可以直接拖动
  到后半段章节。
- **进度条的两端都不对**：原来按「章节序号 + 页序号/页数」算，页序号从 0 开始，所以最后一页
  永远差一格；单页章节更惨——分母是 1、分子是 0，整章都算 0%。两章书的最后一章于是停在 50%，
  一整本书怎么也走不到 100%，而第一页又因为章节混算常常不是 0%。现在按**字符偏移**算（与阅读
  进度、分页缓存同一套坐标）：取当前页首字符的全书偏移除以全书长度，所以第一页是 0%、每次翻页
  按该页占全书的比例前进、最后一章最后一页钉在 100%（`packages/reader` 新增 `bookProgress`，
  5 条单测覆盖空书、首字符、翻页递增、末字符、越界钳制）。
- **空章节跳章后卡在加载圈**：在分页还没跑完时跳到别的章节（例如拖动进度条到末尾后立刻开目录），
  旧的分页任务被取消但「正在分页」的标记没被清掉，于是新章节既不会重新分页、又一直显示转圈。
  现在跳章时清标记，被取消的任务也补一次清理。同时给**没有正文的章节**（封面、纯图片页、坏掉的
  spine 项）一个兜底：分页器为它返回一页空页（`TextPainterLayoutEngine`），阅读页在没有页也没有
  任务在跑时显示「这一章没有文字，可能只有图片。」（新增文案 `readerEmptyChapter`），不再无限转圈。

### Changed

- **`plugin_api` 冻结为 1.0.0**（`ModooPluginApi.version` / `versionRange` 同步为
  `>=1.0.0 <2.0.0`）。此后的变更只做加法；破坏性修改要 2.0 + ADR。插件 manifest 请引用
  `ModooPluginApi.versionRange` 而不是抄字面量范围（[ADR-0012](docs/adr/0012-plugin-api-v1-freeze.md)）。
- 生成的插件注册表入口由 `buildPluginList()` 改名为 `buildPluginRegistry()`，与文档、计划一致。

## [0.1.0] - 2026-11-29

首个可安装版本。从骨架一路做到「导入 → 排版 → 标注 → 听书 → 同步」的完整闭环，
Android 真机逐项验证；桌面端因本机缺 VS C++ 工具链未构建。

发布工程：`version: 0.1.0+1`；release 构建开启 R8 压缩与资源收缩；签名走
`apps/mobile/android/key.properties`（缺失时退回 debug 签名并允许冒烟构建）；
`.github/workflows/release.yml` 在推送 `v*` 标签时校验版本号、跑全量检查、构建按 ABI
拆分的 APK（arm64 21.1 MB / armeabi-v7a 18.9 MB / x86_64 22.5 MB，预算 25 MB）并发布 Release。
流程写在 [docs/RELEASING.md](docs/RELEASING.md)。

> v0.1.0 的 Release 产物是 **debug 密钥签名**的：仓库里没有也永远不会有正式密钥，
> 维护者需要按 RELEASING §2.3 配好四个 secret，下一个版本才是正式签名。装包体验不受影响，
> 但这不是可以对外分发的那一版。

### Fixed

- **排版设置重启后丢失**：`DriftSettingsRepository` 的 JSON 只读写字号/行距/主题/翻页四项，
  v0.10 新增的字体、段距、首行缩进、页边距、对齐虽然进了 `ReaderSettings`，却从没被持久化——
  重启回到默认值，而且没有任何报错。现在九项全部读写，并补了一条逐字段断言的用例
  （只断言前四项的话，这个 bug 永远不会被测试抓到）。

### Added

- **避头尾（页级，P1）**：分页器在按行装箱时会把「下一页以闭合标点开头」的断点往回挪一行，
  于是 `，。、；：？！）」』》` 与英文对应标点不会再出现在一页的第一行。页面边界仍是行边界，
  所以进度偏移、字号重排、缓存失效这些既有约定都不受影响；`pageCacheVersion` 升到 2 让旧页表自然失效。
  同时修掉一个会让分页抛 `RangeError` 的边界：单行章节（如只有「故事继续。」的短章）曾因行起点去重后
  列表为空而崩到「出了点问题」。
- **听书（TTS，P1）**：阅读页底栏「听书」不再是占位提示。
  - 逐句朗读而不是整章一次读完：暂停/停止立即生效，且每读完一句就给出一个新的字符偏移，
    阅读页据此跟随、进度也能按句保存。
  - `packages/reader` 的 `ttsSegments` 按句末标点切分并让闭合引号跟随（`他说：「走。」` 读成一句），
    超长句子按 80 字硬切，避免个别中文 TTS 引擎读长段时卡住或吞字。
  - `SpeechEngine` 抽象出平台能力，`SystemSpeechEngine` 用 `flutter_tts` 调用系统引擎——
    不打包任何语音模型，遵循 ADR-0007 的「不打包大块资产」。
  - 听书面板：当前句预览、播放/暂停、停止、语速 0.5–2.0；一章读完自动进入下一章继续读。
  - 新增 `flutter_tts 4.2.5`（MIT），已登记进 `THIRD_PARTY.md`。

- **排版设置同步（P1）**：WebDAV 同步现在也带上阅读设置。
  - 与进度/书签/批注不同，设置是**单值**，所以全部设备共用一个
    `modoo_reader/settings.json`，而不是每设备一个文件——否则设备 A 永远看不到 B 的偏好。
  - 冲突判定是纯函数 `SettingsSync.decide`：远端缺文件 → 上传；本地没存过 → 下载；
    payload 相同 → 什么都不做（比较前先按 key 排序，避免 key 顺序造成假冲突）；
    否则比 `_updatedAt`，只有远端严格更新才覆盖本地。
  - 上传时剥掉 `_updatedAt`（它是本地的「何时改的」，不是设置本身），
    下载后重新打时间戳，于是「刚拉下来的设置」不会立刻又被当成本地更新推回去。
  - 拉取成功后阅读页立刻换成新排版，不需要重启：`initialReaderSettingsProvider` 是启动时
    装上的值覆盖，invalidate 它拿不到新数据，所以新增
    `ReaderSettingsController.reload()` 从仓库重读一次。

- **书源：URL 导入与启用开关（P1）**。
  - 导入规则的 FAB 现在先问一句：粘贴 JSON，还是从 URL 拉一份规则文件。两条路径在拿到文本后
    汇到同一个 `_store`，去重与落库逻辑只有一份。
  - URL 只接受 http(s)（`parseRuleUrl`）：规则 URL 是应用自己去取的，`file:` 或 `javascript:`
    会把「导入规则」变成「读本地任意文件」，所以这条校验有单测覆盖。
  - 每条规则右侧加开关。停用不删数据：只把原始 JSON 里的 `enabled` 翻成 `false`，
    这条规则不再显示试抓入口；重新打开即恢复。开关改的是**原始 JSON** 而不是反序列化再序列化
    的模型，规则里本版本不认识的字段因此不会被抹掉。

- **标点挤压（P1）**：中文排版质感的第一半。
  - `，。、；：」』）》` 这些全角标点用 `letterSpacing` 减去半个 `fontSize`，
    把一个全角宽压成半角宽。**不缩小 `fontSize`**：字号一变行盒也跟着变，
    满页逗号的书就会和同一段文字（标点少）分页结果不一致。
  - 挤压以 `TextSpan` 表达，`packages/ui` 的 `readerTextSpan` 是唯一实现：
    分页器测量的就是这棵 span 树，阅读页画的是同一棵，测量与绘制不可能分叉。
  - 开关是 `Flags.punctuationSqueeze` 位（`LayoutSpec.flags` 本来就为此预留），
    因此自动进入 `layoutHash` —— 切换后旧页表失效、重新分页，不会错位。
  - 排版面板新增「标点挤压」开关（默认开），文案说明挤压哪些标点；设置随书库持久化。
  - 测试：`squeezeRuns` 三个用例（覆盖全文、相邻标点合并、开引号不压）、
    `readerTextSpan` 两个用例（开关关闭时保持单 span、开启时半字宽且字号不变）、
    `layoutHash` 变体集合加入 `Flags.punctuationSqueeze`。

- **书源引擎（P1）**：`packages/source_engine` 从「只会解析选择器字符串」补到能真正抓一页。
  - `RuleBookSource` 实现 `BookSource`：搜索 / 目录 / 正文三条路径，`{keyword}` 用
    `Uri.encodeComponent` 展开（空格是 `%20` 而不是表单编码的 `+`）。
  - 选择器三族可用：`@css:`（CSS）、`@regex:`（第 1 个捕获组，可退化为整段）、`@json:`（点路径 + `[n]`）。
    `@js:` **一律拒绝**并抛 `SourceException`——脚本沙箱不存在时，静默返回空结果比报错更糟。
  - 两道安全闸：私有网段（`localhost`/`127.0.0.1`/`10.*`/`192.168.*`/`172.16–31.*`/`169.254.*`/`0.*`/`::1`）
    直接拒绝以防 SSRF；单次响应默认 8 MB 上限。宿主还可传 `allowedHosts` 再收紧。
  - 正文抽取按块级标签保留段落（`<p>`、`<br>` 等），跳过 `script`/`style`。
  - 引擎不碰 `dart:io`：取页由宿主注入 `PageFetcher`，所以它能在纯 Dart 单测里跑。
  - 17 个单测覆盖搜索/目录/正文、私有网段、体积上限、`@js:` 拒绝、JSON 路径。
- **书源导入 UI（P1）**：设置页新增「书源」区块，进入 `SourceRulesPage`。
  - 粘贴一份规则 JSON 或规则数组即可导入，按 `id` 去重后追加；删除按 `id` 过滤重写。
  - 规则以**原始 JSON 文本**存进 `app_settings['source_rules']`：解析归 `modoo_source_engine`，
    data 包不依赖它；解析失败的规则也留着，用户还能改回来。
  - 每条规则可「试抓」：输入关键词走 `RuleBookSource.search`，前 5 条标题用 ` / ` 连接。
    真机已用本机占位站（`http://10.0.2.2:8899/`）端到端验证。
  - `RuleBookSource` 新增 `allowPrivateHosts`（默认 `false`）：只有 debug 构建才放开 loopback，
    生产环境仍然拒绝私有网段——规则指向 `127.0.0.1` 正是恶意导入想做的事。
  - 取页在 app 层（`source_fetcher.dart`，`dart:io` 只在这里），15s 连接超时 + 8 MB 上限。
- **插件 SDK 文档 + 示例插件（P1）**：
  - `docs/plugin-sdk/README.md`：编译期插件的取舍、目录与发现规则、三类能力接口、
    `handlesBinaryContainers` / `rewritesContent` 两个开关的对照表、书源 DSL 与安全闸、
    插件红线清单、提交前自查命令。
  - 新增 `plugins/example_hello`：最小可加载插件（`const` manifest + 只打日志的 `register`），
    带 2 个测试，作为模板；四个格式插件作为各类型的参考实现。

- **WebDAV 同步内核（P1，未接 UI）**：`packages/sync` 从「只有路径规则和冲突函数」补到可用的传输层。
  - `WebDavClient`：只实现 PUT / GET / MKCOL 三个动词，Basic 认证，`SyncException` 区分
    `status` / `network` / `config` 三类失败。**故意不引 WebDAV 包**：需要的动词只有三个，
    为默认关闭的功能引一个依赖不划算。
  - `ProgressDocument` / `ProgressEntry`：每台设备一个 JSON 文件（`progress/<deviceId>.json`），
    条目以**书名**为键——本地行 id 是每台设备各自的，两台设备导入同一本书必须指向同一项。
  - `mergeProgress`：沿用 `resolveProgressConflict`，revision 高者胜；revision 与时间戳都相同时取两边条目的并集
    并让 revision 加一，避免任何一台设备丢掉「我读过这本书」。
  - 集成测试对着真实 WebDAV 服务跑通（MKCOL → PUT → GET → 404 → 重复 MKCOL），
    用环境变量 `MODOO_DAV_URL` 开启，默认跳过，CI 不受影响。
  - 设置页「同步」区块：服务器地址 / 用户名 / 密码 + 「立即同步」，结果用 SnackBar 报「已上传 N 本，下载 M 本，版本 R」。
  - **书签也一起同步**：同一轮里先同步进度、再同步书签（`modoo_reader/bookmarks/<deviceId>.json`）。
    书签的键是 `书名#章#字符偏移`，合并是纯并集——远端没有某条只代表「另一台没存过」，
    不代表本地删了它，所以同步从不删书签。结果行会追加「书签上传 N 条 / 书签下载 M 条」。
    已知限制：`bookmarks` 表只有 `createdAt`，没有 `updatedAt`，因此同一位置两台的备注新旧只能按创建时间判。
  - **批注与划线也一起同步**：同一轮第三段，文档在 `modoo_reader/notes/<deviceId>.json`，
    键是 `书名#章#段落起点`，一条记录同时带 `body` 与 `highlighted`（纯划线就是空正文 + true）。
    结果行追加「批注上传 N 条 / 批注下载 M 条」。笔记同样是纯并集、绝不删。
  - **合并按书进行**：两台设备各自一个文档，如果按文档挑赢家，会整本丢掉另一台设备读过的书；所以取书名并集，
    同一本书比 `updatedAt`（跨设备唯一有意义的信号）。一次合并结果没有变化时不写远端——否则每台设备每次点同步都会把版本号推高。
  - **已知限制**：条目以书名为键，两本同名的书共享一条进度；密码存在应用数据库里（明文），
    换 keystore 需要再加一个插件，留到发布阶段。
- **段落划线（P1）**：「本页批注」面板每段多了一个划线圈按钮，点一下给该段加底色，再点一下取消。
  - 段落的唯一键是 `(bookId, chapterIndex, startOffset)`，所以划线不是新表：`annotations` 加了
    `highlighted` 布尔列（schema v6，旧行默认 false），一段同时可以有「划线」和「批注」。
  - 纯划线（没写正文）再点一次直接删行，避免留一条空批注；有正文的段落只翻转标记。
  - 正文用 `TextSpan` 切段着色而不是给每段套 `WidgetSpan`：span 的排版结果与分页时测量的一致，
    换 `WidgetSpan` 会让行高与缓存页表对不上。
  - 导出 Markdown 时纯划线段落写成 `_（仅划线）_`，不再误报成「没有写正文」。
- **批注与书签导出 Markdown（P1）**：阅读页「批注」面板右上角新增导出按钮，走系统「另存为」把
  批注 + 书签写成一份 Markdown：按章节分组、章节顺序即阅读顺序，每条批注是「> 摘录 + 正文」，
  书签是一行列表项（带备注时追加「— 备注」）。没有批注和书签时按钮禁用，避免导出一张空表。
  - 格式化逻辑是纯函数（`apps/mobile/lib/src/features/reader/notes_markdown.dart`），不碰文件也不碰
    Flutter，4 个测试覆盖分章顺序、多行摘录折行、空历史、章节标题兜底。
  - 多行摘录压成一行并用 ` / ` 连接：块引用里换行会把引用截断成两段。
- **数据备份与恢复（P1）**：设置页新增「数据」区块。
  - 导出：选一个目录，写入 `modoo_reader-backup-<时间戳>/`，内含整库 `modoo_reader.sqlite` 与
    `manifest.json`（格式版本、schema 版本、导出时间、书名数）。整个书库本来就只在一个 SQLite 文件里，
    加一层 zip 只会多一个依赖，所以备份就是「一个文件 + 一份清单」。
  - 导出前先 `PRAGMA wal_checkpoint(TRUNCATE)`：不 checkpoint 就复制，最新写入还在 `-wal` 里，
    备份会静默变成一份旧的库（已有测试覆盖）。
  - 恢复：校验 16 字节 SQLite 头（不是数据库直接拒绝），关闭数据库、把现有库另存为
    `<db>.before-restore-<时间戳>`、替换文件、**删掉 `-wal`/`-shm`**（否则旧日志会回放到新库上），
    然后提示重新打开应用。
  - 新增 `BackupService`（`apps/mobile`）与 3 个测试：导出的副本可独立打开且书名数正确、
    非 SQLite 文件被拒、恢复保留旧库副本。
- **无障碍（P1）**：
  - 阅读页整页合成**一个语义节点**：标签是「章节，第 N / M 页」加本页正文，提示说明双击呼出菜单、
    翻页在操作菜单里，激活即呼出菜单，另挂「上一页 / 下一页」两个自定义动作。三块不可见的点按区域
    对读屏没有意义，单独标注反而更难用。
  - 读屏开启时正文不再套 `SelectionArea`、也不走三区点按：前者会用自己的双击抢走选择工具栏，
    后者会和语义动作各触发一次、把菜单开出又关上。选中复制对读屏用户仍可用 TalkBack 自己的菜单。
  - 书架封面标注为按钮并在多选时带上选中状态；封面左上角那个装饰性首字母与底部进度条都用
    `ExcludeSemantics` 排除，否则 TalkBack 会先念一遍书名首字、再念一个百分比。
  - 溢出菜单的 tooltip 由「排版」改为「更多」——原来的文字对读屏是错标。
  - 新增 `contrastRatio`（`packages/ui`，WCAG 相对亮度）与 `minimumBodyContrast` /
    `minimumLargeTextContrast` 常量；四套主题的前景/次要文字/强调色在测试里断言达到 AA，不靠截图目测。
  - 新增两条 widget 测试：书架语义树（按钮 + 完整标签）与 2 倍系统字体缩放（不得溢出）。
- **M2 书库多选与回收站**：
  - 书架支持**长按进入多选**：点选任意本、全选/取消全选、一次把整批移入回收站；
    选择态下顶部换成专用工具栏，FAB 隐藏，避免误触导入。
  - 新增**回收站页**（书架右上角菜单进入）：列出已删除的书，可单本恢复、单本彻底删除或清空。
    彻底删除会连同章节、书签、批注、阅读进度、页表缓存、阅读会话一起删——外键没有级联，
    所以在一个事务里按依赖顺序删，否则会留下任何查询都看不到的孤儿行。
  - `BookRepository` 新增 `softDeleteMany` / `watchDeleted` / `restore` / `purge`；
    彻底删除同时删掉库文件（文件已被手工删除时不报错）。
- **覆盖式翻页与双指捏合（P0/P1）**：
  - 翻页新增第四档「覆盖」：当前页随手势滑走，下一张从底下露出（被揭开的那页保持不动）。
    位移走 `ValueNotifier` 只重绘变换层，不重建正文；翻页提交后才 `jumpToPage`，跨章时交回原来的
    章节切换逻辑。页面加不透明底色，否则两页文字会叠影。
  - 双指捏合调字号：`pinchFontSize`（`packages/reader`）按两指距离比例缩放并夹到 14–30，
    取整档位——不取整会每帧都触发一次重排。手势在 `PageView` 外层用 `Listener` 观察，因为
    `PageView` 与 `SelectionArea` 已占满手势竞技场，pinch recognizer 抢不过。
- **排版可调（P0）**：排版面板补齐字体（默认 / 衬线 / 等宽，全部走系统已装字体，不打包字体文件，
  ADR-0007）、段距、页边距、对齐（左对齐 / 两端对齐）四个设置，连同原本的字号、行距一起持久化。
  - 分页与绘制现在共用 `readerTextStyle` / `readerTextAlign`（`packages/ui`），字体、字号、行高、
    字距与对齐只有一份来源——以前绘制端写死 `letterSpacing: 0.2` 而测量端用另一份，改设置就可能错位。
  - `LayoutSpec` 增加 `textAlign` 且计入 `layoutHash`，所以改对齐会按预期重建页表。
- **Markdown / HTML 导入（P1）**：
  - 两个新插件 `plugins/format_markdown`、`plugins/format_html`。Markdown 的 ATX 标题（`#`/`##`）
    变成章节；HTML 的 `h1`/`h2` 变成章节；两者都拿不到标题时退回中文「第 N 章 / 第 N 节」正则，
    再不行就整篇当一章。
  - 正文会被**重写成纯文本**再入库：行内标记（`**`、`` ` ``、链接、图片、引用、列表符号、
    `<script>`/`<style>`/`<nav>` 等）全部剥掉。因此库文件与 TXT 走的还是同一条阅读链路，字符偏移、
    书签、批注、搜索、分页缓存都不受影响。
  - 解析器契约再加一个加法成员 `BookFormatParser.rewritesContent`：可读但需要重写正文的格式
    （Markdown/HTML）仍由宿主先做编码嗅探与 UTF-8 转码，再由插件给出正文。
  - Markdown 文档开头的单个 `#` 标题当作书名；HTML 用 `<title>` 作为书名。
- **EPUB 导入（P0）**：
  - 新增第一个**容器格式插件** `plugins/format_epub`：用 `archive` 解压、`html` 解析 XHTML，
    按 OPF 的 spine 顺序抽正文，标题优先取 EPUB3 nav，其次 NCX，最后退回文档首个 `h1/h2/h3/title`。
  - 解析器契约扩了三处（都是加法）：`BookFormatParser.handlesBinaryContainers`（容器格式拿原始
    字节，自己决定正文）、`ImportSink.addText`（插件把正文吐给宿主）、`ImportResult.title`（书名
    来自文件元数据，宿主回退到文件名）。
  - 导入管线的**不变量没变**：容器格式的正文抽出来之后同样写成一份 UTF-8 库文件，字符偏移与磁盘
    一致，所以阅读页、书签、批注、分页缓存全都照旧工作。
  - 文件选择器与导入校验的扩展名改成「注册表里所有解析器声明的扩展名」，以后加格式不用再改 app。
  - 上限：容器 64 MB（防 zip 炸弹）、只抽文本不处理样式与图片，封面与插图留到后续里程碑。
- **M2 阅读统计**：
  - 设置页新增「阅读统计」入口，副标题实时显示今日阅读时长；点进去是统计页：今日 / 近 7 天 /
    连续阅读三张卡片、最近 7 天柱状图（最右是今天）、累计时长与累计字数。
  - 每次退出阅读页记一条会话：只存 `started_at` / `ended_at` / `characters` 原始行（schema v5
    新增 `reading_sessions` 表），今日/近 7 天/连续天数等聚合都在 Dart 里算，所以以后改「一天」
    的定义不需要写迁移。
  - 不到 5 秒的停留不算阅读，不落库——否则每次误点封面都会在统计里留一条。
- **M2 目录抽屉**：
  - 目录改成**从左侧滑出的抽屉**（原来是底部弹层），顶部长书名与「N 章」，下面是章节列表，
    当前章高亮，点一章直接跳过去并收起抽屉——长书在抽屉里滚动比在弹层里舒服。
  - 正文页增加**状态栏内边距**：沉浸模式下首行不再钻到状态栏底下，页高与绘制用同一组 inset。
- **M2 书架封面网格**：
  - 书架从列表改成**封面网格**（双列，按屏幕宽度自适应），点封面进阅读，长按弹出删除。
  - 数据库还没有封面图，封面由书名**确定性生成**（同一书名永远同色，取自 code units 的哈希，
    不用 `String.hashCode`，因为它跨进程不稳定），左下角显示书名首字。
  - 封面底部一条细进度条 + 右下角 `已读章/总章数`，进度来自 `ReadingProgress.chapterIndex`。
  - 网格滚到底部留出 FAB 空间，避免最后一行被浮动按钮压住。
- **M2 本地段评（批注）**：
  - 阅读页「更多」菜单新增**本页批注**与**批注**两项。
  - 本页批注：按段列出当前页的每一段，点一段即可写批注（同一段重复写是修改，不产生重复行），
    已写过的段在列表里显示批注正文并标出。
  - 批注列表：全书范围的批注，显示正文与「章节名 · 原文摘录」，点一条跳回该段，右侧可删除。
  - 数据落在本机 SQLite（schema v4 新增 `annotations` 表，`(bookId, chapterIndex, startOffset)` 唯一），
    **没有后端、没有社交元素**，这是原计划里「段评/章评」在不做服务器前提下的形态。
  - 新增 8 个中英 ARB 键（批注、本页批注、提示、已保存、已删除、空态、编辑、段落序号）。
- **M2 沉浸式阅读界面（参照番茄小说）**：
  - 阅读页不再有常驻 `AppBar`：正文占满全屏，点屏幕中间呼出/收起顶栏与底栏，
    左 30% 上一页、右 30% 下一页。
  - 顶栏：返回、书名章节、`章节/总数 · 百分比`、搜索、更多（添加书签 / 书签列表）。
  - 底栏：进度条（可拖动跳章）+ 百分比 + 四个动作（目录 / 听书 / 主题 / 排版）。
    「听书」目前提示将在 M4 插件 SDK 后提供。
  - 排版面板新增**背景色圆形色块**（纸白 / 米黄 / 夜间 / 纯黑）与**三档翻页**（上下 / 左右 / 无动画），
    底栏的主题按钮可一键循环四个主题。
  - 页表缓存键补上**内容盒尺寸**：`pageCacheHash(spec, pageWidth, pageHeight)`。之前只用
    `layoutHash`，隐藏顶栏/底栏后可用高度变化会复用旧页表，导致整页只剩一行字、页码虚高。
  - 点按改用指针级监听（`Listener` + 8px 滑动阈值），避免 `SelectionArea` 抢走中间点击。
- **M2 搜索与选中复制**：
  - 阅读页支持**长按选中文字**并复制（`SelectionArea`，走系统复制菜单），点按翻页不受影响。
  - **全书搜索**：阅读页搜索面板输入即查，结果按阅读顺序列出（摘录 + 章节 + 章内偏移），
    点一条直接跳到该位置；匹配是字面量、大小写不敏感，空查询不搜索，默认最多 200 条。
  - 搜索实现放在 `modoo_reader_engine`（纯 Dart，`searchBook`），返回 `(chapterIndex, charOffset)`，
    因此跳转复用阅读进度那套坐标，不需要第二套定位逻辑。
  - 新增 4 个中英 ARB 键（搜索、搜索提示、无结果、结果数复数）。
  - 阅读页顶栏改为「搜索 / 目录 / 更多」，书签与排版收进更多菜单，章节标题不再被图标挤掉。
- **M2 书签与预分页**：
  - 书签：阅读页右上角可**添加书签**（可写备注，同一位置重复添加只更新备注），
    **书签列表**列出全文书签（摘录、章节、备注），点一条直接跳回该位置，右侧删除按钮移除；
    `Bookmark` 以 `(chapterIndex, charOffset)` 定位，摘录只用于展示。
  - 章节预分页：翻页停止 700ms 后预排下一章的页表并写入缓存，跨章切换不再看到加载圈。
    Flutter 没有公开的 idle 回调 API，因此用「停止翻页后防抖」代替计划里的 `scheduleIdleCallback`。
  - Drift schema **v3**：新增 `bookmarks`（`bookId + chapterIndex + charOffset` 唯一），迁移只追加分支。
  - 新增 7 个中英 ARB 键（书签列表、添加书签、已添加、已删除、备注提示、空态、保存）。
  - 修复：`PageView` 在换章后首次渲染时控制器还没有 clients，导致页码显示正确但停在首页——
    改为在换页后的下一帧再 `jumpToPage`。
  - 测试：书签按阅读顺序列出、删除、同位置重复添加只更新备注；schema v3 六张表。
- **M2 分页阅读**：
  - 阅读页从滚动改为**分页**：`PageView` + 左右点按翻页（左/右 30% 区域），页脚显示页码，
    末页自动进入下一章，首章末页可翻到下一章；`PageView` 的滑动与「无动画」两种翻页模式可在排版面板切换。
  - 分页引擎 `TextPainterLayoutEngine`（`packages/ui`）：用 `computeLineMetrics` 逐行测量、
    按页高贪心装箱，并把段距算进行盒；产出「字符偏移区间」而不是渲染结果，因此与字号/字体无关的层
    可以复用同一套坐标（ADR-0002）。
  - 页表缓存：新增 `page_layouts` 表（`bookId + chapterIndex + layoutHash` 唯一），命中直接复用，
    `layoutHash` 任一排版字段变化即换一套缓存；`deleteOlderThan` / `deleteForBook` 用于清理。
  - 排版设置持久化：字号、行距、主题、翻页模式写入 `app_settings`，冷启动第一帧就用上次的设置；
    `ReaderSettings.normalized()` 把越界值夹回 14–30 / 1.2–2.4。
  - **改字号保持阅读位置**：重排前记录当前页起始字符偏移，重排后定位到包含该偏移的页。
  - Drift schema **v2**：新增 `page_layouts`、`app_settings`，`onUpgrade` 只追加分支。
  - 新增 3 个中英 ARB 键：翻页 / 滑动 / 无动画。
  - 测试：分页引擎（连续性、覆盖全文、字号变大页数变多、2 万字符单章 < 300ms）、
    `pageIndexForOffset` 边界、页表读写与覆盖、设置往返与夹取、widget 测试补上新 provider override。
- **M1 导入与最小阅读闭环**：
  - 书架上真实数据：列表（格式、章节数）、导入进度遮罩、长按菜单删除（软删除，文件保留）、
    点击进入阅读页；空态与 FAB 都能触发导入。
  - 导入管线：系统文件选择器（`file_picker`）→ 编码探测 → 一次性转码为 UTF-8 副本写入
    `<应用支持目录>/library/` → 插件解析章节 → 一本书 + 全部章节在事务里落库。
    GBK / GB2312 文件可直接导入（ADR-0011）。
  - 阅读页 v1：上下滚动、章节标题、上一章 / 下一章、章节目录（底部抽屉，`DraggableScrollableSheet`）、
    字号（14–30）与行距（1.2–2.4）滑杆、阅读位置持久化并在下次打开时恢复。
  - `modoo_core` 新增 `detectEncoding` / `decodeText`（UTF-8 / UTF-16LE / UTF-16BE / GBK），
    检测永不抛异常，畸形字节降级为替换字符。
  - `ChapterRepository.replaceAll`：导入与重导入在单个事务内整体替换章节。
  - 新增 12 个中英 ARB 键（导入进度、导入成功、四类导入失败、删除确认、目录、阅读设置等）。
- **M0 骨架**：Dart pub workspace + 12 个包（`apps/mobile`、`packages/*` 10 个、`plugins/format_txt`），
  根 `pubspec.yaml` 单一 lockfile，`flutter pub get` 一次装齐。
- **`modoo_reader_engine`**：`ChapterSplitter`（中文章节标题识别、序章、无标题兜底）、
  `LayoutSpec` + FNV-1a `layoutHash`（排版字段任一变化即换缓存）、`TextLayoutEngine` 分页契约。
- **`modoo_domain`**：`Book` / `Chapter` / `ReadingProgress`（freezed），以及
  `BookRepository` / `ChapterRepository` / `ProgressRepository` 三个接口。
- **`modoo_data`**：Drift schema v1（`books` / `chapters` / `progress_rows`），导入、软删除、
  最近阅读排序、进度 `revision` 单调自增；迁移策略留好「只能追加」的骨架。
- **`modoo_plugin_api` 0.1.0**：`ModooPlugin` / `PluginManifest` / `PluginSetting`、
  `BookFormatParser` + `FileHandle` / `ImportSink`（不暴露文件路径）、`TtsEngine`、`SyncBackend`。
- **`modoo_plugin_host`**：版本约束解析（`^x.y.z`、比较符、`any`）、插件注册表与状态机
  （`active` / `incompatible` / `failed`），单个插件失败不影响其他插件。
- **`modoo_source_engine`**：书源规则模型与选择器表达式（`@css:` / `@json:` / `@regex:` / `@js:`），
  `@js:` 标记为需要沙箱。**不包含任何具体书源。**
- **`modoo_sync`**：进度冲突裁决（`revision` 优先、时间戳仅 tie-break）、WebDAV 路径规范。
- **`modoo_l10n`**：中英双语 ARB，`context.l10n` 扩展。
- **`modoo_ui`**：四套阅读主题（纸白 / 羊皮 / 夜间 / 纯黑）、间距与圆角 token、空态与分组标题组件。
- **`modoo_format_txt`**：TXT 格式插件（流式 UTF-8 解码、章节目录、按偏移取章、取消支持）。
- **App 壳**：启动时装配数据库与插件注册表；书架空态、主题切换两个页面。
- **工具链**：`tool/tasks.dart`（`gen` / `format` / `analyze` / `test` / `check` / `build:apk`）、
  `tool/gen_registry.dart`、`tool/new_plugin.dart`、`tool/check.ps1`。
- **CI**：`.github/workflows/ci.yml`，Ubuntu + Flutter 3.44.4，锁死「生成物已提交」。
- **文档**：开发计划、代码规范、GitHub 推送规则、`AGENTS.md`、ADR 索引与首批决策记录。

### Changed

- 命令面由 melos 改为 `dart run tool/tasks.dart <task>`：melos 8 要求 `cli_util ^0.5`，
  与 `drift_dev` 需要的 `cli_util ^0.4` 冲突，且 `--` 之后的参数在 Windows 容易被吞。
- 依赖固定为 `flutter_riverpod 3.3.x` + `riverpod_annotation 4.x` + `riverpod_generator >=4.0.3 <4.0.9`，
  上界是为了与 `freezed 3.x`（analyzer < 11）共存，升级时两个生成器必须同 PR 处理。
- Android 侧固定 `AGP 8.13.1` + `android.builtInKotlin=false` + `kotlin.incremental=false`：
  AGP 9 的 built-in Kotlin 与 `file_picker` / `flutter_plugin_android_lifecycle` 组合无法构建；
  Kotlin 2.3 在本机无法关闭增量缓存，故关掉增量编译（只影响插件模块的编译速度）。
- TXT 章节偏移改为「标题行之后」：章节正文不再包含标题行，阅读页不会把标题显示两遍。
  M1 之前导入的书记录仍按旧规则，重新导入即可。

### Known limitations

- 全书搜索在 UI isolate 上同步扫描：几 MB 的 TXT 会有可感知卡顿（大书应挪到 isolate，见 M3 之后）。
- 段首缩进尚未开放：它需要分页引擎在段首留白，属分页核心区，单独排期；其余排版项（字体、段距、
  页边距、对齐）已可调。
- 避头尾只做到**页级**：页面第一行不会是闭合标点，但行中间的换行仍可能以标点开头——
  彻底解决要改成按行渲染（行首悬挂）或 word-joiner 预处理 + 偏移映射。
- 划线是**段落粒度**：Flutter 3.44 的 `SelectableRegionState` 没有公开 `getSelectedContent()`，
  拿不到任意选区的文本。
- 预分页只预排**下一章**，且要等翻页停止 700ms；快速连翻仍可能看到一次加载。
- TXT 仅支持 UTF-8 / UTF-16 / GBK(GB2312 范围)；GB18030 四字节区与 Big5 尚未覆盖。
- 同步以**书名**为键：同名书共用一条进度；密码明文存在应用库（尚未进 keystore）。
- 听书只有前台朗读，没有音色选择、定时关闭、后台播放与锁屏控制。
- 书架不支持重命名、自定义封面、排序自定义；回收站没有「保留 30 天自动清理」。
- 桌面端**不在本计划范围内**（2026-11-29 决定）：等 Android 端开发完全后再考虑；
  Web 端未做。
- 数据库 schema v6（`annotations.highlighted`）随本版冻结。
