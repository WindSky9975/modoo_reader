# 发布流程

> 目标读者：维护者。贡献者不需要读这个文件，看 [CONTRIBUTING.md](../CONTRIBUTING.md) 就够了。
> 里程碑与验收见 [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) §5.3。

---

## 1. 版本号约定

- `pubspec.yaml` 的 `version` 是唯一真相：`0.1.0+1` = 版本名 `0.1.0`、构建号 `1`。
- Git 标签带上 `v` 前缀：`v0.1.0`。**标签与 pubspec 不一致时 `Release` 工作流会直接失败**，
  这是故意的——线上装过的包版本号错了比构建失败更难收拾。
- 每次发布构建号 `+N` 递增，版本名按 SemVer：`0.x` 期间允许破坏性变更，但要写进 `CHANGELOG.md` 的「Changed」。

## 2. 签名

签名密钥不能进仓库，也**不能换**：换了以后已安装的用户无法升级，只能卸载重装。

### 2.1 一次性创建

```bash
keytool -genkey -v -keystore apps/mobile/android/keystore/modoo-release.jks \
    -keyalg RSA -keysize 2048 -validity 10000 -alias modoo
```

`keytool` 会问密钥库口令、密钥口令和一段身份信息。口令建议存进密码管理器；
密钥库与 `key.properties` 都已被 `.gitignore` 排除，`git status` 里不该出现它们。

### 2.2 本地配置

```bash
cp apps/mobile/android/key.properties.example apps/mobile/android/key.properties
```

把 `storePassword` / `keyPassword` 填成真实口令。`storeFile` 相对于
`apps/mobile/android` 解析，默认指向 `../../keystore/modoo-release.jks`（即 `apps/mobile/keystore/`）。

**没有 `key.properties` 时构建不会失败**：`build.gradle.kts` 会退回 debug 签名并照常产出 APK。
这条退路是给贡献者和冒烟测试用的；对外分发前请确认下面第 5 节的签名检查。

### 2.3 CI 配置

在仓库 Settings → Secrets and variables → Actions 里加四个 secret：

| Secret | 内容 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 modoo-release.jks` 的输出 |
| `ANDROID_KEYSTORE_PASSWORD` | 密钥库口令 |
| `ANDROID_KEY_ALIAS` | `modoo` |
| `ANDROID_KEY_PASSWORD` | 密钥口令 |

缺 `ANDROID_KEYSTORE_BASE64` 时工作流会在构建日志里打一条 warning，产出的 APK 用 debug 密钥签名，
Release 说明里也会写明「仅供试用」。**这种包不要发给用户**。

## 3. 本地出包

```bash
flutter build apk --release            # 单 APK，体积预算 25 MB
flutter build appbundle --release      # 要上 Google Play 时用这个
```

产物在 `apps/mobile/build/app/outputs/flutter-apk/app-release.apk`。
`--release` 默认开启 R8 压缩与资源收缩（`apps/mobile/android/app/build.gradle.kts`），
调试时改用 `--debug`，那个包不压缩、体积大得多，性能数字也不可比。

体积超预算时按顺序排查：新依赖（`flutter pub deps --style=compact` 看传递依赖）→
图片/字体资源（本项目不打包字体，见 ADR-0007）→ 原生库（`unzip -l app-release.apk` 看 `lib/` 下各 ABI）。

## 4. 发一个版本

```bash
# 1. 改版本号
#    apps/mobile/pubspec.yaml: version: 0.1.0+2

# 2. 写 CHANGELOG.md 的发布段（从 Unreleased 里迁出来）

# 3. 验证
dart run tool/tasks.dart check

# 4. 提交并打标签
git commit -am "chore(release): 0.1.0"
git tag v0.1.0
git push origin main --tags
```

标签推上去后 `Release` 工作流会：校验版本号 → `gen` 生成物比对 → format/analyze/test →
（有密钥时）签名 → 构建 APK → 卡 25 MB 预算 → 上传产物 → 建 Draft 之外的正规 Release。
跑完在 Actions 里确认 `Report the size budget` 那一步的数字，并核对 Release 说明里的签名一行。

## 5. 发布前检查清单

- [ ] `dart run tool/tasks.dart check` 全绿（format + analyze + test）
- [ ] `CHANGELOG.md` 有对应版本段，且 `Unreleased` 已清空本次内容
- [ ] `pubspec.yaml` 与标签版本一致，构建号已递增
- [ ] 真机（或模拟器）走通：导入一本 TXT → 翻两页 → 加书签 → 杀掉进程重开回到原页
- [ ] APK 体积 ≤ 25 MB，冷启动在 release 包上实测过（debug 包的数字不作数）
- [ ] Release 说明写明签名方式；debug 签名的包不得对外称为正式版本
- [ ] 如果本次动了数据库 schema，确认迁移测试通过且**没有改历史迁移**

## 6. 回滚

发布错了不要删标签再推同名标签——GitHub 会保留旧的 Release 附件，用户拿到的仍是坏包。
正确做法是发一个修正版本（`0.1.1+3`），并在 `CHANGELOG.md` 里说明上一版的问题。
只有确认没人下载过、且附件确实不可用时，才删 Release 与标签重发。
