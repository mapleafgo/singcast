import 'package:flutter_test/flutter_test.dart';
import 'package:singcast/services/desktop_per_app_proxy_apply.dart';

void main() {
  Future<List<String>> run({
    String invalid = '',
    bool staleBeforeApply = false,
    bool staleAfterApply = false,
    bool applyFails = false,
    bool saveFails = false,
    bool restoreFails = false,
  }) async {
    final calls = <String>[];
    var current = !staleBeforeApply;
    final result = await commitDesktopPolicy(
      candidate: 'candidate',
      validate: (config) async {
        calls.add('validate $config');
        return invalid;
      },
      apply: (config) async {
        calls.add('apply $config');
        if (staleAfterApply) current = false;
        if (applyFails) throw StateError('apply');
      },
      isCurrent: () => current,
      save: () {
        calls.add('save');
        if (saveFails) throw StateError('save');
      },
      restore: () async {
        calls.add('restore');
        if (restoreFails) throw StateError('restore');
      },
      disconnect: () async => calls.add('disconnect'),
      reportFailure: (_) {},
    );
    return [...calls, result.toString()];
  }

  test('内核接受候选后才写入设置', () async {
    expect(await run(), [
      'validate candidate',
      'apply candidate',
      'save',
      'true',
    ]);
  });

  test('校验失败或提交前订阅切换时保留原配置', () async {
    expect(await run(invalid: 'invalid'), ['validate candidate', 'false']);
    expect(await run(staleBeforeApply: true), ['validate candidate', 'false']);
  });

  test('下发失败或等待内核期间 TUN 状态变化时恢复原配置', () async {
    final expected = [
      'validate candidate',
      'apply candidate',
      'restore',
      'false',
    ];
    expect(await run(applyFails: true), expected);
    expect(await run(staleAfterApply: true), expected);
  });

  test('写入失败时恢复，恢复失败时断开', () async {
    expect(await run(saveFails: true), [
      'validate candidate',
      'apply candidate',
      'save',
      'restore',
      'false',
    ]);
    expect(await run(saveFails: true, restoreFails: true), [
      'validate candidate',
      'apply candidate',
      'save',
      'restore',
      'disconnect',
      'false',
    ]);
  });
}
