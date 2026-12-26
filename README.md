# modoo_reader · 墨读

一个 **本地优先** 的开源中文小说阅读器。Flutter 编写，当前只做 Android；**不内置任何书源**，只做一个干净的阅读工具。

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Status](https://img.shields.io/badge/status-v0.2.1-yellow)

> 当前状态：**v0.2.1 已发布**。导入、分页阅读、排版、标注、听书、WebDAV 同步、书源规则都已可用，
> `dart run tool/tasks.dart check` 全绿，真机（Pixel_3a / Android 15）逐项验证过。
> 桌面端与 Web 端**不在当前计划内**：先把 Android 做扎实。

![书架](docs/screenshots/01-shelf.png)

| 阅读 | 排版 |
| --- | --- |
| ![阅读页](docs/screenshots/02-reader.png) | ![排版面板](docs/screenshots/03-layout.png) |

## 为什么做这个

主流阅读器要么闭源、要么夹带书城与广告、要么排版粗糙。这个项目只解决三件事：**本地书籍导入顺畅**、**中文排版好看**、**阅读界面安静**。

## 能力

| 能力 | 说明 |
| --- | --- |
| 本地导入 | TXT（UTF-8 / UTF-16 / GBK 自动探测，转成 UTF-8 副本再入库）、EPUB 2/3、Markdown、HTML |
| 阅读页 | 分页与滚动两种模式；四种翻页（上下 / 左右 / 覆盖 / 无动画）；目录抽屉、进度滑杆、书名页脚 |
| 中文排版 | 标点挤压（收尾标点压半字）、页级避头尾、字号 14–30 / 行距 / 段距 / 页边距可调、左对齐与两端对齐、三种字族 |
| 主题 | 纸白、米黄、夜间、纯黑；正文对比度按 WCAG AA 校验 |
| 标注 | 书签（带备注）、段落级批注、段落划线、按章导出 Markdown |
| 听书 | 系统 TTS 逐句朗读，暂停 / 停止 / 0.5–2.0 语速，读到章末自动续下一章，阅读页跟随朗读位置；支持后台/锁屏播放、通知栏控制与 15/30/60 分钟定时关闭 |
| 搜索 | 全书检索、结果带上下文、点击跳转 |
| 统计 | 今日 / 近 7 天 / 累计阅读时长与字数、连续天数 |
| 同步 | 仅 WebDAV：进度、书签、批注、排版设置四段，纯并集合并（同步从不删数据） |
| 书源 | 规则是数据（JSON），支持 `@css:` / `@json:` / `@regex:` 选择器，粘贴或 URL 导入，可单独启用/停用，带调试面板（请求 URL、响应预览与耗时）；**不内置任何规则** |
| 插件 | 编译期插件 SDK 1.0；插件在 manifest 声明设置后由插件页自动渲染；内置格式解析插件与示例插件（Hello / TTS） |
| 数据 | 导出整库备份 / 恢复；回收站 + 永久删除 |
| 无障碍 | TalkBack 整页语义节点 + 上/下一页动作、2 倍字体缩放、装饰元素排除语义 |

不做：书城、推荐流、签到金币、广告、遥测上报、社交段评。

## 安装

从 [Releases](https://github.com/WindSky9975/modoo_reader/releases) 下载对应架构的 APK
（`arm64-v8a` 覆盖绝大多数手机，`armeabi-v7a` 给老设备，`x86_64` 给模拟器）：

```bash
adb install -r app-arm64-v8a-release.apk
```

要求 Android 7.0（API 24）以上。不想装 APK 可以直接 `flutter run --release`。

## 文档

- [开发计划](docs/DEVELOPMENT_PLAN.md) —— 需求矩阵、架构、里程碑、风险登记册
- [代码规范](docs/CODE_STYLE.md) —— 分层与依赖、命名、Riverpod / Drift / 插件规范、测试与提交规则
- [发布流程](docs/RELEASING.md) —— 签名、版本号、打标签与回滚
- [GitHub 推送规则](docs/GIT_WORKFLOW.md) —— 分支模型、分支保护、PR 与 squash、tag 与发版、常见 Git 报错处置
- [架构决策记录](docs/adr/README.md) —— 为什么是编译期插件、为什么只存字符偏移、为什么只支持 WebDAV
- [插件 SDK](docs/plugin-sdk/README.md) —— 能力接口、manifest 字段、选择器语法
- [AGENTS.md](AGENTS.md) —— 给 AI 编码代理与新贡献者的操作手册（硬规则、任务配方、常见陷阱）
- [CONTRIBUTING.md](CONTRIBUTING.md) · [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) · [SECURITY.md](SECURITY.md)
- [THIRD_PARTY.md](THIRD_PARTY.md) · [CHANGELOG.md](CHANGELOG.md)

遇到冲突时的优先级：**代码规范 > AGENTS.md > GitHub 推送规则 > 计划**。

## 开发

环境要求：Flutter 3.44.4（stable）、Dart 3.12.2、JDK 17、Android SDK（`minSdk 24`，构建 APK 才需要）。

```bash
flutter pub get                                  # 安装全部包依赖（仓库根执行一次）
dart run tool/tasks.dart gen                     # 代码生成（模型 / 数据表 / ARB / 插件注册表）
dart run tool/tasks.dart check                   # 提交前总检查：format + analyze + test
dart run tool/tasks.dart build:apk               # 构建 APK（需先装 Android SDK）
flutter build apk --release --split-per-abi      # 出发布包（按 ABI 拆分，体积 21 MB 左右）
```

仓库是 **Dart pub workspace**，不是 melos：根 `pubspec.yaml` 的 `workspace:` 列出全部包，全仓只有一个 `pubspec.lock`。

实测数据（Pixel_3a_API_36，release 包）：冷启动 1.2–1.9 s，常驻 PSS ≈ 100 MB，arm64 APK 21.1 MB。

## 参与贡献

先读 [CONTRIBUTING.md](CONTRIBUTING.md) 与 [docs/CODE_STYLE.md](docs/CODE_STYLE.md)。提交信息用 Conventional Commits，一个 PR 只做一件事且不超过 400 行。

**不接受**内置书源、抓取正版平台内容的 PR。安全问题请走私密渠道，见 [SECURITY.md](SECURITY.md)。

## 法律声明

本项目是**阅读工具**，不提供、不托管、不分发任何书籍内容，也不内置任何书源规则。请仅导入你合法拥有的书籍文件。因使用本项目产生的版权纠纷由使用者自行承担。

## 许可证

[MIT](LICENSE) © 2026 WindSky9975
