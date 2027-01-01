# 芽芽记（Yayaji）

[简体中文](README.md) | [English](README.en.md)

一款**完全离线**的宝宝日常记录 App，用 Flutter 编写。喂奶、睡眠、尿裤、成长、健康与就诊都记在本机，不上传、不联网，需要时由你导出备份或分享。

当前版本：**1.1.0**（`versionCode 10001`，Android arm64-v8a）

> 官网：[https://yayaji.foxzzz.site/](https://yayaji.foxzzz.site/)（[繁體中文](https://yayaji.foxzzz.site/zh-tw.html) · [English](https://yayaji.foxzzz.site/en.html)）· 产品介绍、真实截图、升级路线与下载入口。

发布包在 [CNB Releases](https://cnb.cool/foxzzz.site/yayaji/-/releases) 下载，资产名形如 `yayaji-1.0.0-arm64-v8a-release.apk`。

> **升级说明（1.0.0）**：应用 ID 改为 `site.foxzzz.yayaji`，与之前安装的旧包不是同一个应用，系统不会覆盖升级，旧包私有目录里的数据也不会迁移。备份格式同时改名，**旧格式备份不再支持导入**；换包后需要重新导出 / 导入备份。

---

## 截图

截图取自 Android 真机（arm64-v8a），内容为内置示例数据，不含真实用户信息。

| 今日 | 趋势 | 成长 |
| :---: | :---: | :---: |
| ![今日：24 小时时间轴与今日小结](docs/screenshots/zh-Hans/01-today.png) | ![趋势：区间统计与对比](docs/screenshots/zh-Hans/02-trends.png) | ![成长：参考曲线与里程碑](docs/screenshots/zh-Hans/03-growth.png) |

| 健康 | 我的 | 记录瓶喂 |
| :---: | :---: | :---: |
| ![健康：健康信号与疫苗计划](docs/screenshots/zh-Hans/04-health.png) | ![我的：宝宝档案与设置](docs/screenshots/zh-Hans/05-profile.png) | ![记录：瓶喂录入](docs/screenshots/zh-Hans/06-bottle-feeding.png) |

---

## 功能总览

### 今日
- 13 个内置记录类别：喂奶、吸奶、换尿裤、喝水、晒太阳、睡眠、疫苗、体温、测量、用药、就诊、洗护、出牙；另可随手记照片与一句话。
- 24 小时时间轴、今日概览、今日小结与记录列表；支持切换查看历史某一天。
- 亲喂与睡眠可计时，回到前台继续计时，结束后直接落成记录。
- 长按概览可生成当天的分享卡片。
- 顶部搜索入口，可按关键词、类别、日期、附件、记录人检索全部记录。

### 趋势
- 近 7 天、近 30 天、本月、上月与自定义区间，支持按周汇总。
- 与昨天、近 7 天均值、上周同期对比。
- 喂奶、睡眠、尿裤、饮水、日晒、体温、用药等日常指标的趋势与构成。
- 出牙、测量、用药、疫苗、就诊属于稀疏的健康事项，不进入趋势统计。

### 健康
- **健康信号**：按腋温口径、尿裤次数、大便性状与睡眠时长给出观察 / 咨询医生提示，阈值随月龄变化。
- **疫苗计划**：按出生日期与常见免疫程序推算应种日，显示已接种、已预约、待接种、已逾期。
- **就诊记录**：记录机构 / 科室、诊断、医嘱、复诊日期与附件；复诊临近或逾期时在卡片顶部提示。
- **健康事项**：出牙、测量、用药、疫苗、就诊按时间罗列，不受统计区间限制。
- 所有提示只基于本机记录做粗略提醒，不构成诊断，也不能替代医生。

### 成长
- WHO 0–60 月参考曲线（近似取整值），内层 P15 / P85 参考线。
- 基于 LMS 近似估算百分位，只作趋势参考，不构成医学结论。
- 宝宝档案可填预产期，早产儿支持「矫正月龄 / 实际月龄」切换。
- 里程碑记录、出牙顺序图与成长相册。

### 我的
- 最多 6 个宝宝档案，支持生日、预产期、性别、头像与切换。
- 家庭成员与默认记录人。
- 界面语言：简体中文 / 繁體中文 / English，可跟随系统；已记录内容按写入时的名称保存。
- 提醒：喂养、疫苗、用药三类内置提醒，另可自定义最多 12 条规则（距上次记录 N 分钟，或每天固定时刻，可限定星期与启停），支持安静时段。
- 四套主题、ml / fl oz 单位切换、日期滑动方向、育儿日换日时间。
- 自定义记录类别（最多 12 个）。
- 数据备份：导出 / 导入 JSON 或 zip，兼容早期版本备份。
- 关于页：应用简介、版本号、隐私政策、用户协议、开源许可、官网反馈入口与联系邮箱；首次启动需阅读并同意条款后才能使用。

---

## 隐私与数据

- **没有网络权限**：App 不发起任何网络请求，也不包含统计或广告 SDK。
- 首次启动先弹出隐私政策与用户协议，明确同意后才初始化数据库并进入应用；未同意不申请任何权限。
- 所有记录存在本机 SQLite；照片与附件写入 App 私有目录；卸载即删除全部本机数据。
- 通知使用本地通知，只在用户主动授权后用于提醒与计时。
- 备份与分享仅在用户主动操作时通过系统文件选择器 / 分享面板完成。
- 仓库不包含签名文件、密钥或密码。

---

## 技术栈

- Flutter 3.35+ / Dart 3
- `sqflite` 本地数据库（当前 schema v7）
- `image_picker`、`image`、`path_provider`、`open_filex`、`share_plus`、`file_picker`、`archive`、`url_launcher`
- 自建轻量本地化：`tr(key, {args})` + 中英繁词表
- 无状态管理第三方库，使用 `ChangeNotifier` + `InheritedNotifier`（`AppScope`）

---

## 目录结构

```text
lib/
├── main.dart / app.dart          # 入口、主题、语言与 AppScope
├── core/                         # 纯逻辑，不依赖界面
│   ├── format/                   # 记录标题与摘要文案
│   ├── growth/                   # 0–60 月成长参考、LMS 百分位、矫正月龄
│   ├── health/                   # 健康信号阈值与提示
│   ├── notify/                   # 内置提醒规则、自定义提醒模型
│   ├── share/                    # 每日分享卡片数据与文字
│   ├── stats/                    # 日统计、构成、区间
│   ├── theme/                    # 四套主题与设计 token
│   └── time/                     # 育儿日与日期窗口
├── data/
│   ├── categories.dart           # 13 个内置类别、类型、属性、图标
│   ├── db/                       # SQLite 建表与迁移
│   ├── models/                   # Entry、Baby、Attachment 等模型
│   ├── dao/                      # 各表读写与检索
│   ├── attachment/               # 附件落盘与清理
│   ├── transfer/                 # 备份导出 / 导入、旧备份兼容
│   └── seed/                     # 示例数据
├── features/
│   ├── consent/                  # 首次启动的隐私同意
│   ├── today/                    # 今日首页、时间轴、小结、分享
│   ├── trend/                    # 趋势与区间对比
│   ├── health/                   # 健康信号、疫苗、就诊、健康事项
│   ├── growth/                   # 成长曲线、里程碑、出牙、相册
│   ├── me/                       # 我的：档案、成员、语言、提醒、备份
│   ├── record/                   # 记录表单、类别选择、附件、自定义类别
│   ├── history/                  # 全库检索
│   ├── share/                    # 分享卡片与导出
│   └── shell/                    # 底部导航与计时条
├── l10n/                         # tr、语言设置、中英繁词表
├── services/                     # 本地通知
├── state/                        # AppState、提醒与计时通知控制器
└── widgets/                      # 卡片、时间轴、出牙图等通用组件

test/
├── core/ data/ record/ state/ transfer/ notify/ l10n/
├── widget/                       # 页面与交互测试
├── golden/                       # 截图基线
├── perf/                         # 性能相关测试
└── stats_parity_test.dart        # 统计口径红线
```

---

## 开发与构建

环境：Flutter 3.35+、Android SDK（arm64-v8a 目标）。

```bash
flutter pub get
flutter run

# release 包（仅 arm64-v8a）
flutter build apk --release \
  --target-platform android-arm64 \
  --split-per-abi
```

产物：`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`。发布时复制到 `dist/` 并按 `yayaji-<version>-<abi>-release.apk` / `yayaji-<version>-release.aab` 命名，可直接用 `scripts/build_release.sh`（构建、改名、打印 SHA-256）。

release 签名读取本机 `~/.yayaji/keystore.properties` 与对应 keystore；这两者都不在仓库中，也不应提交。

发布流程：本地上传 CNB Release 附件 → 推送 `v<version>` Tag → CNB 流水线自动同步代码与 Tag 到 GitHub，并把 APK 附件同步到 GitHub 同 Tag Release。同步附件复用密钥仓库 `foxzzz.site/yayaji-secrets` 的 `main/github.yml` 中的 `GIT_PASSWORD`（同一枚 GitHub PAT，除代码推送外还需 Release 附件读写权限，即 Classic PAT 的 `repo`/`public_repo` 或 Fine-grained PAT 的 Contents 读写）；缺少令牌时跳过同步，不影响 CNB 发布。本地发布若已配置 `GH_TOKEN`/`GITHUB_TOKEN`，`scripts/publish_cnb_release.py` 也会直接同步，可用 `SKIP_GITHUB_SYNC=1` 关闭。

---

## 测试

```bash
dart analyze lib test
flutter test
flutter test --update-goldens test/golden   # 界面变化后更新基线
```

当前 1.0.0：`dart analyze` 无问题，全量 324 项测试通过，包含统计口径红线、备份往返、提醒调度、成长参考、就诊记录、隐私同意、词典键覆盖率与版本一致性测试。

---

## 版本记录（近期）

- **1.0.0**
  - 新增首次启动的隐私政策与用户协议同意页，同意状态按条款版本持久化。
  - 新增「我的 → 关于」：简介、版本、隐私政策、用户协议、开源许可、数据与隐私说明、医疗免责声明与官网反馈页入口。
  - 隐私政策与用户协议内置中英繁三语全文，离线可读。
  - 移除示例数据入口与开发期文案，首启改为一次性欢迎说明。
  - release 开启 R8 代码压缩与资源裁剪，关闭备份与明文流量。
  - 版本号改为单一来源：`pubspec.yaml` → `lib/core/version_gen.dart`，CI 校验它与 `docs/version.json` 一致。
  - 应用 ID 与产物命名统一为 `yayaji`（`site.foxzzz.yayaji`），备份格式同步改名。
  - 新增词典键覆盖率测试，修复繁中欢迎弹窗因词典键写成繁体而回落简体的问题。
- **0.11.0**
  - 可配置提醒：间隔 / 每天固定时刻、重复星期、启停与去重。
  - 成长参考扩到 0–60 月，LMS 百分位、P15 / P85 内层参考与早产矫正月龄。
  - 新增就诊记录：机构、诊断、医嘱、复诊日期与附件，健康页复诊提示。
  - 数据库升级 v7，备份与旧数据兼容。
- **0.10.0**：全库检索、吸奶记录与多语言补全。

---

## 许可

[MIT](LICENSE) © 2026 babydu
