---
description: Android 分应用代理实施任务
---

# 实施任务：Android 分应用代理

**输入**：[规格](spec.md)、[实现计划](plan.md)、[技术研究](research.md)、[数据模型](data-model.md)、[接口契约](contracts/per-app-proxy.md)、[Android 验收指南](quickstart.md)

**任务格式**：`T编号 [P?] [US编号?] 描述及仓库相对文件路径`。标记 `[P]` 的任务可在所列前置完成后并行。行为变更按项目章程编写回归测试，先确认测试能捕获目标缺口。

## 阶段 1：准备

- [X] T001 按 `specs/001-per-app-proxy/quickstart.md` 准备 API 34 或更新的 Android 设备、两款可观测出口的测试应用，以及 `.github/workflows/build.yml` 使用的 Android AAR。核对 `android/app/build.gradle` 与 `pubspec.yaml` 的现有构建环境。

## 阶段 2：共享基础

- [X] T002 [P] 在 `test/settings_storage_test.dart` 补旧配置缺字段、关闭与非默认模式、名单保留和完整序列化测试，并与 T003 共用同一份兼容样例。
- [X] T003 [P] 在 `android/app/src/test/kotlin/cn/mapleafgo/singcast/TileConfigReaderTest.kt` 补原生设置读取测试，与 T002 共用缺键、有效、显式空值、未知模式和类型错误的设置样例。
- [X] T004 在 `lib/domain/per_app_proxy_policy.dart` 实现 [数据模型](data-model.md#分应用策略) 的 `分应用策略.mode` 与 `分应用策略.packageNames`，在 `lib/data/local/app_settings_storage.dart` 接完整读写及 `copyWith`，在 `lib/services/app_config.dart` 接初始化和保存，并提供可等待结果的原子提交路径；普通防抖保存仅使用已提交策略。
- [X] T005 [P] 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/TileConfig.kt` 按 [数据模型](data-model.md#分应用策略) 读取 `分应用策略.mode` 与 `分应用策略.packageNames`，供主界面、磁贴和系统始终开启共用；已存在但损坏的策略返回错误。
- [X] T006 [P] 在 `android/app/src/main/AndroidManifest.xml` 和 `android/app/src/main/kotlin/cn/mapleafgo/singcast/InstalledApps.kt` 建立当前用户可见、具备桌面启动入口的应用查询，落实 [数据模型](data-model.md#应用条目) 的 `应用条目.包名` 身份与 `应用条目.应用名称` 来源，处理同包多个入口。
- [X] T007 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/MainActivity.kt` 与 `lib/core/lib_core_channel.dart` 接通应用查询契约，区分失败和空结果；在 `test/core/per_app_proxy_channel_test.dart` 验证两种结果与包名列表解码。

## 阶段 3：US1 排除指定应用（P1，MVP）

**目标**：允许用户排除指定应用，其他应用继续遵循现有路由。

**独立验收**：排除 A 后观察到 A 绕过 VPN、B 进入 VPN。清空名单或关闭后，两者恢复原有行为。

- [X] T008 [P] [US1] 在 `android/app/src/test/kotlin/cn/mapleafgo/singcast/PerAppTunConfigTest.kt` 验证排除、空排除、关闭、旧字段覆盖和目标入站无法唯一定位的配置结果，以及安装状态变化后空排除名单的处理。
- [X] T009 [P] [US1] 在 `test/presentation/per_app_proxy_settings_test.dart` 覆盖 Android 设置入口、多选、关闭时保留选择及其他平台隐藏入口。
- [X] T010 [US1] 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/PerAppTunConfig.kt` 落实 [数据模型](data-model.md#生效的-sing-box-tun-入站) 的 `生效的 sing-box TUN 入站.auto_route`、`生效的 sing-box TUN 入站.exclude_package` 和关闭时两字段省略规则，只更新派生的 `tun-in`，保留原始订阅与基础缓存。
- [X] T011 [US1] 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt` 将同一份派生配置用于 VPN Builder 和内核启动，覆盖应用、磁贴、始终开启、重建 TUN 和热重载路径。热重载沿用活动快照。安装状态变化时重新校验名单并用新 Builder 最多重试一次；空排除名单恢复现有 VPN 路由。
- [X] T012 [US1] 在 `lib/presentation/pages/settings_page.dart` 和 `lib/presentation/widgets/per_app_proxy_settings.dart` 提供 Android 专属入口、排除和关闭选项以及多选草稿，接入断开时保存。MVP 阶段连接期间提示先断开；在 `lib/i18n/zh.i18n.json` 与 `lib/i18n/en.i18n.json` 补文案并再生成翻译。
- [X] T013 [US1] 按 `specs/001-per-app-proxy/quickstart.md` 用发布所用版本 AAR 验证关闭、排除和空排除的实际出口，覆盖切换订阅后的热重载，并验证初次建立 TUN 与外部 fd 交接。

## 阶段 4：US2 仅接管指定应用（P2）

**目标**：只接管名单内应用，并在没有有效应用时阻止策略生效。

**独立验收**：仅接管 A 时 A 进入 VPN、B 绕过 VPN；空名单和卸载最后一个有效应用都不能导致全量接管。

- [X] T014 [P] [US2] 在 `android/app/src/test/kotlin/cn/mapleafgo/singcast/PerAppTunConfigTest.kt` 覆盖仅接管投影、空有效名单和两字段互斥。
- [X] T015 [P] [US2] 在 `test/presentation/per_app_proxy_settings_test.dart` 覆盖空名单禁用保存与模式切换保留选择。
- [X] T016 [US2] 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/PerAppTunConfig.kt` 落实 [数据模型](data-model.md#生效的-sing-box-tun-入站) 的 `生效的 sing-box TUN 入站.include_package`，在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt` 接系统允许名单和建连前校验。复用 T011 的重新校验，若有效名单为空则阻止连接并说明原因。
- [X] T017 [US2] 在 `lib/presentation/widgets/per_app_proxy_settings.dart` 增加仅接管模式和有效名单校验，在 `lib/i18n/zh.i18n.json` 与 `lib/i18n/en.i18n.json` 补提示。按 `specs/001-per-app-proxy/quickstart.md` 验证仅接管、新连接路径及空有效名单。

## 阶段 5：US3 管理和恢复设置（P3）

**目标**：按名称或包名管理名单，在线保存后如实显示生效、回退或断开状态。

**独立验收**：可分别选择同名应用，重启后恢复；模拟应用失败可观察恢复成功或断开，主动断开后旧请求不会重新拉起 VPN。

- [X] T018 [P] [US3] 在 `test/core/per_app_proxy_channel_test.dart` 覆盖受理、授权、写入回执与终态的区分、请求关联、授权截止及重复回执，在 `test/services/per_app_proxy_apply_test.dart` 覆盖授权前后断开或撤权、授权丢失、写入失败和回执丢失后的状态核对，以及写入等待期间的后台启动。
- [X] T019 [P] [US3] 在 `test/presentation/per_app_proxy_settings_test.dart` 覆盖名称和包名搜索、同名应用、不可用条目保留及应用进度。
- [X] T020 [US3] 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt` 和 `android/app/src/main/kotlin/cn/mapleafgo/singcast/MainActivity.kt` 落实 [在线提交契约](contracts/per-app-proxy.md#在线提交顺序)。串行协调重连、热重载、授权和取消；隧道与内核启动后向当前请求发出一次带截止时间的授权，收到写入结果后发布终态。会话有效时对启动或写入失败尝试恢复一次；主动断开或撤权后禁止自动恢复旧会话。授权或回执超时按契约执行核对，未决写入期间延后新启动，超时保持断开。
- [X] T021 [US3] 在 `lib/core/lib_core_channel.dart` 与 `lib/services/per_app_proxy_apply.dart` 通过 `lib/services/app_config.dart` 在收到授权后合并最新设置、原子写入并按请求回传。授权前取消保留旧策略；授权后断开以写入结果决定下次连接策略。在同一写入链路中阻止过期授权开始写入，并按请求标识报告保存结果、写入中或授权未使用，确认未使用时作废授权。回执丢失或重启时按契约核对磁盘与服务状态。
- [X] T022 [US3] 在 `lib/presentation/widgets/per_app_proxy_settings.dart` 完成搜索、不可用条目、重连确认、进度及错误反馈，落实 [数据模型](data-model.md#应用条目) 的 `应用条目.选中状态` 和 `应用条目.可用状态`。在 `lib/i18n/zh.i18n.json` 与 `lib/i18n/en.i18n.json` 补交互文案和损坏策略修复入口，允许明确保存有效策略或关闭后重新连接；锁定时允许保存并应用有效策略，提示未接管流量受 Android 阻断，并保留系统设置。
- [X] T023 [US3] 按 `specs/001-per-app-proxy/quickstart.md` 验收搜索、重装恢复选择、升级、三入口与重启一致性、权限拒绝、写入失败、回执丢失及授权前后的主动断开或撤权，核对实际状态与下次连接策略，并验收授权丢失、核对超时、写入期间的三入口启动、过期授权及损坏策略修复后重新连接。

## 阶段 6：整体验证

- [X] T024 对变更的 Dart 文件（含 `lib/services/app_config.dart` 与 `test/settings_storage_test.dart`）执行格式检查、`flutter analyze` 和 `flutter test`，并检查订阅生成和跨平台入口的回归结果。
- [X] T025 按 `specs/001-per-app-proxy/quickstart.md` 完成 Android 构建、三模式各 10 轮双应用流量验证、系统 VPN 锁定验收、按指南计时的 50 项规模可用性验收，以及 iOS 和桌面连接回归。记录测试环境与通过或阻塞项，延迟对照结果单独记录。

## 依赖与执行顺序

- T001 → 共享基础。T002 → T004，T003 → T005，T006 → T007；共享基础就绪后进入 US1。
- US1 → US2 → US3。三者共用策略投影和设置组件，依次集成可避免覆盖前序行为。US1 和 US2 的独立演示可在 VPN 断开时保存，然后重新连接。US3 补足在线修改与失败恢复，T020 → T021 → T022 → T023。
- 每个故事先补测试，再实现和集成，最后按各自验收条件验证。全部故事完成后依次执行 T024、T025。

## 每个故事的并行示例

- **US1**：T008 与 T009 分别编写原生投影测试和 Flutter 组件测试。
- **US2**：US1 完成后，T014 与 T015 分别编写仅接管投影和界面校验测试。
- **US3**：US2 完成后，T018 与 T019 分别编写生命周期契约和界面状态测试。

## 实施策略

1. 先交付共享基础和 US1 作为 MVP。用户断开 VPN 后保存排除名单，重新连接后验证选定应用绕过 TUN。
2. 加入 US2 后验证仅接管的反向流量路径。
3. 加入 US3 后完成完整规格验收，包括在线重连、失败恢复及后台入口一致性。

## Phase 7: Convergence

- [X] T026 【CRITICAL】按 `specs/001-per-app-proxy/quickstart.md` 在 Android 模拟器补做 VPN 撤权、写入失败、旧策略恢复成功与恢复失败的故障注入；记录最终系统会话、界面状态及下次连接策略，依据章程 §四、SC-003、T023（partial）
- [X] T027 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt` 将会话有效性检查和提交授权发布与断开串行化；补覆盖授权发布前撤权与断开的可控竞态测试，依据 FR-006、在线提交契约 §在线提交顺序、T020（contradicts）
- [X] T028 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt` 与 `lib/services/per_app_proxy_apply.dart` 补写入方退出或重建后的最终核对，确认旧写入不再进行后解除待提交状态，并按磁盘快照恢复新启动；补回执丢失和迟到授权测试，依据 FR-007、在线提交契约 §在线提交顺序、T021（partial）
- [X] T029 补齐 `android/app/src/test/kotlin/cn/mapleafgo/singcast/PerAppTunConfigTest.kt` 的入站缺失或重复用例、`test/presentation/per_app_proxy_settings_test.dart` 的平台入口、多选、关闭与切换保留、不可用条目及保存反馈用例，以及 `test/core/per_app_proxy_channel_test.dart` 的重复回执和请求关联用例，依据 FR-002、FR-004、FR-005、T008、T009、T015、T018、T019（partial）
- [X] T030 按 `specs/001-per-app-proxy/quickstart.md` 分别通过主界面、快捷磁贴和系统始终开启发起连接，并在活跃会话切换订阅触发热重载；记录 TUN 与两应用出口在重载前后均符合已保存的包名策略，依据 FR-005、FR-006、T013、T023（partial）
- [X] T031 在 `specs/001-per-app-proxy/quickstart.md` 记录 50 项规模下五名首次使用者的计时结果，并补 iOS 与桌面的设置入口和连接回归记录；缺少设备、参与者或运行环境时明确标注对应阻塞，依据 SC-002、FR-008、T024、T025（partial）

## 阶段 8：Android 10 兼容

- [X] T032 将 `android/app/build.gradle` 最低 SDK 调整到 Android 10（API 29），审计并替换较新版本专属 API 的无保护调用，保持 Android 较新版本行为，核对插件和 AAR 的最低版本，覆盖通知权限与磁贴授权入口。
- [X] T033 在 `android/app/src/main/kotlin/cn/mapleafgo/singcast/InstalledApps.kt` 增加 Android 10 可用的应用查询路径，保留较新版本行为，并验证 API 29 与较新系统共用的枚举路径以及异常和空列表的通道结果。
- [X] T034 在 Android API 29 模拟器执行 `specs/001-per-app-proxy/quickstart.md` 的安装、应用查询、三模式出口、在线更新、权限撤销和重启验收，并与较新系统结果对照。
