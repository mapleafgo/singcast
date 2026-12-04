import 'package:flutter/material.dart';
import 'package:singcast/domain/per_app_proxy_policy.dart';
import 'package:singcast/i18n/strings.g.dart';

class PerAppProxySettingsTile extends StatelessWidget {
  const PerAppProxySettingsTile({super.key, required this.pageBuilder});

  final WidgetBuilder pageBuilder;

  static void open(BuildContext context, WidgetBuilder pageBuilder) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: pageBuilder));
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(t.settings.perAppProxyTitle),
    onTap: () => open(context, pageBuilder),
  );
}

class PerAppProxyModeSelector extends StatelessWidget {
  const PerAppProxyModeSelector({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
    this.modes = PerAppProxyMode.values,
  });

  final PerAppProxyMode value;
  final String Function(PerAppProxyMode) label;
  final ValueChanged<PerAppProxyMode>? onChanged;
  final List<PerAppProxyMode> modes;

  @override
  Widget build(BuildContext context) => DropdownButton<PerAppProxyMode>(
    value: value,
    isExpanded: true,
    items: [
      for (final mode in modes)
        DropdownMenuItem(value: mode, child: Text(label(mode))),
    ],
    onChanged: onChanged == null
        ? null
        : (mode) {
            if (mode != null) onChanged?.call(mode);
          },
  );
}
