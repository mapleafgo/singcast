enum PerAppProxyMode { disabled, exclude, include }

class PerAppProxyPolicy {
  static const disabled = PerAppProxyPolicy._(PerAppProxyMode.disabled, []);
  static const settingsKey = 'perAppProxy';

  final PerAppProxyMode mode;
  final List<String> packageNames;

  const PerAppProxyPolicy._(this.mode, this.packageNames);

  PerAppProxyPolicy(PerAppProxyMode mode, Iterable<String> packageNames)
    : this._(
        mode,
        List.unmodifiable(
          packageNames.where((name) => name.trim().isNotEmpty).toSet(),
        ),
      );

  /// 读取磁盘策略。损坏值交由设置层保留并提示用户修复。
  static PerAppProxyPolicy? tryParse(Object? value) {
    if (value is! Map) return null;
    final names = value['packageNames'];
    if (names is! List || names.any((name) => name is! String)) return null;
    for (final mode in PerAppProxyMode.values) {
      if (mode.name == value['mode']) {
        return PerAppProxyPolicy(mode, names.cast<String>());
      }
    }
    return null;
  }

  /// 以 Android VPN 服务共用的格式写入策略。
  Map<String, Object> toJson() => {
    'mode': mode.name,
    'packageNames': packageNames,
  };
}
