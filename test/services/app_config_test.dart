import 'dart:convert';
import 'dart:io';

import 'package:singcast/domain/config.dart';
import 'package:singcast/domain/desktop_per_app_proxy_policy.dart';
import 'package:singcast/domain/enums.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/app_config.dart' show perAppProxy;
import 'package:singcast/services/core_config.dart';
import 'package:flutter_test/flutter_test.dart';

const _profileJson = '''
{
  "log": {"level": "debug"},
  "inbounds": [
    {"type": "mixed", "tag": "mixed-in", "listen": "127.0.0.1", "listen_port": 7890}
  ],
  "outbounds": [
    {"type": "direct", "tag": "DIRECT"},
    {"type": "selector", "tag": "PROXY", "outbounds": ["DIRECT"]}
  ],
  "experimental": {
    "clash_api": {"external_controller": "127.0.0.1:9090"}
  }
}
''';

void main() {
  group('mergeProfileConfig sing-box JSON', () {
    test('桌面名单仅改变 TUN 合并产物', () {
      final previous = coreConfig.peek();
      addTearDown(() => coreConfig.value = previous);
      final policy = DesktopPerAppProxyPolicy(PerAppProxyMode.exclude, [
        Platform.resolvedExecutable,
      ]);
      coreConfig.value = SingboxConfig(
        systemProxy: true,
        tun: TunConfig(enable: false),
      );
      expect(
        mergeProfileConfig(_profileJson, desktopPolicy: policy),
        mergeProfileConfig(
          _profileJson,
          desktopPolicy: DesktopPerAppProxyPolicy.disabled,
        ),
      );

      coreConfig.value = SingboxConfig(tun: TunConfig(enable: true));
      final result = jsonDecode(
        mergeProfileConfig(_profileJson, desktopPolicy: policy),
      ) as Map<String, dynamic>;
      expect(result['route']['rules'], [
        {
          'inbound': ['tun-in'],
          'process_path': [
            File(Platform.resolvedExecutable).resolveSymbolicLinksSync(),
          ],
          'action': 'route',
          'outbound': 'DIRECT',
        },
      ]);
    }, skip: !(Platform.isLinux || Platform.isWindows || Platform.isMacOS));

    test('分应用策略不改变普通代理和 TUN 的订阅合并结果', () {
      final previousConfig = coreConfig.value;
      final previousPolicy = perAppProxy.value;
      addTearDown(() {
        coreConfig.value = previousConfig;
        perAppProxy.value = previousPolicy;
      });

      for (final tunEnabled in [false, true]) {
        coreConfig.value = SingboxConfig(
          portEnabled: true,
          tun: TunConfig(enable: tunEnabled),
        );
        perAppProxy.value = PerAppProxyPolicy.disabled;
        final baseline = jsonDecode(mergeProfileConfig(_profileJson));

        for (final mode in [PerAppProxyMode.exclude, PerAppProxyMode.include]) {
          perAppProxy.value = PerAppProxyPolicy(mode, ['example.selected']);
          expect(jsonDecode(mergeProfileConfig(_profileJson)), baseline);
        }
      }
    });

    test('overrides mixed inbound and log level', () {
      coreConfig.value = SingboxConfig(
        mixedPort: 8080,
        logLevel: LogLevel.warning,
        portEnabled: true,
      );
      final result = jsonDecode(mergeProfileConfig(_profileJson));
      final inbounds = (result['inbounds'] as List)
          .cast<Map<String, dynamic>>();
      expect(inbounds.single['listen_port'], 8080);
      expect(result['log']['level'], 'warn');
    });

    test('removes mixed inbound when port disabled', () {
      coreConfig.value = SingboxConfig(portEnabled: false);
      final result = jsonDecode(mergeProfileConfig(_profileJson));
      expect(result['inbounds'], isNull);
    });

    test('injects tun inbound with ipv6 address', () {
      coreConfig.value = SingboxConfig(
        tun: TunConfig(enable: true),
        ipv6: true,
      );
      final result = jsonDecode(mergeProfileConfig(_profileJson));
      final tun = (result['inbounds'] as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((e) => e['type'] == 'tun');
      expect(tun['auto_route'], true);
      expect((tun['address'] as List).length, 2);
    });

    test('tun inbound excludes RFC1918 by default', () {
      coreConfig.value = SingboxConfig(tun: TunConfig(enable: true));
      final result = jsonDecode(mergeProfileConfig(_profileJson));
      final tun = (result['inbounds'] as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((e) => e['type'] == 'tun');
      expect(tun['route_exclude_address'], [
        '10.0.0.0/8',
        '172.16.0.0/12',
        '192.168.0.0/16',
      ]);
    });

    test('injects clash_api when api enabled', () {
      coreConfig.value = SingboxConfig(
        externalController: true,
        externalControllerAddr: '127.0.0.1:9091',
        mode: Mode.global,
      );
      final result = jsonDecode(mergeProfileConfig(_profileJson));
      final api =
          (result['experimental'] as Map)['clash_api'] as Map<String, dynamic>;
      expect(api['external_controller'], '127.0.0.1:9091');
      expect(api['default_mode'], 'Global');
    });
  });
}
