# ADR-0012：plugin_api 1.0 冻结；设置以数据声明

- 状态：已接受
- 日期：2026-12-13
- 影响：`packages/plugin_api`、`packages/plugin_host`、`plugins/*`、`docs/plugin-sdk/`

## 背景

`plugin_api` 从 M0 起一直是 `0.1.0`：接口够用（`ModooPlugin`、`PluginManifest`、
`BookFormatParser`、`TtsEngine`、`SyncBackend`），但有两个现实问题。

1. **插件作者不知道能依赖什么**。0.x 版本号意味着「随时会改」，示例插件把
   `sdkConstraint: '>=0.1.0 <1.0.0'` 抄成字面量，契约一升级就会静默变成「不兼容」。
2. **插件没有配置通道**。`PluginContext.readSetting` 早就存在，但宿主从来没把设置传进去，
   也没有任何界面能改——插件作者只能写死参数或让用户编译时改代码。

## 决策

### 1. 契约版本定为 1.0.0

`ModooPluginApi.version = '1.0.0'`、`versionRange = '>=1.0.0 <2.0.0'`，`plugin_api` 包版本同步
`1.0.0`。1.0.0 的内容等于 0.1.0 的接口加上本 ADR 第 2 条的设置助手。

从 1.0.0 起，**只做加法**：新增接口、新增可选字段、新增设置类型可以发 1.x；删除、改签名、
改语义必须等到 2.0 并另写 ADR（与 `docs/CODE_STYLE.md` §9 一致）。

### 2. 设置是数据，由宿主渲染

插件在 `manifest.settings` 里声明 `PluginSetting` 列表（`BoolSetting` / `IntSetting` /
`SelectSetting` / `TextSetting`），宿主按类型渲染控件，值存进 `app_settings['plugin_settings']`
的 `{pluginId: {settingId: value}}`。

两条关键性质由 `resolvePluginSettings`（`plugin_api`）保证，插件与应用共用同一份实现：

- **不可读越权**：宿主给每个插件一份只含自己设置、且已合并默认值的视图，`readSetting` 读不到别人的键。
- **坏值不炸**：未知键被丢弃，类型不对或越界的值回落默认值。插件改字段名、删字段都不需要迁移。

设置在 `register` 之前读一次，作为本进程的快照；改动下次启动生效。这一点写进了 SDK 文档，
避免插件作者误以为能实时刷新。

## 后果

正面：

- 插件作者有了稳定的目标版本，`ModooPluginApi.versionRange` 可以直接引用，不再抄字面量。
- 加一个设置只需要改 manifest，不动宿主代码、不写 UI、不写迁移。
- 设置的存储与阅读偏好共用一行 JSON，备份/恢复与 WebDAV 同步天然覆盖它。

负面：

- 1.0.0 的冻结意味着我们不能再「顺手」改接口；M5 之前如果发现设计缺陷，只能加新接口而不能改旧的。
- 设置没有实时生效通道。真需要热更新（比如 TTS 语速）就得在 2.0 增加一个「设置变更通知」，
  现在明确不做。
- 自动渲染的控件样式受宿主主题约束，插件无法定制——这是刻意的取舍（插件没有 UI 位置）。

## 替代方案

| 方案 | 放弃原因 |
| --- | --- |
| 保持 0.x，等 M5 再定 1.0 | 插件作者无法判断稳定性，示例插件继续教人抄字面量范围 |
| 插件自己写设置界面（注入 `Widget` 回调） | 破坏「插件无 UI、无 `BuildContext`」的硬规则，且 Flutter 类型会漏进 `plugin_api` |
| 设置存独立表 | 备份/恢复/同步都要多一条路径，收益不足以抵消 |
| 用 `Map<String, dynamic>` 传设置、不做类型校验 | 脏值会一路传到业务代码，插件作者被迫自己防御 |

## 复审条件

- 出现必须破坏性修改的插件接口（届时按 2.0 流程另写 ADR）；
- 有插件确实需要在运行期响应设置变化（届时设计设置变更通知，而不是让插件轮询）。
