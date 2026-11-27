import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_log.dart';
import '../../core/l10n.dart';

class AppLogsScreen extends StatelessWidget {
  const AppLogsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('App Logs'.tr),
      actions: [
        IconButton(
          tooltip: 'Copy'.tr,
          icon: const Icon(Icons.copy_rounded),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: AppLog.text));
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Logs copied'.tr)));
          },
        ),
        IconButton(
          tooltip: 'Share'.tr,
          icon: const Icon(Icons.share_rounded),
          onPressed: () =>
              SharePlus.instance.share(ShareParams(text: AppLog.text)),
        ),
      ],
    ),
    body: ValueListenableBuilder<List<String>>(
      valueListenable: AppLog.entries,
      builder: (_, logs, _) => logs.isEmpty
          ? Center(child: Text('No logs yet'.tr))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: logs.length,
              separatorBuilder: (_, _) => const Divider(height: 12),
              itemBuilder: (_, i) => SelectableText(
                logs[logs.length - 1 - i],
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
              ),
            ),
    ),
  );
}

/// Brief notes shown in the version popup; update with each release.
const _updateNotes = [
  'Lead/visit: follow-up and customer details now save from the 2nd and 3rd form',
  'Avyay Dashboard loader fixed',
 
];

/// Popup opened by long-pressing the app version: version, update brief and recent logs.
Future<void> showAppInfoDialog(BuildContext context) async {
  final info = await PackageInfo.fromPlatform();
  if (!context.mounted) return;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('SellXpert v${info.version} (${info.buildNumber})'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "What's new",
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            for (final n in _updateNotes) Text('• $n'),
            const SizedBox(height: 12),
           
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: AppLog.text));
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Logs copied'.tr)));
          },
          child: Text('Copy'.tr),
        ),
        TextButton(
          onPressed: () =>
              SharePlus.instance.share(ShareParams(text: AppLog.text)),
          child: Text('Share'.tr),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Close'.tr),
        ),
      ],
    ),
  );
}
