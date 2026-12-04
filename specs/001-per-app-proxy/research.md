# Android 分应用代理技术研究

## 使用 sing-box 的 Android TUN 包名字段

- **决定**：以 sing-box 的 TUN 入站结构表示分应用策略，`auto_route` 保持启用。
  仅接管映射为 `include_package`，排除映射为 `exclude_package`。两字段互斥，关闭或空排除名单时都省略。
  本机设置决定受管 TUN 入站的包名字段，运行时覆盖同名字段，原始订阅和基础缓存照常保存。
- **依据**：sing-box 文档将两字段定义为 Android TUN 的包名过滤，要求开启 `auto_route`。
  现有 `mergeProfileConfig` 重建受管的 `tun-in`，可在 Android 公共启动路径对该入站投影本机策略。 [sing-box TUN 文档](https://sing-box.sagernet.org/configuration/inbound/tun/#include_package)
- **集成**：当前 Singcast 由 Kotlin 建立 TUN，再通过 `setTunFd` 交给内核。相邻 `singcast-cli` 源码的
  `PlatformIO.OpenInterface` 接收外部 fd。Android 服务应从同一份生效配置读取包名字段，
  映射到 `VpnService.Builder`，并把该配置交给内核。热重载沿用活动策略快照。
  实现阶段须用 CI 固定版本的 Android AAR 验证该路径。
- **边界**：仅接管名单为空须停止，避免系统默认全量接管。系统 VPN 锁定可能阻断未接管应用。 [Android VPN 指南](https://developer.android.com/develop/connectivity/vpn#per-app)
- **备选方案**：`route.rules` 的 `package_name` 是进入内核后的路由匹配，不能替代 TUN 接管范围。

## 应用选择范围

- **决定**：通过原生包管理器查询当前用户可见且有启动入口的应用，以包名去重，返回名称与包名。使用针对启动入口的包可见性声明，已保存但当前不可选的条目仍显示其包名。列表仅在设备本地使用。
- **依据**：首版面向用户可以主动打开的视频、购物等应用。系统组件、无启动入口应用和其他用户资料中的应用不在选择范围内。包可见性声明需按实际查询范围配置。 [Android 包可见性文档](https://developer.android.com/training/package-visibility/declaring)
- **备选方案**：广泛包可见性会扩大可枚举范围，首版的主要用例可由启动入口查询覆盖。

## 独立于启动入口的持久化与恢复

- **决定**：沿用 `settings.json` 作为已保存策略的唯一持久化来源。由 Android VPN 服务使用现有 `TileConfigReader` 的设置读取逻辑获取已提交策略。在线候选策略只进入服务内存，成功建立 VPN 且核心启动后再提交；磁贴和始终开启启动只读已提交值。
- **依据**：主界面、磁贴与始终开启最终都进入 `SingcastVpnService.connect`。现有 `MainActivity.connectVpn` 通道回执不能作为隧道已经建立的依据，须以服务确认的启动结果为准。复用成功和停止通知，并补足请求关联和失败结果。Android 端维护当前会话的已应用快照，配置热重载沿用该快照。在线变更须与热重载、断开及撤权协调，防止旧请求覆盖新状态。
- **提交边界**：保留 Flutter 作为设置的单一写入方，复用现有原子替换。由原生服务串行裁定提交授权与取消，
  授权后按磁盘结果确认最终策略。授权前取消保留旧策略，授权后断开只终止会话。
  回执丢失时通过已提交文件和实际服务状态核对，避免根据通道超时误回滚。
- **备选方案**：仅在 Flutter 连接参数中携带策略会遗漏无 Flutter 进程的入口。独立持久化副本或原生与 Flutter 同时写入配置会增加同步冲突。

## 对性能诉求的验证

- **决定**：验收先检查客户端请求的实际路径。延迟对照使用同一设备、应用、网络与操作流程，记录重复测量结果。
- **依据**：Issue 中的加载延迟是用户报告的现象，当前资料无法确定成因或改善幅度。
- **备选方案**：将特定应用的延迟降幅设为发布门槛会受到服务端和网络波动影响。

## Android 10 版本边界

- **决定**：以 API 29 为最低安装版本，保留现有目标版本。核对应用、插件与内核 AAR 的最低版本要求，并以实际安装和建连验证。
- **应用列表**：使用最低版本支持的启动入口查询，沿用包名去重与显示规则。现有 `ResolveInfoFlags` 重载要求 API 33。 [PackageManager](https://developer.android.com/reference/android/content/pm/PackageManager)
- **通知权限**：运行时通知授权仅在 API 33 起请求。VPN 系统授权仍由各连接入口处理。 [通知运行时权限](https://developer.android.com/develop/ui/views/notifications/notification-permission)
- **磁贴授权**：API 34 起使用 `PendingIntent` 重载，较早系统使用 `Intent` 重载。 [TileService](https://developer.android.com/reference/android/service/quicksettings/TileService)
- **评估过的方案**：只降低安装版本会漏掉运行时接口差异。按系统版本处理权限与磁贴接口，并用两个系统层级验收。
- **物理网络监听**：API 31 起沿用系统最佳匹配回调。API 29–30 通过带 `NOT_VPN` 条件的网络请求监听物理网络，注册与注销使用同一回调。低版本网络请求使用 `CHANGE_NETWORK_STATE`。
- **前台 VPN 服务**：API 34 起显式传入 `specialUse` 类型。API 29–33 使用两参数启动接口。
