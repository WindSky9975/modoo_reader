# modoo_reader 插件 SDK

> 面向**插件作者**。想给主程序提 PR 的人看 [CONTRIBUTING.md](../../CONTRIBUTING.md)，
> 写应用代码的人看 [CODE_STYLE.md](../CODE_STYLE.md)。
> 这里回答一个问题：**怎么给 modoo_reader 加一种能力，而不用改它的内核。**

---

## 0. 一句话

插件是**编译进 app 的 Dart 包**，靠一个生成的注册表在启动时装配。没有运行时下载、没有动态加载、
没有反射——Flutter 的 AOT 编译不允许那些东西（见 [ADR-0001](../adr/0001-compile-time-plugins.md)）。

代价你从第一天就要接受：**用户装不上第三方插件**，只有随 app 发布或自行编译的插件。
换来的是：零安全模型复杂度、零版本错配、可以直接被 tree-shaking 与混淆。

---

## 1. 三类能力

| 能力接口 | 包 | 用来做什么 | 现有实现 |
| --- | --- | --- | --- |
| `BookFormatParser` | `plugin_api` | 把一种文件格式解析成章节 | `format_txt` / `format_epub` / `format_markdown` / `format_html` |
| `TtsEngine` | `plugin_api` | 把文本读出来 | 暂无（M4 之后） |
| `SyncBackend` | `plugin_api` | 同步后端 | 暂未开放，WebDAV 在 `packages/sync` 里直连 |

新增**一类**能力（比如「词典」）属于内核变更：先写 ADR，再加接口。

---

## 2. 目录与发现规则

```
plugins/
  format_fb2/
    pubspec.yaml          # 依赖 modoo_plugin_api（只能依赖它）
    lib/
      modoo_format_fb2.dart   # 导出 createPlugin()
      src/fb2_parser.dart
    test/
```

宿主通过约定发现插件，`dart run tool/tasks.dart gen` 扫描 `plugins/*`：

1. 包名以 `modoo_` 开头，目录名不带前缀（`plugins/format_fb2` → `modoo_format_fb2`）；
2. `lib/<包名>.dart` 里存在顶层函数 `ModooPlugin createPlugin()`；
3. 该包只依赖 `modoo_plugin_api`（不依赖 `modoo_core`、`modoo_data`、`modoo_ui`）。

生成物是 `apps/mobile/lib/src/plugins/registry.g.dart` 里的 `buildPluginRegistry()`，
**它由脚本生成，不要手改**；也是全仓库唯一允许 import `plugins/*` 的文件。

---

## 3. 最小插件

```dart
// plugins/example_hello/lib/modoo_example_hello.dart
import 'package:modoo_plugin_api/modoo_plugin_api.dart';

final class HelloPlugin implements ModooPlugin {
  const HelloPlugin();

  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'modoo.example.hello',
    name: 'Hello',
    version: '0.1.0',
    sdkConstraint: ModooPluginApi.versionRange,
  );

  @override
  Future<void> register(PluginContext context) async {
    context.log('hello plugin registered');
  }
}

ModooPlugin createPlugin() => const HelloPlugin();
```

三条硬要求：

- `manifest` 必须是 `const`：宿主在 `register` 之前就要展示它，注册失败也能显示。
- `register` 里**不要做慢 I/O**：它在启动路径上，且失败会把这个插件标成 `failed`。
- `manifest.id` 用反域名式并**永久稳定**：用户的设置按 id 存，改 id 等于丢设置。
- `sdkConstraint` 写 `ModooPluginApi.versionRange`，不要抄字面量：抄下来的范围会在契约升级那天
  静默变成「不兼容」。

---

## 3.5 设置：声明，而不是画界面

插件不写设置界面。你在 `manifest.settings` 里声明有哪些设置，宿主按类型自动渲染成开关、滑杆、
分段按钮或输入框（`apps/mobile/lib/src/features/plugins/plugins_page.dart`）。

```dart
settings: const <PluginSetting>[
  BoolSetting(id: 'verbose', label: 'Log on every page turn'),
  IntSetting(id: 'maxChars', label: 'Characters per segment', min: 20, max: 200, defaultValue: 80),
  SelectSetting(
    id: 'greeting',
    label: 'Greeting',
    options: <SelectOption>[
      SelectOption(value: 'formal', label: 'Hello'),
      SelectOption(value: 'casual', label: 'Hi'),
    ],
  ),
  TextSetting(id: 'nick', label: 'Nickname'),
],
```

