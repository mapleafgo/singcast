import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:singcast/data/local/app_settings_storage.dart';
import 'package:singcast/domain/desktop_per_app_proxy_policy.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/app_config.dart';
import 'package:singcast/utils/constants.dart';

import 'package:singcast/i18n/strings.g.dart';
import 'package:singcast/presentation/pages/settings_page.dart';
import 'package:singcast/presentation/widgets/per_app_proxy_controls.dart';
import 'package:singcast/presentation/widgets/desktop_per_app_proxy_settings.dart';

void createExecutable(String path) {
  File(path).createSync(recursive: true);
  if (!Platform.isWindows) {
    expect(Process.runSync('chmod', ['+x', path]).exitCode, 0);
  }
}

Widget _buildPolicyPage(BuildContext context) => const DesktopPerAppProxyPage();

void main() {
  testWidgets('Linux 设置页使用桌面路径入口', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();
    expect(find.byType(PerAppProxySettingsTile), findsOneWidget);
    await tester.tap(find.byType(PerAppProxySettingsTile));
    await tester.pumpAndSettle();
    expect(find.byType(DesktopPerAppProxyPage), findsOneWidget);
  }, skip: !Platform.isLinux);

  testWidgets('桌面策略在关闭 TUN 时提示暂停并拒绝空名单接管', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(pageBuilder: _buildPolicyPage),
        ),
      ),
    );

    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    expect(find.text(t.settings.desktopPerAppPaused), findsOneWidget);

    await tester.tap(find.text(t.settings.perAppProxyDisabled));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.desktopPerAppInclude).last);
    await tester.pumpAndSettle();

    expect(find.text(t.settings.perAppProxyEmptyInclude), findsOneWidget);
    expect(find.text(t.settings.desktopPerAppUnknown), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      null,
    );
  });

  testWidgets('保留同名条目的独立路径并标明已失效的路径', (tester) async {
    final home = Directory.systemTemp.createTempSync('singcast-desktop-ui-');
    final active = desktopPerAppProxy.peek();
    addTearDown(() {
      desktopPerAppProxy.value = active;
      home.deleteSync(recursive: true);
    });

    final installed = p.join(home.path, 'a', 'probe');
    final removed = p.join(home.path, 'b', 'probe');
    createExecutable(installed);
    desktopPerAppProxy.value = DesktopPerAppProxyPolicy(
      PerAppProxyMode.exclude,
      [installed, removed],
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(pageBuilder: _buildPolicyPage),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    expect(find.text('probe'), findsNWidgets(2));
    expect(find.text(installed), findsOneWidget);
    expect(
      find.text('$removed\n${t.settings.perAppProxyUnavailable}'),
      findsOneWidget,
    );
    final remove = find.byTooltip('Delete').last;
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('probe'), findsOneWidget);
    expect(desktopPerAppProxy.peek().paths, [installed, removed]);
  });

  testWidgets('重复选择只保留一项，替换失效条目后可保存并恢复', (tester) async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-path-picker-',
    );
    final previous = desktopPerAppProxy.peek();
    Constants.homeDir = directory;
    addTearDown(() {
      desktopPerAppProxy.value = previous;
      directory.deleteSync(recursive: true);
    });
    final old = p.join(directory.path, 'old');
    final first = p.join(directory.path, 'first');
    final replacement = p.join(directory.path, 'replacement');
    createExecutable(first);
    createExecutable(replacement);
    desktopPerAppProxy.value = DesktopPerAppProxyPolicy(
      PerAppProxyMode.exclude,
      [old, first],
    );
    final picks = [first, replacement].iterator;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(
            pageBuilder: (_) => DesktopPerAppProxyPage(
              pickExecutable: () async =>
                  picks.moveNext() ? picks.current : null,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.desktopPerAppAdd));
    await tester.pumpAndSettle();
    expect(find.text(first), findsOneWidget);

    await tester.tap(find.text('old'));
    await tester.pumpAndSettle();
    expect(find.text('old'), findsNothing);
    expect(find.text(replacement), findsOneWidget);

    await tester.tap(find.text(t.settings.desktopPerAppExclude));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.perAppProxyDisabled).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final persisted = AppStoredConfig.fromJson(AppSettingsStorage.load());
    expect(persisted.desktopPerAppProxy.mode, PerAppProxyMode.disabled);
    expect(persisted.desktopPerAppProxy.paths, [first, replacement]);

    desktopPerAppProxy.value = persisted.desktopPerAppProxy;
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    expect(find.text(first), findsOneWidget);
    expect(find.text(replacement), findsOneWidget);
  });

  testWidgets('策略写入失败时保留已提交名单并显示反馈', (tester) async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-policy-fail-',
    );
    final previous = desktopPerAppProxy.peek();
    Constants.homeDir = directory;
    addTearDown(() {
      desktopPerAppProxy.value = previous;
      directory.deleteSync(recursive: true);
    });
    final path = p.join(directory.path, 'probe');
    createExecutable(path);
    desktopPerAppProxy.value = DesktopPerAppProxyPolicy(
      PerAppProxyMode.exclude,
      [path],
    );
    Directory(p.join(directory.path, '${Constants.appSettings}.tmp'))
        .createSync();

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(pageBuilder: _buildPolicyPage),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(find.text(t.settings.perAppProxySaveError), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(desktopPerAppProxy.peek().paths, [path]);
  });

  testWidgets('文件选择未结束时显示进度并禁止提交', (tester) async {
    final picked = Completer<String?>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(
            pageBuilder: (_) =>
                DesktopPerAppProxyPage(pickExecutable: () => picked.future),
          ),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.desktopPerAppAdd));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      null,
    );

    picked.complete(null);
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });
}
