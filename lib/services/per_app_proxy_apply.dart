import 'package:flutter/services.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/app_config.dart';
import 'package:singcast/utils/constants.dart';

class PerAppProxyApply {
  static const _channel = MethodChannel(Constants.methodChannelName);
  static int _sequence = 0;
  static String? _pendingId;
  static PerAppProxyPolicy? _candidate;
  static String? _lastId;
  static bool? _lastSaved;

  /// 请求 VPN 重连，收到原生终态后返回。
  static Future<String> apply(PerAppProxyPolicy candidate) async {
    if (_pendingId != null) return 'busy';
    final id = '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
    _pendingId = id;
    _candidate = candidate;
    try {
      return await _channel.invokeMethod<String>('applyPerAppPolicy', {
            'id': id,
            'policy': candidate.toJson(),
          }) ??
          'disconnected';
    } finally {
      _pendingId = null;
      _candidate = null;
    }
  }

  /// 原生服务确认候选 VPN 已启动后，核对授权并同步提交。
  static Future<void> authorize(String id) async {
    if (_pendingId != id) return;
    final elapsed = Stopwatch()..start();
    final remaining = await _channel.invokeMethod<int>(
      'claimPerAppPolicyWrite',
      {'id': id},
    );
    if (remaining == null || remaining <= 0 || _lastId == id) return;
    var saved = false;
    try {
      final policy = _candidate;
      if (_pendingId == id &&
          policy != null &&
          elapsed.elapsedMilliseconds < remaining) {
        savePerAppProxy(policy);
        saved = true;
      }
    } catch (_) {
      saved = false;
    }
    _lastId = id;
    _lastSaved = saved;
    await _channel.invokeMethod<void>('finishPerAppPolicyWrite', {
      'id': id,
      'saved': saved,
    });
  }

  /// 回执丢失时，原生服务按请求标识核对已经结束的写入。
  static bool? committed(String id) {
    if (_lastId == id) return _lastSaved;
    if (_pendingId != id) return null;
    // 写盘在当前 isolate 内同步完成；查询可交错的阶段只有等待授权。
    _lastId = id;
    _lastSaved = false;
    return false;
  }

  /// 等待写入结果期间禁止以「已断开」入口覆盖策略。
  static Future<void> saveWhenDisconnected(PerAppProxyPolicy candidate) async {
    if (_pendingId != null ||
        await _channel.invokeMethod<bool>('hasPendingPerAppPolicyWrite') ==
            true) {
      throw StateError('PER_APP_COMMIT_PENDING');
    }
    savePerAppProxy(candidate);
  }
}
