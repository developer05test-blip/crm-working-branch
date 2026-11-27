import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens Claude: the Claude app if installed (app link), else claude.ai in the browser.
/// Free for everyone - each user signs in with their own Claude account.
Future<void> openClaude(BuildContext context) async {
  final ok = await launchUrl(
    Uri.parse('https://claude.ai/new'),
    mode: LaunchMode.externalApplication,
  );
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Claude open nahi ho paya')));
  }
}
