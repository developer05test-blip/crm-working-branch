import 'package:flutter/material.dart';
import '../flavor.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/providers.dart';
import '../core/repositories.dart';
import '../core/session.dart';
import '../core/l10n.dart';
import '../core/open_claude.dart';
import '../ui/dialogs.dart';
import '../ui/downline_toggle.dart';
import '../ui/app_bottom_bar.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../core/app_settings.dart';
import 'calls/call_analytics_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'common/app_logs_screen.dart';
import 'followup/followup_screen.dart';
import 'inventory/inventory_screen.dart';
import 'leads/lead_module_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int get _index => ref.read(homeTabProvider);
  set _index(int i) => ref.read(homeTabProvider.notifier).state = i;
  static const _titles = [
    'Dashboard',
    'Leads',
    'Visits',
    'Follow-ups',
    'Inventory',
  ];

  Future<void> _logout() async {
    await ref.read(dashboardRepositoryProvider).logout();
    await Session.clear();
    ref.read(sessionProvider.notifier).state = null;
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(
      homeTabProvider,
    ); // rebuild when a pushed screen's bar switches tab
    final pages = <Widget>[
      ref.watch(dashboardStyleProvider) == DashboardStyle.calls
          ? const CallAnalyticsScreen(embedded: true)
          : const DashboardScreen(),
      const LeadModuleScreen(visit: false, embedded: true),
      const LeadModuleScreen(visit: true, embedded: true),
      const FollowupScreen(),
      const InventoryScreen(embedded: true),
    ];
    final scaffold = Scaffold(
      extendBodyBehindAppBar: _index == 0,
      // JJ20261023: dashboard has no app bar - the menu button lives in its header row.
      appBar: _index == 0
          ? null
          : AppBar(
              title: Text(
                _titles[_index].tr,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              // Downline switch sits by the title so the status chips keep their width.
              actions: switch (_index) {
                1 => const [
                  DownlineToggle(module: 'lead'),
                  AddHeaderButton(visit: false),
                ],
                2 => const [
                  DownlineToggle(module: 'visit'),
                  AddHeaderButton(visit: true),
                ],
                3 => const [DownlineToggle(module: 'followup')],
                _ => null,
              },
            ),
      drawer: _SideDrawer(
        selected: _index,
        onTab: (i) {
          Navigator.of(context).pop();
          _index = i;
        },
        onRoute: (route, title) {
          Navigator.of(context).pop();
          if (route == '/claude') {
            openClaude(context);
          } else {
            context.push(route, extra: title);
          }
        },
        onLogout: _logout,
      ),
      // Meta-AI-style floating button that opens the Claude assistant.
      floatingActionButton: FloatingActionButton(
        heroTag: 'claude_ai_fab',
        mini: true,
        backgroundColor: const Color(0xFFD97757),
        tooltip: 'Claude AI',
        onPressed: () => openClaude(context),
        child: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
      ),
      // IndexedStack keeps each tab's state when switching or coming back to the app.
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: AppBottomBar(
        selected: _index,
        onSelected: (i) => _index = i,
      ),
    );
    // JJ20261023: version row sits in its own strip under the device clock so it never overlaps screen content.
    // Back from another tab returns to Home; back on Home asks before leaving, as in RN.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_index != 0) {
          _index = 0;
          return;
        }
        if (await confirm(
          context,
          'Are you sure you want to exit?',
          yes: 'Exit',
        )) {
          SystemNavigator.pop();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemOverlay(dark: Brand.isDark),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: Brand.card,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top,
                left: 12,
                bottom: 2,
              ),
              child: const _VersionLabel(statusBar: true),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: scaffold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem {
  const _DrawerItem(this.icon, this.label, {this.tab, this.route});
  final IconData icon;
  final String label;
  final int? tab; // switches a home tab
  final String? route; // pushes a screen
}

// Same menu as the RN app, plus Projects and Inventory. Screens without a Flutter
// version yet open a "coming soon" page.
const _menu = [
  _DrawerItem(Icons.grid_view_rounded, 'Home', tab: 0),
  _DrawerItem(Icons.auto_awesome_rounded, 'Claude AI', route: '/claude'),
  _DrawerItem(Icons.apartment_rounded, 'Projects', route: '/projects'),
  _DrawerItem(Icons.verified_rounded, 'Booking', route: '/bookings'),
  _DrawerItem(Icons.people_alt_rounded, 'Customer', route: '/customers'),
  _DrawerItem(Icons.handshake_rounded, 'Associates', route: '/associates'),
  _DrawerItem(Icons.account_tree_rounded, 'My Team Tree', route: '/team-tree'),
  _DrawerItem(Icons.calendar_month_rounded, 'Attendance', route: '/attendance'),
  _DrawerItem(Icons.cake_rounded, 'Birthday', route: '/birthday'),
  _DrawerItem(Icons.dynamic_feed_rounded, 'Posts', route: '/posts'),
  _DrawerItem(Icons.request_quote_rounded, 'Quotation', route: '/quotation'),
  _DrawerItem(Icons.phone_in_talk_rounded, 'IVR', route: '/ivr'),
  _DrawerItem(Icons.payments_rounded, 'Expense', route: '/expense'),
  _DrawerItem(Icons.bar_chart_rounded, 'Report', route: '/reports'),
  _DrawerItem(Icons.share_rounded, 'Refer', route: '/refer'),
  _DrawerItem(Icons.settings_rounded, 'Settings', route: '/settings'),
];

class _SideDrawer extends ConsumerWidget {
  const _SideDrawer({
    required this.selected,
    required this.onTab,
    required this.onRoute,
    required this.onLogout,
  });

  final int selected;
  final ValueChanged<int> onTab;
  final void Function(String route, String title) onRoute;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(sessionProvider)?.userName ?? '';
    return Drawer(
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(32)),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 28,
              20,
              24,
            ),
            decoration: BoxDecoration(
              gradient: Brand.heroGradient,
              borderRadius: BorderRadius.only(topRight: Radius.circular(32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // JJ20261023: SellXpert logo mark in the drawer header.
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset(
                        Flavor.iconAsset,
                        height: 44,
                        width: 44,
                      ),
                    ),
                    const SizedBox(width: 12),
                    InitialAvatar(name, size: 44),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  name.isEmpty ? Flavor.appName : name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final item in _menu)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 1,
                    ),
                    child: ListTile(
                      dense: true,
                      selected: item.tab != null && item.tab == selected,
                      selectedTileColor: Brand.violet.withValues(alpha: 0.12),
                      selectedColor: Brand.violet,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      leading: Icon(item.icon),
                      title: Text(
                        item.label.tr,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onTap: () => item.tab != null
                          ? onTab(item.tab!)
                          : onRoute(item.route!, item.label),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              leading: const Icon(Icons.logout_rounded, color: Brand.rose),
              title: Text(
                'Logout'.tr,
                style: TextStyle(
                  color: Brand.rose,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: onLogout,
            ),
          ),
          const _VersionLabel(),
        ],
      ),
    );
  }
}

/// App version; long-press opens the in-app logs.
class _VersionLabel extends StatelessWidget {
  const _VersionLabel({this.statusBar = false});

  final bool statusBar;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onLongPress: () => showAppInfoDialog(context),
    child: Padding(
      padding: statusBar
          ? const EdgeInsets.symmetric(horizontal: 4)
          : const EdgeInsets.only(bottom: 16, top: 4),
      child: FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (_, snap) => Text(
          snap.hasData
              ? (statusBar
                    ? 'v${snap.data!.version} (${snap.data!.buildNumber})'
                    : 'Version ${snap.data!.version} (${snap.data!.buildNumber})')
              : '',
          style: TextStyle(
            color: statusBar ? Brand.ink : Brand.ink.withValues(alpha: 0.5),
            fontSize: statusBar ? 9 : 12,
            fontWeight: FontWeight.w500,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    ),
  );
}
