import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:singcast/data/local/app_settings_storage.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/per_app_proxy_apply.dart';
import 'package:singcast/utils/constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(Constants.methodChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final candidate = PerAppProxyPolicy(PerAppProxyMode.exclude, ['example.app']);

  test('只有获授权的候选写盘，保存结果可按请求标识核对', () async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-policy-test',
    );
    Constants.homeDir = directory;
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      directory.deleteSync(recursive: true);
    });

    var allow = false;
    String? id;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'applyPerAppPolicy':
          id = call.arguments['id'] as String;
          await PerAppProxyApply.authorize(id!);
          return allow ? 'applied' : 'restored';
        case 'claimPerAppPolicyWrite':
          return allow ? 5000 : 0;
        case 'finishPerAppPolicyWrite':
          expect(call.arguments['saved'], true);
          return null;
      }
      throw StateError(call.method);
    });
    expect(await PerAppProxyApply.apply(candidate), 'restored');
    expect(AppSettingsStorage.load(), isEmpty);
    allow = true;
    expect(await PerAppProxyApply.apply(candidate), 'applied');
    expect(PerAppProxyApply.committed(id!), true);
    expect(AppSettingsStorage.load()['perAppProxy'], candidate.toJson());
  });
  test('写入回执丢失可核对结果，旧请求不能重复写入', () async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-policy-test',
    );
    Constants.homeDir = directory;
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      directory.deleteSync(recursive: true);
    });
    String? id;
    var acknowledgements = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'applyPerAppPolicy':
          id = call.arguments['id'] as String;
          await expectLater(
            PerAppProxyApply.authorize(id!),
            throwsA(isA<PlatformException>()),
          );
          expect(PerAppProxyApply.committed(id!), true);
          await PerAppProxyApply.authorize(id!);
          return 'applied';
        case 'claimPerAppPolicyWrite':
          return 5000;
        case 'finishPerAppPolicyWrite':
          acknowledgements++;
          throw PlatformException(code: 'CALLBACK_LOST');
      }
      throw StateError(call.method);
    });
    expect(await PerAppProxyApply.apply(candidate), 'applied');
    await PerAppProxyApply.authorize(id!);
    expect(acknowledgements, 1);
    expect(
      AppStoredConfig.fromJson(AppSettingsStorage.load())
          .perAppProxy
          ?.packageNames,
      ['example.app'],
    );
  });
  test('后台仍等待写入结果时，断开保存不覆盖已提交策略', () async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-policy-test',
    );
    Constants.homeDir = directory;
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      directory.deleteSync(recursive: true);
    });
    final old = PerAppProxyPolicy(PerAppProxyMode.include, ['example.other']);
    AppSettingsStorage.save({'perAppProxy': old.toJson()});
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'hasPendingPerAppPolicyWrite');
      return true;
    });
    await expectLater(
      PerAppProxyApply.saveWhenDisconnected(candidate),
      throwsA(isA<StateError>()),
    );
    expect(
      AppStoredConfig.fromJson(AppSettingsStorage.load()).perAppProxy?.toJson(),
      old.toJson(),
    );
  });
  test('授权尚未使用时核对取消，迟到的授权响应不会写盘', () async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-policy-test',
    );
    Constants.homeDir = directory;
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      directory.deleteSync(recursive: true);
    });
    final old = PerAppProxyPolicy(PerAppProxyMode.include, ['example.other']);
    AppSettingsStorage.save({'perAppProxy': old.toJson()});
    final result = Completer<int>();
    final waiting = Completer<void>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'applyPerAppPolicy':
          final id = call.arguments['id'] as String;
          final authorization = PerAppProxyApply.authorize(id);
          await waiting.future;
          expect(PerAppProxyApply.committed(id), false);
          result.complete(5000);
          await authorization;
          return 'cancelled';
        case 'claimPerAppPolicyWrite':
          waiting.complete();
          return result.future;
      }
      fail('已作废的请求不应回传写入结果：${call.method}');
    });
    expect(await PerAppProxyApply.apply(candidate), 'cancelled');
    expect(AppSettingsStorage.load()['perAppProxy'], old.toJson());
  });
}
