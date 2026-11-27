import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../core/providers.dart';
import 'theme.dart';
import '../core/l10n.dart';

/// "Downline" switch state per module (`lead`, `visit`, `followup`), kept for the session
/// like RN's redux toggles. On means the list also includes the signed-in user's team (`Self`).
final downlineProvider = StateProvider.family<bool, String>((ref, module) {
  // Back to OFF whenever another user signs in.
  ref.watch(sessionProvider.select((s) => s?.userId));
  return false;
});

/// Compact Downline switch for associates: ON asks the server for `Self=1` (everyone in the
/// downline), OFF for `Self=0` (own data only), and the list reloads.
class DownlineToggle extends ConsumerWidget {
  const DownlineToggle({super.key, required this.module});

  final String module;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The admin (id 1) already sees everything, so only associates get the switch (as in RN).
    if (ref.watch(sessionProvider)?.userId == '1')
      return const SizedBox.shrink();
    final on = ref.watch(downlineProvider(module));
    return Tooltip(
      message: 'Include my downline',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => ref.read(downlineProvider(module).notifier).state = !on,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.groups_rounded,
                size: 18,
                color: on ? Brand.teal : Brand.ink.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 2),
              Text(
                'Downline'.tr,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: on ? Brand.teal : Brand.ink.withValues(alpha: 0.65),
                ),
              ),
              Transform.scale(
                scale: 0.7,
                child: Switch(
                  value: on,
                  activeThumbColor: Brand.teal,
                  onChanged: (v) =>
                      ref.read(downlineProvider(module).notifier).state = v,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
