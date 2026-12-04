# Singcast 桌面 TUN 按应用分流调研

Singcast CLI v1.3.2 依赖 sing-box v1.14.7。Linux、Windows 和 macOS 可用 `route.rules[].process_path` 按实际发起连接的进程可执行文件路径选择出站。使用 `direct` 出站时，流量仍由 TUN 接收并经核心转发。Android 的应用名单由系统 VPN 在入站前执行。iOS 消费版当前的 Packet Tunnel 接入无法提供同类名单，Apple 的系统级 Per-App VPN 需要 MDM 配置受管应用。[singcast-cli v1.3.2 依赖](https://github.com/mapleafgo/singcast-cli/blob/v1.3.2/go.mod) · [sing-box 路由规则](https://sing-box.sagernet.org/configuration/route/rule/#process_path) · [Android 分应用 VPN](https://developer.android.com/develop/connectivity/vpn#per-app) · [Apple NETunnelProviderManager](https://developer.apple.com/documentation/networkextension/netunnelprovidermanager)

## 桌面规则与配置接入

- `process_path` 按字符串精确匹配。应采用日志中的完整路径，Windows 的大小写和分隔符要与识别结果一致，JSON 中的反斜杠需要转义。macOS 应选择 `.app` 内实际联网的可执行文件。浏览器等应用若由辅助进程建连，应以该进程的路径为准。`process_name` 匹配路径的文件名部分，`process_path_regex` 支持 Go 正则表达式，可用于路径确实会变化的场景。[路径匹配](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/rule/rule_item_process_path.go) · [进程名匹配](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/rule/rule_item_process_name.go) · [路径正则](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/rule/rule_item_process_path_regex.go)
- 进程规则本身会触发进程查询。仅需记录识别结果且配置没有进程条件时，可临时设置 `route.find_process: true`。识别只针对本机来源。识别失败或只取得 UID 时，普通的正向路径规则不命中，连接继续按后续规则及默认出站处理。核心按协议、源端点和目标端点短暂缓存查询结果。[路由器初始化](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/router.go) · [进程查询及日志](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/process_cache.go) · [find_process](https://sing-box.sagernet.org/configuration/route/#find_process)
- Singcast 的 `mergeProfileConfig()` 重建托管入站，桌面 TUN 的标签为 `tun-in`，配置文件原有路由规则仍可参与匹配。若新增本地规则，可限定 `inbound` 为 `tun-in`，以免影响同时启用的 mixed 入站。应使用配置内实际存在的出站标签，并在预期覆盖的终止规则前插入。规则按数组顺序执行，`sniff` 等中间动作及 Clash 模式规则的相对次序应按产品语义确定。[配置合并](../../../lib/services/core_config.dart) · [命中与动作执行](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/route.go) · [规则动作](https://sing-box.sagernet.org/configuration/route/rule_action/)
- Linux 另有 `auto_redirect` 下的 `action: bypass`，它在预匹配阶段命中时可以由内核直接放行。其他上下文中，指定出站时退化为普通路由，省略出站时跳过该规则。当前 Linux 生成的 TUN 已开启 `auto_redirect`，但仍须独立验证进程身份能否在预匹配阶段取得，以及前置动作是否会中止预匹配。Windows、macOS 无此动作对应的内核级放行能力。[配置合并](../../../lib/services/core_config.dart) · [bypass 动作](https://sing-box.sagernet.org/configuration/route/rule_action/#bypass) · [预匹配](https://sing-box.sagernet.org/configuration/shared/pre-match/)

以下对象可放入现有 `route.rules`。示例假设存在标签为 `direct` 的直连出站。

```json
{
  "inbound": ["tun-in"],
  "process_path": ["/usr/bin/curl"],
  "action": "route",
  "outbound": "direct"
}
```

## 平台识别边界

| 平台 | 实现及边界 |
| --- | --- |
| Linux | singcast-cli v1.3.2 提供 Linux 连接归属查询，通过 `NETLINK_INET_DIAG` 取得 socket UID 和 inode，再从 `/proc` 解析路径。读取路径失败时可能仍返回 UID。发布版 systemd 单元以 `singcast` 用户运行，能力集合仅涵盖网络权限范围，应实测该服务账号能否读取普通桌面用户进程的路径。分别检查开发态与发行态，避免从同用户 mixed 验证推断跨用户 TUN 可用。[平台接口](https://github.com/mapleafgo/singcast-cli/blob/v1.3.2/core/platform.go) · [Linux 查询](https://github.com/mapleafgo/singcast-cli/blob/v1.3.2/core/sockdiag_linux.go) · [systemd 单元](https://github.com/mapleafgo/singcast-cli/blob/v1.3.2/ipc/service_linux_assets.go) |
| Windows | sing-box 使用系统 TCP/UDP 表查 PID，再查询进程映像路径。应在实际服务身份下验证 TCP、UDP 和不同权限进程的识别结果。[Windows 查询实现](https://github.com/SagerNet/sing-box/blob/v1.14.7/common/process/searcher_windows.go) |
| macOS | sing-box 通过系统连接和进程查询取得可执行文件路径。应用包路径和辅助进程的二进制路径需要分别验证。[Darwin 查询实现](https://github.com/SagerNet/sing-box/blob/v1.14.7/common/process/searcher_darwin.go) · [Darwin 路径解析](https://github.com/SagerNet/sing-box/blob/v1.14.7/common/process/searcher_darwin_shared.go) |
| Android | Singcast 在 Kotlin 的 `VpnService.Builder` 应用包名名单后建立 VPN，核心使用传入的 TUN FD。`include_package` / `exclude_package` 属于 TUN 应用筛选，`package_name` 属于核心入站后的路由匹配。包名规则还取决于当前构建能否提供连接归属元数据。[Android VPN 服务](../../../android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt) · [Android 专项调研](2026-12-03-android-per-app-vpn.md) · [TUN 配置](https://sing-box.sagernet.org/configuration/inbound/tun/#include_package) · [包名规则](https://sing-box.sagernet.org/configuration/route/rule/#package_name) |
| iOS | Singcast 使用 `NETunnelProviderManager` 和 `NEPacketTunnelProvider`。Apple 的 Per-App VPN 由 MDM 将受管应用关联到 VPN 配置后生效。桌面进程路径规则的官方支持范围为 Linux、Windows、macOS。[Runner 接入](../../../ios/Runner/AppDelegate.swift) · [Packet Tunnel 扩展](../../../ios/ExtensionProvider/ExtensionProvider.swift) · [Apple VPN 流量路由](https://developer.apple.com/documentation/networkextension/routing-your-vpn-network-traffic) · [路径规则](https://sing-box.sagernet.org/configuration/route/rule/#process_path) |

## 验证记录与待验证项

- 已用 `go version -m linux/core/singcast-core` 校验发布内核包含 sing-box v1.14.7，构建版本对应 singcast-cli v1.3.2 的提交 `0c02763a80e0a8269fffa0362a50dd1674c30577`。
- Linux 发布内核的本机 mixed 入站 TCP 对照访问同一 HTTP 地址。核心日志识别了 `/usr/bin/curl` 和 `/usr/bin/python3.14`。按路径命中的 curl 被 `reject`，代理返回 HTTP 502。未命中的 Python 访问同一目标返回 HTTP 200。该实验覆盖本地进程识别和精确路径规则。
- Linux 隔离网络命名空间测试在创建 veth 时返回 `Unknown device type`。桌面 TUN、Linux `bypass`、Windows 和 macOS 的实际出口仍待验证。
- TUN 验收时，先用 `singcast-core check -c <配置路径>` 校验合并产物，再让两个不同二进制通过 TUN 访问同一目标。使用核心日志中的进程路径、匹配规则和出站，以及服务端观察的源地址，验证命中、未命中和无法识别时的去向。对支持的 IPv4 / IPv6 环境分别测 TCP、UDP，并用新连接验证重载后的行为。Linux 应以发布版 systemd 单元复测。若评估 `bypass`，还应对照核心连接记录和出口抓包，区分内核直通与核心 `direct` 转发。[进程查询日志](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/process_cache.go) · [规则匹配日志](https://github.com/SagerNet/sing-box/blob/v1.14.7/route/route.go) · [预匹配](https://sing-box.sagernet.org/configuration/shared/pre-match/)
