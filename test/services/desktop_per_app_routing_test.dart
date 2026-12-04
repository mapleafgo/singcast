import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:singcast/domain/desktop_per_app_proxy_policy.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/desktop_per_app_routing.dart';
import 'package:singcast/services/desktop_app_paths.dart';

void main() {
  final path = File(Platform.resolvedExecutable).resolveSymbolicLinksSync();

  test('仅桌面平台启用进程路径策略', () {
    for (final platform in ['linux', 'windows', 'macos']) {
      expect(supportsDesktopPerAppProxyOn(platform), isTrue);
    }
    for (final platform in ['android', 'ios', 'fuchsia']) {
      expect(supportsDesktopPerAppProxyOn(platform), isFalse);
    }
  });

  test('直连规则保留订阅原顺序并避开出站标签冲突', () {
    final before = {'domain': 'before.example', 'action': 'reject'};
    final proxy = {'action': 'route', 'outbound': 'singcast-desktop-direct'};
    final after = {'domain': 'after.example', 'action': 'reject'};
    final config = <String, dynamic>{
      'route': {
        'rules': [before, proxy, after],
      },
      'outbounds': [
        {'type': 'socks', 'tag': 'singcast-desktop-direct'},
      ],
    };

    applyDesktopPerAppRouting(
      config,
      DesktopPerAppProxyPolicy(PerAppProxyMode.exclude, [path]),
    );

    expect(config['route']['rules'], [
      before,
      {
        'inbound': ['tun-in'],
        'process_path': [path],
        'action': 'route',
        'outbound': 'singcast-desktop-direct-2',
      },
      proxy,
      after,
    ]);
    expect(config['outbounds'].last, {
      'type': 'direct',
      'tag': 'singcast-desktop-direct-2',
    });
  });

  test('仅指定模式同时要求来源已识别与路径不在名单', () {
    final config = <String, dynamic>{
      'outbounds': [
        {'type': 'direct', 'tag': 'existing'},
      ],
    };
    applyDesktopPerAppRouting(
      config,
      DesktopPerAppProxyPolicy(PerAppProxyMode.include, [path]),
    );
    final rule = config['route']['rules'].single;
    expect(rule['rules'], [
      {
        'inbound': ['tun-in'],
      },
      {
        'process_path_regex': [r'(?s)^.+$'],
      },
      {
        'process_path': [path],
        'invert': true,
      },
    ]);
    expect(rule['outbound'], 'existing');
    expect(config['outbounds'], hasLength(1));
  });

  test('关闭及无可用路径时保留订阅路由', () {
    final config = <String, dynamic>{};
    applyDesktopPerAppRouting(config, DesktopPerAppProxyPolicy.disabled);
    applyDesktopPerAppRouting(
      config,
      DesktopPerAppProxyPolicy(PerAppProxyMode.include, []),
    );
    expect(config, isEmpty);
  });

  test('Unix 路径检查忽略普通文件，解析符号链接', () {
    final home = Directory.systemTemp.createTempSync('singcast-route-links-');
    addTearDown(() => home.deleteSync(recursive: true));
    final regular = File('${home.path}/regular')..createSync();
    final link = Link('${home.path}/alias')..createSync(path);
    final config = <String, dynamic>{};

    applyDesktopPerAppRouting(
      config,
      DesktopPerAppProxyPolicy(PerAppProxyMode.exclude, [
        regular.path,
        link.path,
        path,
      ]),
    );

    expect(config['route']['rules'].single['process_path'], [path]);
  }, skip: Platform.isWindows);
}
