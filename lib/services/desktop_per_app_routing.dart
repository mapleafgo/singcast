import 'package:singcast/domain/desktop_per_app_proxy_policy.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/desktop_app_paths.dart';

/// 将本机桌面策略应用到本次连接生成的配置。
void applyDesktopPerAppRouting(
  Map<String, dynamic> config,
  DesktopPerAppProxyPolicy policy,
) {
  if (policy.mode == PerAppProxyMode.disabled) return;
  final paths = policy.paths
      .map(desktopExecutablePath)
      .nonNulls
      .toSet()
      .toList();
  if (paths.isEmpty) return;

  final outbounds = config['outbounds'] as List? ?? <Object>[];
  final route = <String, dynamic>{...?config['route'] as Map<String, dynamic>?};
  final rules = route['rules'] as List? ?? <Object>[];
  String? direct;
  final usedTags = <String>{};
  for (final outbound in outbounds.whereType<Map<String, dynamic>>()) {
    final tag = outbound['tag'];
    if (tag is! String || tag.isEmpty) continue;
    usedTags.add(tag);
    if (outbound['type'] == 'direct') direct ??= tag;
  }
  if (direct == null) {
    direct = 'singcast-desktop-direct';
    for (var suffix = 2; usedTags.contains(direct); suffix++) {
      direct = 'singcast-desktop-direct-$suffix';
    }
    config['outbounds'] = [
      ...outbounds,
      {'type': 'direct', 'tag': direct},
    ];
  }

  final rule = switch (policy.mode) {
    PerAppProxyMode.include => {
      'type': 'logical',
      'mode': 'and',
      'rules': [
        {
          'inbound': ['tun-in'],
        },
        {
          'process_path_regex': [r'(?s)^.+$'],
        },
        {'process_path': paths, 'invert': true},
      ],
      'action': 'route',
      'outbound': direct,
    },
    _ => {
      'inbound': ['tun-in'],
      'process_path': paths,
      'action': 'route',
      'outbound': direct,
    },
  };

  // 保留首条常规出站规则前的处理及原订阅规则相对次序。
  final firstRoute = rules.indexWhere(
    (item) =>
        item is Map &&
        (item['action'] == 'route' ||
            item['action'] == null && item['outbound'] != null),
  );
  route['rules'] = [...rules]
    ..insert(firstRoute < 0 ? rules.length : firstRoute, rule);
  config['route'] = route;
}
