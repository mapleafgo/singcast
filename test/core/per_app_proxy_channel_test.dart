import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:singcast/core/lib_core_channel.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/per_app_proxy_apply.dart';
import 'package:singcast/utils/constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(Constants.methodChannelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('应用列表保留包名，查询失败不会被当作空名单', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'listPerAppProxyApps');
      return [
        {'label': '同名应用', 'packageName': 'example.first'},
        {'label': '同名应用', 'packageName': 'example.second'},
      ];
    });
    expect(
      (await LibCoreChannel.listPerAppProxyApps()).map(
        (app) => app['packageName'],
      ),
      ['example.first', 'example.second'],
    );
    messenger.setMockMethodCallHandler(channel, (_) async => []);
    expect(await LibCoreChannel.listPerAppProxyApps(), isEmpty);
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'CORE_ERROR');
    });
    await expectLater(
      LibCoreChannel.listPerAppProxyApps(),
      throwsA(isA<PlatformException>()),
    );
  });
  test('通道按请求标识处理授权，重复授权不会重复回执', () async {
    final directory = Directory.systemTemp.createTempSync('singcast-channel');
    Constants.homeDir = directory;
    addTearDown(() {
      channel.setMethodCallHandler(null);
      directory.deleteSync(recursive: true);
    });
    const codec = StandardMethodCodec();
    Future<Object?> send(String method, String id) {
      final result = Completer<Object?>();
      messenger.handlePlatformMessage(
        channel.name,
        codec.encodeMethodCall(MethodCall(method, id)),
        (reply) =>
            result.complete(reply == null ? null : codec.decodeEnvelope(reply)),
      );
      return result.future;
    }

    var acknowledgements = 0;
    var claims = 0;
    await LibCoreChannel().init();
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'applyPerAppPolicy':
          final id = call.arguments['id'] as String;
          await send('onPerAppPolicyAuthorized', 'old');
          expect(await send('queryPerAppPolicyWrite', 'old'), isNull);
          await send('onPerAppPolicyAuthorized', id);
          await send('onPerAppPolicyAuthorized', id);
          expect(await send('queryPerAppPolicyWrite', id), true);
          return 'applied';
        case 'claimPerAppPolicyWrite':
          return ++claims == 1 ? 5000 : 0;
        case 'finishPerAppPolicyWrite':
          acknowledgements++;
          return null;
      }
      throw StateError(call.method);
    });
    expect(await PerAppProxyApply.apply(PerAppProxyPolicy.disabled), 'applied');
    expect(claims, 2);
    expect(acknowledgements, 1);
  });
}
