import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:singcast/data/local/app_settings_storage.dart';
import 'package:singcast/domain/enums.dart';
import 'package:singcast/utils/constants.dart';

void main() {
  test('旧设置默认关闭桌面分应用代理并写入空名单', () {
    expect(AppStoredConfig.fromJson({}).toJson()['desktopPerAppProxy'], {
      'mode': 'disabled',
      'paths': <String>[],
    });
  });

  test('桌面分应用策略经过读取、复制和写入后保留模式与路径', () {
    final path = Directory.systemTemp.absolute.path;
    final json = {
      'desktopPerAppProxy': {
        'mode': 'include',
        'paths': [path, path, 'relative'],
      },
    };

    expect(
      AppStoredConfig.fromJson(json).copyWith().toJson(),
      containsPair('desktopPerAppProxy', {
        'mode': 'include',
        'paths': [path],
      }),
    );
  });

  test('旧设置默认关闭分应用代理并完整写入名单', () {
    expect(AppStoredConfig.fromJson({}).toJson()['perAppProxy'], {
      'mode': 'disabled',
      'packageNames': <String>[],
    });
  });

  test('保留非默认分应用策略及损坏值', () {
    final policy = {
      'mode': 'exclude',
      'packageNames': ['example.app'],
    };
    expect(
      AppStoredConfig.fromJson({'perAppProxy': policy})
          .copyWith()
          .toJson()['perAppProxy'],
      policy,
    );
    expect(
      AppStoredConfig.fromJson({'perAppProxy': null}).copyWith().toJson(),
      containsPair('perAppProxy', null),
    );
  });

  test('两端共用的策略样例保留损坏值并规范化有效名单', () {
    final fixtures = jsonDecode(
      File('android/app/src/test/resources/per-app-proxy-settings.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final entry in fixtures.entries) {
      final raw = entry.value as Map<String, dynamic>;
      final config = AppStoredConfig.fromJson(raw);
      switch (entry.key) {
        case 'legacy':
          expect(config.perAppProxy?.mode.name, 'disabled');
        case 'valid':
          expect(config.perAppProxy?.packageNames, ['example.app']);
        default:
          expect(config.perAppProxy, isNull);
          expect(config.toJson()['perAppProxy'], raw['perAppProxy']);
      }
    }
  });

  group('AppStoredConfig autoStart', () {
    test('fromJson 默认值为 false', () {
      final config = AppStoredConfig.fromJson({});
      expect(config.autoStart, false);
    });

    test('fromJson 正确读取 auto-start', () {
      final config = AppStoredConfig.fromJson({'auto-start': true});
      expect(config.autoStart, true);
    });

    test('toJson 在 autoStart=true 时写入 auto-start', () {
      final config = AppStoredConfig.empty().copyWith(autoStart: true);
      final json = config.toJson();
      expect(json['auto-start'], true);
    });

    test('toJson 在 autoStart=false 时写入 auto-start', () {
      final config = AppStoredConfig.empty();
      final json = config.toJson();
      expect(json['auto-start'], false);
    });

    test('copyWith 保留原值', () {
      final config = AppStoredConfig.empty().copyWith(autoStart: true);
      final copied = config.copyWith();
      expect(copied.autoStart, true);
    });
  });

  group('AppStoredConfig tunStack', () {
    test('fromJson 默认值为 mixed', () {
      final config = AppStoredConfig.fromJson({});
      expect(config.tunStack, TunStack.mixed);
    });

    test('fromJson 正确读取 mixed', () {
      final config = AppStoredConfig.fromJson({'tun-stack': 'mixed'});
      expect(config.tunStack, TunStack.mixed);
    });

    test('fromJson 正确读取 system', () {
      final config = AppStoredConfig.fromJson({'tun-stack': 'system'});
      expect(config.tunStack, TunStack.system);
    });

    test('fromJson 未知值回退到 mixed', () {
      final config = AppStoredConfig.fromJson({'tun-stack': 'unknown'});
      expect(config.tunStack, TunStack.mixed);
    });

    test('toJson 在非默认值时写入 tun-stack', () {
      final config = AppStoredConfig.empty().copyWith(
        tunStack: TunStack.gvisor,
      );
      final json = config.toJson();
      expect(json['tun-stack'], 'gvisor');
    });

    test('toJson 在默认 mixed 时写入 tun-stack', () {
      final config = AppStoredConfig.empty();
      final json = config.toJson();
      expect(json['tun-stack'], 'mixed');
    });

    test('copyWith 保留原值', () {
      final config = AppStoredConfig.empty().copyWith(
        tunStack: TunStack.system,
      );
      final copied = config.copyWith();
      expect(copied.tunStack, TunStack.system);
    });
  });

  group('AppStoredConfig ruleSetProxy', () {
    test('fromJson 默认值取 Defaults.ruleSetProxy', () {
      final config = AppStoredConfig.fromJson({});
      expect(config.ruleSetProxy, Defaults.ruleSetProxy);
    });

    test('fromJson 正确读取 rule-set-proxy', () {
      final config = AppStoredConfig.fromJson({
        'rule-set-proxy': 'https://example.com',
      });
      expect(config.ruleSetProxy, 'https://example.com');
    });

    test('toJson 在非默认值时写入 rule-set-proxy', () {
      final config = AppStoredConfig.empty().copyWith(
        ruleSetProxy: 'https://example.com',
      );
      expect(config.toJson()['rule-set-proxy'], 'https://example.com');
    });

    test('toJson 在默认值时也写入 rule-set-proxy', () {
      final config = AppStoredConfig.empty();
      expect(config.toJson()['rule-set-proxy'], Defaults.ruleSetProxy);
    });

    test('toJson 在清空直连时写入空串 rule-set-proxy', () {
      final config = AppStoredConfig.empty().copyWith(ruleSetProxy: '');
      expect(config.toJson()['rule-set-proxy'], '');
    });

    test('copyWith 保留原值', () {
      final config = AppStoredConfig.empty().copyWith(
        ruleSetProxy: 'https://example.com',
      );
      final copied = config.copyWith();
      expect(copied.ruleSetProxy, 'https://example.com');
    });
  });

  group('AppStoredConfig toJson 默认配置', () {
    test('默认配置时包含全部字段', () {
      final json = AppStoredConfig.empty().toJson();
      expect(json.containsKey('selected-file'), true);
      expect(json.containsKey('profiles'), true);
      expect(json['delay-test-url'], Defaults.delayTestUrl);
      expect(json.containsKey('tun-if'), true);
      expect(json['sub-ua'], '');
      expect(json.containsKey('theme-mode'), true);
      expect(json.containsKey('ignored-version'), true);
      expect(json['auto-check-update'], true);
      expect(json.containsKey('locale'), true);
      expect(json['auto-start'], false);
      expect(json['tun-stack'], 'mixed');
      expect(json['rule-set-proxy'], Defaults.ruleSetProxy);
    });
  });

  group('AppStoredConfig subUA', () {
    test('fromJson 缺省时 subUA 为空串，resolvedSubUA 取当前默认值', () {
      final config = AppStoredConfig.fromJson({});
      expect(config.subUA, '');
      expect(config.resolvedSubUA, Defaults.subUA);
    });

    test('toJson 默认配置写入空串 sub-ua（跟随内置默认）', () {
      expect(AppStoredConfig.empty().toJson()['sub-ua'], '');
    });

    test('fromJson 自定义值时 resolvedSubUA 返回自定义值', () {
      final config = AppStoredConfig.fromJson({'sub-ua': 'clash-meta'});
      expect(config.resolvedSubUA, 'clash-meta');
    });

    test('toJson 自定义值时写入 sub-ua', () {
      final config = AppStoredConfig.empty().copyWith(subUA: 'clash-meta');
      expect(config.toJson()['sub-ua'], 'clash-meta');
    });

    test('copyWith 保留原值', () {
      final config = AppStoredConfig.empty().copyWith(subUA: 'clash-meta');
      expect(config.copyWith().subUA, 'clash-meta');
    });

    test('resolvedSubUA 不落盘：默认值仅解析不冻结版本号', () {
      final config = AppStoredConfig.fromJson({});
      expect(config.resolvedSubUA, Defaults.subUA);
      expect(config.toJson()['sub-ua'], isNot(Defaults.subUA));
    });
  });
}
