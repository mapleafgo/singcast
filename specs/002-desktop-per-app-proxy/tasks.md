# 实施任务 · 桌面分应用代理

**输入** [规格](spec.md) · [计划](plan.md) · [研究](research.md) · [数据模型](data-model.md) · [行为契约](contracts/desktop-routing.md) · [验收指南](quickstart.md)

## 阶段 1 · 准备

- [X] T001 按 `specs/002-desktop-per-app-proxy/quickstart.md` 准备两个不同路径的探针、可区分出口的测试订阅及 Linux 发布内核，记录实际运行身份、支持的协议和地址族。
- [ ] T002 按 `specs/002-desktop-per-app-proxy/quickstart.md` 在当前 Linux 上运行现有客户端与发布内核，验证测试订阅可建立 TUN 并记录两个测试应用的基线出口。

## 阶段 2 · 共享基础

- [X] T003 [P] 在 `test/settings_storage_test.dart` 增加旧设置缺字段、关闭默认值、非默认策略往返和空名单完整序列化的测试。
- [X] T004 在 `lib/domain/desktop_per_app_proxy_policy.dart`、`lib/data/local/app_settings_storage.dart`、`lib/services/app_config.dart` 实现 [数据模型](data-model.md) 的 `桌面分应用策略.desktopPerAppProxy`、`桌面分应用策略.mode` 和 `桌面分应用策略.paths`，接入默认读取、完整写入、`copyWith`、初始化及保存。
- [X] T005 [P] 在 `lib/services/desktop_app_paths.dart` 以 [数据模型](data-model.md) 的 `应用条目.path`、`应用条目.displayName`、`应用条目.available` 为依据，实现路径身份、名称派生、重复选择去重和运行时可用性检查。

## 阶段 3 · US1 指定应用直连（P1，MVP）

**独立验收**：相同订阅下，选定 A 后 A 直连、B 依订阅走代理。关闭策略后恢复订阅路由，名单保留。

- [X] T006 [P] [US1] 在 `test/services/app_config_test.dart` 与 `test/services/desktop_per_app_routing_test.dart` 覆盖关闭、空名单、指定路径直连、规则插入顺序与前后拦截对照、直连标签复用或冲突，以及非桌面和非 TUN 输出。
- [X] T007 [P] [US1] 在 `test/presentation/desktop_per_app_proxy_settings_test.dart` 覆盖平台入口、TUN 提示、同名路径区分、重复选择、移除条目及关闭时保留名单。
- [X] T008 [US1] 在 `lib/services/core_config.dart` 合并桌面排除策略，只给受管 TUN 入站内的有效路径添加直连规则。保留必要的前置动作及订阅规则顺序，复用可用直连出站或生成无冲突标签。
- [X] T009 [US1] 在 `lib/presentation/pages/settings_page.dart`、`lib/presentation/widgets/desktop_per_app_proxy_settings.dart` 接入桌面设置和可执行文件选择，支持编辑名单、关闭、指定应用直连及 TUN 未开启时暂停的说明。
- [ ] T010 [US1] 按 `specs/002-desktop-per-app-proxy/quickstart.md` 在 Linux 验证指定应用直连和关闭，并记录双应用实际出口。

## 阶段 4 · US2 仅指定应用使用订阅规则（P2）

**独立验收**：A 在名单中时沿用订阅路由，已识别的 B 直连。未知来源继续使用订阅规则。空有效名单阻止启用。

- [X] T011 [P] [US2] 在 `test/services/desktop_per_app_routing_test.dart` 覆盖名单内路径、其他已识别路径、空或缺失路径及非 TUN 入站的规则匹配结果。
- [X] T012 [P] [US2] 在 `test/presentation/desktop_per_app_proxy_settings_test.dart` 覆盖仅指定模式、空有效名单提示和未知来源说明。
- [X] T013 [US2] 按 `specs/002-desktop-per-app-proxy/contracts/desktop-routing.md` 在 `lib/services/core_config.dart` 为受管 TUN 组合非空路径和名单反选，命中后选择直连。空有效名单回到订阅规则。
- [X] T014 [US2] 在 `lib/presentation/widgets/desktop_per_app_proxy_settings.dart` 接入仅指定模式，按 [数据模型](data-model.md) 的 `桌面分应用策略.paths` 阻止空有效名单启用并提示来源未知时的行为。
- [ ] T015 [US2] 按 `specs/002-desktop-per-app-proxy/quickstart.md` 实测 Linux 仅指定模式、来源未知的回退路径和空名单校验。

