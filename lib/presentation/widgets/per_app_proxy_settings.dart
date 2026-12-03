import 'package:flutter/material.dart';
import 'package:singcast/core/lib_core_channel.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/data/local/app_settings_storage.dart';
import 'package:singcast/i18n/strings.g.dart';
import 'package:singcast/services/app_config.dart';
import 'package:singcast/services/per_app_proxy_apply.dart';

class PerAppProxySettingsTile extends StatelessWidget {
  const PerAppProxySettingsTile({super.key});

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _PerAppProxyPage()));
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(t.settings.perAppProxyTitle),
    onTap: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _PerAppProxyPage())),
  );
}

class _PerAppProxyPage extends StatefulWidget {
  const _PerAppProxyPage();

  @override
  State<_PerAppProxyPage> createState() => _PerAppProxyPageState();
}

class _PerAppProxyPageState extends State<_PerAppProxyPage> {
  late final _installed = LibCoreChannel.listPerAppProxyApps();
  late final _lockdown = LibCoreChannel.isVpnLockdown();
  late final _stored = perAppProxy.value;
  late var _mode = _stored?.mode ?? PerAppProxyMode.disabled;
  late final _selected = {...(_stored?.packageNames ?? _recoverNames())};

  List<String> _recoverNames() {
    final raw = AppSettingsStorage.load()[PerAppProxyPolicy.settingsKey];
    final names = raw is Map ? raw['packageNames'] : null;
    return names is List ? names.whereType<String>().toList() : const [];
  }

  var _search = '';
  String? _error;
  bool _saving = false;

  String _label(PerAppProxyMode mode) => switch (mode) {
    PerAppProxyMode.disabled => t.settings.perAppProxyDisabled,
    PerAppProxyMode.exclude => t.settings.perAppProxyExclude,
    PerAppProxyMode.include => t.settings.perAppProxyInclude,
  };

  Future<void> _save() async {
    final policy = PerAppProxyPolicy(_mode, _selected);
    final online = vpnConnected.value;
    if (online) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(t.settings.perAppProxyReconnect),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (online) {
        final outcome = await PerAppProxyApply.apply(policy);
        if (!mounted) return;
        if (outcome != 'applied') {
          setState(
            () => _error = switch (outcome) {
              'restored' => t.settings.perAppProxyRestored,
              'disconnected' => t.settings.perAppProxyDisconnected,
              _ => t.settings.perAppProxySaveError,
            },
          );
          return;
        }
      } else {
        await PerAppProxyApply.saveWhenDisconnected(policy);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _error = t.settings.perAppProxySaveError);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t.settings.perAppProxyTitle)),
    body: FutureBuilder(
      future: _installed,
      builder: (context, snapshot) {
        final apps = {
          for (final row in snapshot.data ?? const <Map<String, String>>[])
            row['packageName']!: row['label']!,
        };
        final emptyInclude =
            _mode == PerAppProxyMode.include &&
            !_selected.any(apps.containsKey);
        final filtered = {...apps.keys, ..._selected}
            .where(
              (name) =>
                  name.toLowerCase().contains(_search) ||
                  (apps[name]?.toLowerCase().contains(_search) ?? false),
            )
            .toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_stored == null) Text(t.settings.perAppProxyInvalid),
                  FutureBuilder(
                    future: _lockdown,
                    builder: (context, state) => state.data == true
                        ? Text(t.settings.perAppProxyLockdown)
                        : const SizedBox.shrink(),
                  ),
                  DropdownButton<PerAppProxyMode>(
                    value: _mode,
                    isExpanded: true,
                    items: [
                      for (final mode in PerAppProxyMode.values)
                        DropdownMenuItem(
                          value: mode,
                          child: Text(_label(mode)),
                        ),
                    ],
                    onChanged: (mode) => setState(() => _mode = mode!),
                  ),
                  TextField(
                    decoration: InputDecoration(
                      hintText: t.settings.perAppProxySearch,
                    ),
                    onChanged: (text) =>
                        setState(() => _search = text.trim().toLowerCase()),
                  ),
                  if (snapshot.hasError) Text(t.settings.perAppProxyLoadError),
                  if (_saving) const LinearProgressIndicator(),
                  if (emptyInclude) Text(t.settings.perAppProxyEmptyInclude),
                  if (_error case final error?) Text(error),
                ],
              ),
            ),
            Expanded(
              child: snapshot.connectionState == ConnectionState.waiting
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final name = filtered[index];
                        return CheckboxListTile(
                          title: Text(apps[name] ?? name),
                          subtitle: Text(
                            apps.containsKey(name)
                                ? name
                                : t.settings.perAppProxyUnavailable,
                          ),
                          value: _selected.contains(name),
                          onChanged: (selected) => setState(() {
                            if (selected == true) {
                              _selected.add(name);
                            } else {
                              _selected.remove(name);
                            }
                          }),
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: FilledButton(
                onPressed: _saving || emptyInclude ? null : _save,
                child: Text(MaterialLocalizations.of(context).saveButtonLabel),
              ),
            ),
          ],
        );
      },
    ),
  );
}
