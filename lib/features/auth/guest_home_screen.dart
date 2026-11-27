import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/session.dart';
import '../../ui/theme.dart';
import '../inventory/inventory_screen.dart';
import '../projects/projects_screen.dart';
import '../../core/l10n.dart';

/// What a guest sees after "Guest Login": the company's projects and inventory only.
class GuestHomeScreen extends ConsumerStatefulWidget {
  const GuestHomeScreen({super.key});

  @override
  ConsumerState<GuestHomeScreen> createState() => _GuestHomeScreenState();
}

class _GuestHomeScreenState extends ConsumerState<GuestHomeScreen> {
  int _index = 0;

  Future<void> _exit() async {
    await Session.clear();
    ref.read(sessionProvider.notifier).state = null;
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _index == 0 ? 'Projects' : 'Inventory',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Brand.amber.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Guest'.tr,
              style: TextStyle(
                color: Brand.amber,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Exit guest mode'.tr,
            icon: const Icon(Icons.logout_rounded, color: Brand.rose),
            onPressed: _exit,
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: const [
          ProjectsScreen(embedded: true),
          InventoryScreen(embedded: true),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.apartment_rounded),
            label: 'Projects'.tr,
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Inventory'.tr,
          ),
        ],
      ),
    );
  }
}
