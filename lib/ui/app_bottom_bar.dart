import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n.dart';
import 'theme.dart';

/// Selected home tab (0 Home, 1 Leads, 2 Visits, 3 Follow-ups, 4 Inventory).
/// Shared so screens pushed on top of home (agenda / pending-task / inventory redirects)
/// can show the same bottom bar and switch the home tab when it is tapped.
final homeTabProvider = StateProvider<int>((ref) => 0);

/// The app's bottom navigation bar. [onSelected] is used by the home shell itself;
/// on pushed screens leave it null: a tap selects the tab and returns to home.
class AppBottomBar extends ConsumerWidget {
  const AppBottomBar({super.key, this.selected, this.onSelected});

  /// Highlighted tab; defaults to the current [homeTabProvider] value.
  final int? selected;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int tab = ref.watch(homeTabProvider);
    final int index = selected ?? tab;
    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Brand.ink.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) {
            ref.read(homeTabProvider.notifier).state = i;
            if (onSelected != null) {
              onSelected!(i);
            } else {
              context.go('/home');
            }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.grid_view_rounded),
              selectedIcon: Icon(Icons.grid_view_rounded, color: Brand.violet),
              label: 'Home'.tr,
            ),
            NavigationDestination(
              icon: const Icon(Icons.bolt_outlined),
              selectedIcon: Icon(Icons.bolt_rounded, color: Brand.violet),
              label: 'Leads'.tr,
            ),
            NavigationDestination(
              icon: const Icon(Icons.place_outlined),
              selectedIcon: Icon(Icons.place_rounded, color: Brand.violet),
              label: 'Visits'.tr,
            ),
            NavigationDestination(
              icon: const Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note_rounded, color: Brand.violet),
              label: 'Follow-ups'.tr,
            ),
            NavigationDestination(
              icon: const Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(
                Icons.inventory_2_rounded,
                color: Brand.violet,
              ),
              label: 'Inventory'.tr,
            ),
          ],
        ),
      ),
    );
  }
}
