/// 应用在线候选配置，只有配置有效且会话未变化时才提交设置。
Future<bool> commitDesktopPolicy({
  required String candidate,
  required Future<String> Function(String) validate,
  required Future<void> Function(String) apply,
  required bool Function() isCurrent,
  required void Function() save,
  required Future<void> Function() restore,
  required Future<void> Function() disconnect,
  required void Function(Object) reportFailure,
}) async {
  var attempted = false;
  try {
    final validation = await validate(candidate);
    if (validation.isNotEmpty) {
      reportFailure(validation);
      return false;
    }
    if (!isCurrent()) return false;
    attempted = true;
    await apply(candidate);
    if (!isCurrent()) throw StateError('连接状态已改变');
    save();
    return true;
  } catch (error) {
    reportFailure(error);
    if (!attempted) return false;
    try {
      await restore();
    } catch (error) {
      reportFailure(error);
      await disconnect();
    }
    return false;
  }
}
