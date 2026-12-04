import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';
import 'package:singcast/domain/desktop_per_app_proxy_policy.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/i18n/strings.g.dart';
import 'package:singcast/presentation/widgets/per_app_proxy_controls.dart';
import 'package:singcast/services/app_config.dart';
import 'package:singcast/services/core_config.dart';
import 'package:singcast/services/core_reload.dart';
import 'package:singcast/services/desktop_app_paths.dart';

class DesktopPerAppProxyPage extends StatefulWidget {
  const DesktopPerAppProxyPage({super.key, this.pickExecutable = _pickFile});

  final Future<String?> Function() pickExecutable;

  static Future<String?> _pickFile() async =>
      (await FilePicker.pickFile())?.path;

  @override
  State<DesktopPerAppProxyPage> createState() => _DesktopPolicyPageState();
}

class _DesktopPolicyPageState extends State<DesktopPerAppProxyPage> {
  late var _mode = desktopPerAppProxy.peek().mode;
  late final _paths = desktopPerAppProxy.peek().paths.toSet();
  bool _busy = false;

  Future<void> _pickPath({String? replacing}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await widget.pickExecutable();
      if (!mounted || path == null) return;
      if (!isDesktopAppPathAvailable(path)) {
        _showMessage(t.settings.desktopPerAppInvalidPath);
        return;
      }
      setState(() {
        if (replacing != null) _paths.remove(replacing);
        _paths.add(path);
      });
    } catch (_) {
      if (mounted) _showMessage(t.settings.desktopPerAppInvalidPath);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    var saved = false;
    try {
      saved = await applyDesktopPerAppProxy(
        DesktopPerAppProxyPolicy(_mode, _paths),
      );
    } catch (_) {
      saved = false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      _showMessage(t.settings.perAppProxySaveError);
    }
  }

  @override
  Widget build(BuildContext context) => SignalBuilder(
    dependencies: [desktopPathAvailabilityRevision],
    builder: (context) {
      final tunEnabled = coreConfig.value.tunEnabled;
      final active = desktopPerAppProxy.value;
      final missingAll =
          _mode == PerAppProxyMode.include &&
          !_paths.any(isDesktopAppPathAvailable);
      final activePathsAvailable = active.paths.any(isDesktopAppPathAvailable);
      final activeMode =
          active.mode == PerAppProxyMode.include && !activePathsAvailable
          ? PerAppProxyMode.disabled
          : active.mode;
      String label(PerAppProxyMode mode) => switch (mode) {
        PerAppProxyMode.disabled => t.settings.perAppProxyDisabled,
        PerAppProxyMode.exclude => t.settings.desktopPerAppExclude,
        PerAppProxyMode.include => t.settings.desktopPerAppInclude,
      };
      return Scaffold(
        appBar: AppBar(title: Text(t.settings.perAppProxyTitle)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              tunEnabled
                  ? t.settings.desktopPerAppActive(mode: label(activeMode))
                  : t.settings.desktopPerAppPaused,
            ),
            const SizedBox(height: 8),
            PerAppProxyModeSelector(
              value: _mode,
              label: label,
              onChanged: _busy ? null : (mode) => setState(() => _mode = mode),
            ),
            if (_mode == PerAppProxyMode.include)
              Text(t.settings.desktopPerAppUnknown),
            if (missingAll) Text(t.settings.perAppProxyEmptyInclude),
            for (final path in _paths)
              ListTile(
                title: Text(desktopAppName(path)),
                subtitle: Text(
                  isDesktopAppPathAvailable(path)
                      ? path
                      : '$path\n${t.settings.perAppProxyUnavailable}',
                ),
                onTap: _busy ? null : () => _pickPath(replacing: path),
                trailing: IconButton(
                  tooltip: MaterialLocalizations.of(context)
                      .deleteButtonTooltip,
                  onPressed: _busy
                      ? null
                      : () => setState(() => _paths.remove(path)),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            TextButton(
              onPressed: _busy ? null : _pickPath,
              child: Text(t.settings.desktopPerAppAdd),
            ),
            if (_busy) const LinearProgressIndicator(),
            FilledButton(
              onPressed: _busy || missingAll ? null : _save,
              child: Text(MaterialLocalizations.of(context).saveButtonLabel),
            ),
          ],
        ),
      );
    },
  );
}
