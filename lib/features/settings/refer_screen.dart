import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/theme.dart';
import '../../core/l10n.dart';

/// Refer & Share: shares the user's referral link.
class ReferScreen extends ConsumerWidget {
  const ReferScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text('Refer'.tr, style: TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: ref.read(dashboardRepositoryProvider).profile(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final link = '${snap.data?['referral_link'] ?? ''}';
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    gradient: Brand.heroGradient,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: const Icon(
                    Icons.card_giftcard_rounded,
                    color: Colors.white,
                    size: 64,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Invite people to join your team'.tr,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                if (link.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SelectableText(
                    link,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Brand.violet),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  icon: const Icon(Icons.share_rounded),
                  label: Text('Share Link'.tr),
                  onPressed: link.isEmpty
                      ? () => toast(context, 'Referral link not available'.tr)
                      : () => SharePlus.instance.share(
                          ShareParams(text: link, subject: 'Join team'),
                        ),
                ),
                if (link.isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.copy_rounded),
                    label: Text('Copy Link'.tr),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: link));
                      toast(context, 'Link copied'.tr);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
