# 实现计划 · 桌面分应用代理

**当前 Git 分支** `singcast`  
**功能规格** [spec.md](spec.md)

## 概要

在 Linux、Windows、macOS 的 TUN 设置中提供桌面应用名单。使用 Singcast 发布的 sing-box 进程路径路由选择直连或继续执行订阅规则，按当前 Linux 环境进行必验。

## 技术背景

- Flutter 与 Dart 负责设置、配置合并及在线应用。发布内核为 singcast-cli v1.3.2，内含 sing-box v1.14.7。
- 由 `AppStoredConfig` 保存本机桌面策略。桌面路径和 Android 包名使用各自的字段。
- 复用桌面 TUN、配置校验与内核 IPC。规则仅匹配受管的 `tun-in`，系统代理可以独立运行。
- 运行验收使用当前 Linux 的发布内核和实际运行身份。Windows、macOS 代码覆盖按路径规则、平台可见性和配置生成检查，运行验证可补做。

## 章程检查

- UI 通过应用服务管理策略及设置。本地规则在统一的订阅转换之后合并，按仓库测试约定验证受影响的配置产物。
- 新字段补齐默认读取、全字段写入、`copyWith`、初始化和保存，并验证历史设置。
- 验证 Linux TUN 的启停、恢复和失败反馈。共享代码通过 Flutter 分析与测试，核对 Android 和 iOS 既有路由分支。
- 设计复核通过。Linux 运行验收使用发行服务身份，对照客户端设置与实际出口。验收发现平台能力限制时，记录对用户行为的影响。实现范围为客户端集成。

## 项目结构

### 功能文档

[研究](research.md) · [数据模型](data-model.md) · [行为契约](contracts/desktop-routing.md) · [验收指南](quickstart.md)

### 源码位置

| 范围 | 位置 |
| --- | --- |
| 策略和设置 | `lib/domain/`、`lib/data/local/app_settings_storage.dart`、`lib/services/app_config.dart` |
| 入口及文案 | `lib/presentation/pages/settings_page.dart`、`lib/presentation/widgets/`、`lib/i18n/` |
| 配置投影与应用 | `lib/services/core_config.dart`、`lib/services/core_reload.dart` |
| 回归验证 | `test/settings_storage_test.dart`、`test/services/`、`test/presentation/` |

## 实施顺序

1. 准备当前 Linux 的发布构建、测试订阅与双应用流量对照环境。
2. 补齐策略模型、设置持久化及订阅合并的行为测试，实现规则投影与直连出站选择。
3. 实现桌面名单编辑、TUN 状态提示和在线更新。串行处理保存、订阅切换及启停，候选确认生效后提交。
4. 执行 [Linux 验收指南](quickstart.md)，记录实际出口和失败恢复结果。
