# 实现计划：Android 分应用代理

**当前分支**：`singcast`  
**Spec Kit 功能标识**：`001-per-app-proxy`  
**日期**：2026-12-03  
**功能规格**：[spec.md](spec.md)

## 概要

在 Android 设置页提供分应用代理模式和应用名单。按 sing-box Android TUN 方案，将策略映射为 `include_package` 或 `exclude_package`。
Android VPN 服务从同一份生效配置建立 TUN，
使主界面、快捷磁贴和系统始终开启入口采用同一份已保存设置。在线修改通过现有 VPN 生命周期重连，
并以服务实际结果驱动提交、恢复和界面反馈。系统 VPN 锁定时照常应用有效策略，提示未接管流量由 Android 阻断。

## 技术背景

- **语言与依赖**：沿用 Flutter、Dart、Kotlin、现有平台通道及 Android `VpnService`，不新增第三方依赖。
- **存储**：`settings.json` 管理已提交策略，原生服务会话管理当前及候选策略。
- **平台**：Android 10（API 29）及更高版本。采用 Android 10 和当前较新版本进行分层验证，并复核版本专属 API 的兼容性。iOS 与桌面执行回归检查。
- **验证**：Flutter 单元和组件测试、Android 构建和系统 VPN 验收（真机或模拟器）。重点覆盖真实流量路径、三个启动入口、升级兼容、权限撤销和恢复。
- **体验目标**：50 项规模下，5 名首次使用者中至少 4 名在 60 秒内完成指定应用排除并正确判断其他应用路径。

## 章程检查

- **分层与平台边界**：Flutter 页面经过应用服务和原生通道。系统名单规则由 Android VPN 服务应用。
- **订阅统一转换**：订阅统一转换逻辑照常运行。分应用字段在 Android VPN 启动前写入受管的 TUN 入站，
  由本机设置决定优先级。进入 VPN 的流量继续走现有规则。
- **设置持久化**：补齐 `fromJson`、全字段 `toJson`、`copyWith`、`initAppConfig`、`_save` 及默认与非默认值测试。
  在线提交沿用 Flutter 设置写入链路。原生服务授权一次提交，Flutter 原子写入并回报结果，服务再确认终态。
  普通防抖保存只写已提交策略。磁盘字段遵循[数据模型](data-model.md#分应用策略)，提交、取消、超时核对和后续启动遵循[接口契约](contracts/per-app-proxy.md#在线提交顺序)。
- **用户行为兼容**：验证 Android VPN 启停、失败恢复、旧设置和后台入口。检查 iOS 与桌面既有行为。
- **可验证的变更**：按仓库分层补充测试，执行 `dart format`、`flutter analyze`、`flutter test` 及 Android 系统 VPN 验证。

设计后复核通过。实现期的运行和 Android 验收结果按验收指南记录。Android 10（API 29）是新增的最低支持版本，需将历史 Android 14 验收环境与最低版本兼容验收分开记录。

## 项目结构

| 位置 | 实施范围 |
| --- | --- |
| `lib/domain/`、`lib/data/local/app_settings_storage.dart`、`lib/services/app_config.dart` | 策略模型、兼容读写与提交状态 |
| `lib/presentation/pages/settings_page.dart`、`lib/core/lib_core_channel.dart` | Android 专属入口、应用查询、重连结果 |
| `android/app/src/main/AndroidManifest.xml`、同模块的 `MainActivity.kt` | 包可见性、平台通道与请求生命周期 |
| Android 模块的 `SingcastVpnService.kt`、`TileConfigReader.kt` | TUN 名单、会话串行化、共同设置读取 |
| `test/settings_storage_test.dart`、`test/core/`、`test/presentation/` | 设置、请求结果与界面回归 |

## 实施顺序

1. 补齐策略模型和持久化，验证旧配置及后台读取一致性。
2. 在公共 VPN 建立路径生成生效的 sing-box TUN 配置，验证包名字段映射、空名单和三个启动入口。
   在发布使用的 Android AAR 上验证同一份配置与外部 TUN fd 兼容。
3. 增加应用查询、模式选择、搜索和保存状态，接入在线提交确认与一次恢复流程。
   单独交付 US1 时，仅支持 VPN 断开后保存，连接期间提示先断开。完整版本在 US3 支持在线保存。
   验证写入失败、撤权或断开与提交交错时的终态。
4. 运行自动化验证、Android 打包和系统 VPN 验收，记录其他平台回归结果。

## 设计产物

- [技术研究](research.md)
- [数据模型](data-model.md)
- [界面与原生接口契约](contracts/per-app-proxy.md)
- [Android 验收指南](quickstart.md)

## Android 10 兼容实施

1. 核对 Android 模块、插件和发布 AAR 的最低版本要求，将应用最低版本降至 API 29。检查构建产物中的最低版本与原生库 ABI。
2. 审核应用查询、通知权限及磁贴授权的版本边界。应用查询沿用同一启动入口过滤。仅在系统支持运行时通知权限时请求该权限。磁贴按系统版本选择授权页面的启动接口。
3. 在 API 29 和 API 34 验证主界面、磁贴和始终开启入口。覆盖 VPN 授权与拒绝、撤权、三种策略的实际流量、在线保存及重启恢复。保存构建、静态分析和运行证据。

章程复核覆盖 Android 权限与连接生命周期。兼容方案沿用同一份策略数据和通信契约。iOS 与桌面进入共享代码回归范围。
