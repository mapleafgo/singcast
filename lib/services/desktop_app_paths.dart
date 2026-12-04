import 'dart:io';

import 'package:path/path.dart' as p;

bool get supportsDesktopPerAppProxy =>
    supportsDesktopPerAppProxyOn(Platform.operatingSystem);

bool supportsDesktopPerAppProxyOn(String platform) =>
    const {'linux', 'windows', 'macos'}.contains(platform);

String desktopAppName(String path) => p.basename(path);

bool isDesktopAppPathAvailable(String path) =>
    desktopExecutablePath(path) != null;

/// 保留用户选择的原路径，匹配时使用系统解析后的可执行文件路径。
String? desktopExecutablePath(String path) {
  if (!p.isAbsolute(path)) return null;
  final file = File(path);
  try {
    final stat = file.statSync();
    if (stat.type != FileSystemEntityType.file) return null;
    if (!Platform.isWindows && stat.mode & 0x49 == 0) return null;
    return file.resolveSymbolicLinksSync();
  } on FileSystemException {
    return null;
  }
}
