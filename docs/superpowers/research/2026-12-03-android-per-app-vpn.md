# Issue #74 Android 分应用 VPN 调研

Issue #74 希望将指定应用的流量从源头分开，减少视频、直播和购物应用的连接进入规则匹配。Android 的分应用 VPN 可在流量进入 TUN 前按包名筛选，与该需求吻合。抖音评论区加载缓慢的成因和延迟改善幅度仍需实机对照验证。[Issue #74](https://github.com/mapleafgo/singcast/issues/74) · [Android 分应用 VPN](https://developer.android.com/develop/connectivity/vpn#per-app)

## Android 的行为

`VpnService.Builder` 提供互斥的两种模式。调用 `addAllowedApplication` 后，只有允许列表中的应用进入 VPN。调用 `addDisallowedApplication` 后，排除列表中的应用从 VPN 外访问网络，其余应用按 VPN 路由处理。未设置任何列表时，符合 VPN 路由的应用流量默认进入 VPN。列表应在 `establish()` 前写入，变更列表需要重建 VPN。如果系统启用「阻止不使用 VPN 的连接」，VPN 外的应用流量可能被系统阻断。[Android 分应用 VPN](https://developer.android.com/develop/connectivity/vpn#per-app) · [Android 阻断规则](https://developer.android.com/develop/connectivity/vpn#blocked)

Builder 添加的包名必须已安装。允许模式需要显式处理空列表以及包被卸载等导致零项成功添加的情况，否则 Builder 仍可能按无名单处理，将所有符合路由条件的应用纳入 VPN。产品可在连接前拒绝这种允许列表并提示用户检查选择。已安装应用选择器还受 Android 包可见性约束，应用的展示范围应随目标 Android 版本和包查询方式单独验证。[Android 分应用 VPN](https://developer.android.com/develop/connectivity/vpn#per-app) · [Android 包可见性](https://developer.android.com/training/package-visibility)

## 上游客户端

| 客户端 | 包策略如何进入 Android VPN |
| --- | --- |
| sing-box for Android（SFA） | 官方文档说明图形界面可以覆盖 TUN 的 `include_package` 和 `exclude_package`。随后 `VPNService.openTun(options)` 在 `autoRoute` 分支读取 `TunOptions.includePackage` 和 `excludePackage`，逐项调用 Builder 的允许或排除方法，并捕获 `NameNotFoundException`。[SFA 功能文档](https://sing-box.sagernet.org/clients/android/features/#per-app-proxy) · [SFA VPNService.kt](https://github.com/SagerNet/sing-box-for-android/blob/c59b6651e4faa7b5c8d6a826575692e2a9a4251e/app/src/main/java/io/nekohasekai/sfa/bg/VPNService.kt) |
| v2rayNG | `CoreVpnService.configurePerAppProxy` 直接读取本地 MMKV 的分应用开关、包名集合和绕过开关，然后设置 Builder。关闭或未选择时排除客户端自己的包。绕过模式将自身加入排除名单，代理模式将自身从允许名单移除。[v2rayNG CoreVpnService.kt](https://github.com/2dust/v2rayNG/blob/deb7dfa031d4fb97f34b0d6df3ffe697e0c60941/V2rayNG/app/src/main/java/com/v2ray/ang/service/CoreVpnService.kt) |
| Hiddify | Android 服务的 `openTun(options)` 持有 Builder，原生辅助方法分别调用 `addAllowedApplication` 和 `addDisallowedApplication`，且允许名单跳过自身包名。[Hiddify VPNService.kt](https://github.com/hiddify/hiddify-app/blob/66c17f83a55233ef4a1c80a4606df811227cc210/android/app/src/main/kotlin/com/hiddify/hiddify/bg/VPNService.kt) |

## 核心字段与 singcast 的接入点

- `inbounds[].include_package` 和 `exclude_package` 属于 sing-box TUN 入站，作用是限定进入 TUN 的 Android 应用，官方文档要求开启 `auto_route`。SFA 的平台实现将这些选项落实到 Android Builder。[sing-box TUN 入站](https://sing-box.sagernet.org/configuration/inbound/tun/#include_package) · [SFA VPNService.kt](https://github.com/SagerNet/sing-box-for-android/blob/c59b6651e4faa7b5c8d6a826575692e2a9a4251e/app/src/main/java/io/nekohasekai/sfa/bg/VPNService.kt)
- `route.rules[].package_name` 匹配已进入 sing-box 路由处理的 Android 流量。即使规则将连接指向 `direct` 出站，连接仍经过 TUN 和核心，因此这个字段适用于核心内按应用选择出站。[sing-box 路由规则](https://sing-box.sagernet.org/configuration/route/rule/#package_name)
- singcast 当前由 Kotlin 的 `SingcastVpnService.establishTun()` 创建 Android VPN，再给核心传入预建 TUN 的文件描述符。Android CI 使用的 `singcast-cli v1.3.2` 在 `PlatformIO.OpenInterface` 中把预设描述符交给 `tun.New`。据此推断，仅在生成的 JSON 中填写 TUN 包名字段，无法改变此链路中已经建立的 Android VPN 的应用名单。[Android 服务](../../../android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt#L270) · [CI 核心版本](../../../.github/workflows/build.yml#L23) · [singcast-cli OpenInterface](https://github.com/mapleafgo/singcast-cli/blob/v1.3.2/core/platform.go)
- 对 #74，接入点是 `establishTun()` 中 `Builder.establish()` 之前。建议将应用策略作为 Android 本地设置，统一用于初次连接、磁贴冷启动以及 `refreshConfig` 重建 TUN 的路径。应继续使用现有的 `protect(fd)` 出站 socket 机制，并验证名单变更重新建立 VPN 后的实际流量路径。[Android 服务](../../../android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt) · [磁贴连接](../../../android/app/src/main/kotlin/cn/mapleafgo/singcast/TileVpnConnector.kt) · [Android VPN 建立流程](https://developer.android.com/develop/connectivity/vpn#connect)

## 对 Singcast 的适用性

SFA 的字段语义和 Android 执行方式适合 Singcast。两边可以共用 `include_package` / `exclude_package` 的含义，同时沿用 Singcast 由 Kotlin 建立 VPN、向核心传入 FD 的方式。把建立 VPN 的控制权改为核心回调会扩大移动端启动链路的改动范围，对 #74 的流量绕过没有额外收益。[SFA VPNService.kt](https://github.com/SagerNet/sing-box-for-android/blob/c59b6651e4faa7b5c8d6a826575692e2a9a4251e/app/src/main/java/io/nekohasekai/sfa/bg/VPNService.kt) · [Singcast Android 服务](../../../android/app/src/main/kotlin/cn/mapleafgo/singcast/SingcastVpnService.kt#L270)

- **配置兼容是额外工作。** `mergeProfileConfig()` 目前会丢弃配置里的 TUN 入站并重新生成。首版可将 Android 本地选择写入生成的 TUN 字段，从而复用配置校验、下发和缓存链路。如果以后提供「跟随配置」，需要明确定义从哪个原始 TUN 入站提取字段，以及本地如何明确关闭配置提供的名单。直接继承远程订阅里的名单会让订阅影响设备上哪些应用绕过 VPN，适合由用户显式选择。[配置合并](../../../lib/services/core_config.dart#L318) · [配置重载](../../../lib/services/core_reload.dart#L94)
- **同一份生效策略要覆盖冷启动和重载。** Android 可以从每次建连传入的已合并配置读取名单。快捷磁贴和系统始终开启 VPN 从 `cache-tun.json` 启动，因此 VPN 关闭时修改名单后也要保证缓存更新；重载时应在建立新接口前验证互斥条件与仅纳入模式的有效包数。[VPN 缓存](../../../lib/services/core_reload.dart#L41) · [磁贴配置](../../../android/app/src/main/kotlin/cn/mapleafgo/singcast/TileConfig.kt#L15) · [Android 分应用 VPN](https://developer.android.com/develop/connectivity/vpn#per-app)

建议 #74 首版采用本地排除名单和 SFA 兼容的 TUN 字段，优先验证流量绕过和冷启动一致性。仅纳入模式、导入配置继承和自动扫描可各自按需求评估。以上判断基于源码，缓存一致性和 Android 真机流量仍需在实现后验证。
