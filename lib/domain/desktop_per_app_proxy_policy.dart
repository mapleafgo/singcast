import 'package:path/path.dart' as p;

import 'per_app_proxy_policy.dart';

class DesktopPerAppProxyPolicy {
  static const disabled = DesktopPerAppProxyPolicy._(
    PerAppProxyMode.disabled,
    [],
  );
  static const settingsKey = 'desktopPerAppProxy';

  final PerAppProxyMode mode;
  final List<String> paths;

  const DesktopPerAppProxyPolicy._(this.mode, this.paths);

  DesktopPerAppProxyPolicy(PerAppProxyMode mode, Iterable<String> paths)
    : this._(mode, List.unmodifiable(paths.where(p.isAbsolute).toSet()));

  static DesktopPerAppProxyPolicy fromJson(Object? value) {
    if (value is! Map) return disabled;
    final paths = value['paths'];
    if (paths is! List || paths.any((path) => path is! String)) return disabled;
    for (final mode in PerAppProxyMode.values) {
      if (mode.name == value['mode']) {
        return DesktopPerAppProxyPolicy(mode, paths.cast<String>());
      }
    }
    return disabled;
  }

  Map<String, Object> toJson() => {'mode': mode.name, 'paths': paths};
}
