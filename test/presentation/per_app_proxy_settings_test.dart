import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:singcast/i18n/strings.g.dart';
import 'package:singcast/data/local/app_settings_storage.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/services/app_config.dart';
import 'package:singcast/presentation/widgets/per_app_proxy_controls.dart';
import 'package:singcast/presentation/widgets/per_app_proxy_settings.dart';
import 'package:singcast/presentation/pages/settings_page.dart';
import 'package:singcast/utils/constants.dart';

Widget _buildPolicyPage(BuildContext context) => const AndroidPerAppProxyPage();

void main() {
  testWidgets('非 Android 设置页不打开 Android 分应用编辑器', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();
    final entry = find.byType(PerAppProxySettingsTile);
    if (entry.evaluate().isNotEmpty) {
      await tester.tap(entry);
      await tester.pumpAndSettle();
    }
    expect(find.byType(AndroidPerAppProxyPage), findsNothing);
  }, skip: Platform.isAndroid);

  testWidgets('按包名查找同名应用，空接管名单不能保存', (tester) async {
    const channel = MethodChannel(Constants.methodChannelName);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isVpnLockdown') return true;
      return [
        {'label': '同名应用', 'packageName': 'example.first'},
        {'label': '同名应用', 'packageName': 'example.second'},
      ];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(pageBuilder: _buildPolicyPage),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    expect(find.text(t.settings.perAppProxyLockdown), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'example.second');
    await tester.pumpAndSettle();
    expect(find.text('example.first'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(CheckboxListTile),
        matching: find.text('example.second'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.byWidgetPredicate((widget) => widget is DropdownButton),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.perAppProxyInclude).last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });
  testWidgets('搜索、多选及切换到关闭后仍保留已选包名', (tester) async {
    final directory = Directory.systemTemp.createTempSync(
      'singcast-per-app-ui',
    );
    Constants.homeDir = directory;
    perAppProxy.value = PerAppProxyPolicy(PerAppProxyMode.exclude, [
      'example.unavailable',
    ]);
    const channel = MethodChannel(Constants.methodChannelName);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'listPerAppProxyApps') return false;
      return [
        {'label': '双应用', 'packageName': 'example.first'},
        {'label': '双应用', 'packageName': 'example.second'},
      ];
    });
    addTearDown(() {
      perAppProxy.value = PerAppProxyPolicy.disabled;
      messenger.setMockMethodCallHandler(channel, null);
      directory.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(pageBuilder: _buildPolicyPage),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    expect(find.text(t.settings.perAppProxyUnavailable), findsOneWidget);
    await tester.enterText(find.byType(TextField), '双应用');
    await tester.pumpAndSettle();
    final rows = find.byType(CheckboxListTile);
    expect(rows, findsNWidgets(2));
    await tester.tap(rows.first);
    await tester.tap(rows.last);
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is DropdownButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.perAppProxyInclude).last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<CheckboxListTile>(rows)
          .every((row) => row.value == true),
      isTrue,
    );
    await tester.tap(find.byWidgetPredicate((w) => w is DropdownButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.perAppProxyDisabled).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final saved = AppStoredConfig.fromJson(AppSettingsStorage.load())
        .perAppProxy!;
    expect(saved.mode, PerAppProxyMode.disabled);
    expect(
      saved.packageNames,
      unorderedEquals([
        'example.first',
        'example.second',
        'example.unavailable',
      ]),
    );
  });

  testWidgets('在线提交期间显示进度，恢复旧策略后说明结果', (tester) async {
    vpnConnected.value = true;
    final outcome = Completer<String>();
    const channel = MethodChannel(Constants.methodChannelName);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'listPerAppProxyApps':
          return [];
        case 'applyPerAppPolicy':
          return outcome.future;
        default:
          return false;
      }
    });
    addTearDown(() {
      vpnConnected.value = false;
      messenger.setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PerAppProxySettingsTile(pageBuilder: _buildPolicyPage),
        ),
      ),
    );
    await tester.tap(find.text(t.settings.perAppProxyTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
      isNull,
    );
    outcome.complete('restored');
    await tester.pumpAndSettle();
    expect(find.text(t.settings.perAppProxyRestored), findsOneWidget);
  });
}