## 阶段 5 · US3 长期管理应用名单（P3）

**独立验收**：切换订阅及重启后恢复名单。在线保存成功后新连接采用候选策略，失败时观察回退或断开。移动已选程序后可识别失效并重新选择。

- [X] T016 [P] [US3] 在 `test/services/desktop_per_app_proxy_apply_test.dart` 覆盖在线保存成功、校验失败、写入失败、恢复失败及与订阅切换或 TUN 启停的交错。
- [X] T017 [P] [US3] 在 `test/presentation/desktop_per_app_proxy_settings_test.dart` 覆盖路径失效、重新选择、进度、暂停和失败反馈。
- [X] T018 [US3] 在 `lib/services/core_reload.dart` 和 `lib/services/app_config.dart` 实现 [数据模型](data-model.md) 的 `应用状态.已提交策略`、`应用状态.编辑草稿`、`应用状态.候选应用中`、`应用状态.当前生效策略` 的提交与恢复过程。协调订阅切换及 TUN 启停，确认候选生效后写入，失败时恢复或断开。
- [X] T019 [US3] 在 `lib/services/desktop_app_paths.dart`、`lib/services/core_reload.dart` 处理已选路径失效，按 [数据模型](data-model.md) 的 `应用条目.available` 重新校验并保留名单，最后一个有效条目失效时让仅指定模式回到订阅路由。
- [X] T020 [US3] 在 `lib/presentation/widgets/desktop_per_app_proxy_settings.dart` 接入在线状态、失效反馈和重新选取，完成切换订阅、重启恢复及 TUN 暂停后的展示。
- [ ] T021 [US3] 按 `specs/002-desktop-per-app-proxy/quickstart.md` 验证 Linux 的重启、订阅切换、成功在线应用、失败恢复及 TUN 重启结果。

## 阶段 6 · 集成与验收

- [X] T022 为新增界面行为补齐 `lib/i18n/zh.i18n.json`、`lib/i18n/en.i18n.json` 并重新生成 `lib/i18n/strings.g.dart` 及对应语言文件。
- [X] T023 按 `specs/002-desktop-per-app-proxy/quickstart.md` 格式化变更的 Dart 文件并运行 `flutter analyze` 和 `flutter test`，核对桌面平台分支、系统代理、Android 和 iOS 的共享配置回归。
- [ ] T024 按 `specs/002-desktop-per-app-proxy/quickstart.md` 在当前 Linux 上完成 SC-001 至 SC-004，记录三模式各十轮双应用流量、拦截优先顺序对照、已测协议与地址族、设置和生命周期结果。Windows、macOS 的实际运行可在对应环境补验。

## 待验收记录

维护者确认保留 Linux 发行服务部署。T002、T010、T015、T021、T024 中依赖发行服务识别普通用户进程的运行结果待验收。与此独立的客户端验证仍按各任务执行并记录。

## 依赖和执行顺序

准备环境后完成共享模型与路径处理。US1 先建立通用设置与规则合并。US2 复用两者扩展仅指定模式。US3 在前两种模式之上加入在线提交、路径失效恢复和生命周期处理。最终集成在三条用户故事完成后执行。

## 并行示例

- US1 的配置用例 T006 与组件用例 T007 可并行。
- US2 的规则用例 T011 与组件用例 T012 可并行。
- US3 的应用服务用例 T016 与组件用例 T017 可并行。

## 实施策略

MVP 以 US1 为准，在 Linux 跑通指定应用直连和关闭路径。随后交付仅指定模式，再完成在线更新与故障恢复。每个阶段用对应的独立验收验证后进入下一阶段。