| 类型 | 控件 | 没设置时的值 |
| --- | --- | --- |
| `BoolSetting` | 开关 | `defaultValue`（必填，默认 `false`） |
| `IntSetting` | 滑杆 | `defaultValue`，缺省 `min`；越界会被夹回区间 |
| `SelectSetting` | 分段按钮 | `defaultValue`，不在 `options` 里则取第一个 |
| `TextSetting` | 输入框 | `defaultValue ?? ''` |

读法只有一种：`context.readSetting('maxChars')`，返回**已合并默认值**的当前值，且**只能读自己的**设置
（宿主给每个插件一份隔离的视图，`resolvePluginSettings` 负责丢弃未知键、把类型或范围不对的值回落成
默认值）。所以改字段名、删字段都不需要写迁移：旧值会被安全忽略。

两条约定：

- `id` 一旦发布就不要改：它是存储键。
- 设置在**下次启动**生效——宿主在 `register` 之前读一次设置，`readSetting` 返回的是那次快照，
  没有实时刷新。所以别把设置值缓存成「以后可能变化」的状态：它就是本进程的常量。

---

## 4. 写一个格式插件

```dart
final class Fb2FormatParser implements BookFormatParser {
  @override
  String get formatId => 'fb2';

  @override
  String get displayName => 'FictionBook';

  @override
  Set<String> get extensions => <String>{'.fb2'};

  @override
  Future<ProbeResult> probe(FileHandle file) async { ... }

  @override
  Future<ImportResult> import(FileHandle file, ImportSink sink) async { ... }
}
```

### 4.1 两个开关决定你拿到什么

| 你的格式 | 覆写 | 宿主给你 | 你负责 |
| --- | --- | --- | --- |
| 纯文本（TXT） | 都不覆写 | 已嗅探编码、转成 UTF-8 的副本 | 切章 |
| 带标记的文本（Markdown / HTML） | `rewritesContent => true` | 同上（转码后的文本） | 去标记、切章，并把**你产出的文本**交给 `sink.addText` |
| 二进制容器（EPUB / CBZ） | `handlesBinaryContainers => true` | **原始字节** | 自己解包、抽正文、`sink.addText` |

`import` 结束后宿主会让磁盘上的库文件**等于 `sink.addText` 拼起来的内容**，章节的
`startOffset`/`endOffset` 必须索引这份文本。这是整个阅读层的地基：进度、书签、批注都是字符偏移
（[ADR-0002](../adr/0002-char-offset-as-truth.md)）。写错偏移，用户翻页就会错位。

### 4.2 章节正文不要包含标题行

阅读页已经把章节标题显示在顶部。正文里再放一行标题，读者会看到两遍。

### 4.3 失败要抛，不要静默

文件损坏、缺少必需条目（EPUB 的 `container.xml`）、超出体积上限——抛明确异常（`FormatException`
或 `UnsupportedError`）。宿主会删掉半成品并提示用户；静默返回空章节只会让用户看到一本空书。

### 4.4 测试四件事

1. **正常**：真实样本（自己构造，别放受版权保护的书）。
2. **损坏**：截断的 zip、缺字段的 XML。
3. **超大**：超过自身上限时抛异常（防 zip 炸弹）。
4. **边界编码**：多字节字符跨缓冲区边界时不能切坏（流式 `utf8.decoder`）。

参考实现：`plugins/format_epub/test/epub_parser_test.dart` 用 `ZipEncoder` 在内存里造书，
不发网络请求、不落临时文件。

---

## 5. 书源引擎（规则 DSL）

书源**不是插件**，是用户导入的 JSON 数据。项目**不内置任何书源**，也不提供抓取正版内容的示例
（[ADR-0006](../adr/0006-no-bundled-book-sources.md)）。

```json
{
  "id": "example.rule",
  "name": "示例",
  "baseUrl": "https://example.com",
  "searchUrl": "https://example.com/search?q={keyword}&page={page}",
  "outlineSelector": "@css:#list a",
  "chapterTextSelector": "@css:#content"
}
```

### 5.1 选择器

| 前缀 | 语义 | 例子 |
| --- | --- | --- |
| `@css:` | CSS 选择器，取元素 | `@css:#list a` |
| `@regex:` | 正则，取第 1 个捕获组（没有则整段） | `@regex:<p>(.*?)</p>` |
| `@json:` | 点路径 + `[n]` 索引，只用于 JSON 搜索三件套 | `@json:data.list[0].name` |
| `@js:` | 脚本，**当前一律拒绝** | — |

搜索页返回 JSON 时，`outlineSelector` 读不了它。这种规则改用三个可选字段：

```json
{
  "searchListSelector": "@json:data.list",
  "searchTitleSelector": "@json:title",
  "searchUrlSelector": "@json:link"
}
```

三者**必须同时给出**（只给一部分会在导入时被拒绝），且都要用 `@json:` 前缀。引擎按
`searchListSelector` 找到数组，逐项读标题与链接；相对链接按搜索 URL 解析成绝对地址。
标题为空的项跳过，有标题却没有链接的项直接报错——静默丢书比报错更难查。

`@js:` 会被引擎在构造时拒绝（`SourceException`），因为脚本沙箱还没实现。让它「静默返回空结果」
比直接报错更糟糕：用户会以为站点挂了。

### 5.2 引擎做了什么、没做什么

做了：展开 URL 模板（`{keyword}` 用 `encodeComponent`，空格是 `%20`）、发请求（由宿主注入的
`PageFetcher`，引擎本身不碰 `dart:io`）、跑选择器、把元素变成 `SearchResult` / `BookOutline` /
纯文本正文（块级标签保留段落）。

没做：缓存、重试、并发、登录、验证码、反爬绕过。**不做反爬绕过是产品决定**：它是工具，不是爬虫。

### 5.3 两道安全闸

- **私有网段拒绝**：`localhost`、`127.0.0.1`、`10.*`、`192.168.*`、`172.16–31.*`、`169.254.*`、
  `0.*`、`::1` 一律拒绝，防止一条规则把客户端指向内网（SSRF）。
- **体积上限**：单次响应默认 8 MB（`RuleBookSource.maxDocumentBytes`），超了直接失败。

宿主还可以传 `allowedHosts`，只允许规则自己 `baseUrl` 的主机被访问。

### 5.4 调试一条规则

应用里「设置 → 书源」每条规则右侧有个 🐞 按钮，进去可以按关键词逐步走
**搜索 → 目录 → 正文**。每一步都显示：

- 实际请求的 URL（含 `{keyword}` 展开后的样子）
- 响应字符数与耗时
- 响应开头若干字符

这一步的价值在于把「没结果」拆成三种情况：页面没取到（错误卡片）、页面取到了但选择器没命中
（结果为空但请求正常）、命中的元素没有 `href`（报错点名是哪个标题）。面板复用
`RuleBookSource` 本身，所以调试时的行为与阅读时完全一致。

一个可直接导入的样例见 [`samples/example-source.json`](samples/example-source.json)
（指向 `example.com`，`enabled: false`，只用于看字段形状）。

---

## 6. 插件里的红线

| 禁止 | 原因 |
| --- | --- |
| import `modoo_core` / `modoo_data` / `modoo_ui` | 依赖倒置，插件就无法独立发布 |
| import `dart:io`（除容器格式读文件句柄） | Web 端构建会炸 |
| 用 `BuildContext`、弹 UI | 插件没有 UI 位置，交互由宿主决定 |
| 全局可变状态 | 重进页面会看到上本书的内容 |
| 在 `register` 里发网络请求 | 拖慢冷启动，且失败不可恢复 |
| 内置书源、指向正版平台的抓取规则 | 法律底线（AGENTS.md 第 9 条） |

---

## 7. 提交前自查

```bash
dart run tool/tasks.dart gen          # 注册表要跟着你的插件更新
dart test plugins/<你的插件>
dart run tool/tasks.dart check        # format + analyze + 全部测试
```

PR 里请写清：格式规范出处、样本从哪来（自制 / 公有领域）、`probe` 的判定依据、
以及你在 `import` 里如何处理**超长段落**与**超大文件**。

---

## 8. 现有插件可以当模板

| 插件 | 值得看什么 |
| --- | --- |
| `plugins/format_txt` | 最小的纯文本插件：切章正则、流式解码 |
| `plugins/format_epub` | 二进制容器：zip 解包、OPF/NCX 解析、偏移拼接 |
| `plugins/format_markdown` | `rewritesContent`：去标记后重新产出正文 |
| `plugins/format_html` | DOM 遍历、按 `h1/h2` 分章、跳过 `script/style` |
