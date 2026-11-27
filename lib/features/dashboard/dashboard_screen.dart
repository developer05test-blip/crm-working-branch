import 'dart:ui' as ui;
import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import '../../flavor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../../core/app_settings.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../core/session.dart';
import '../../ui/dialogs.dart';
import '../../ui/sheet_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../common/modules_repository.dart';
import '../followup/followup_repository.dart';
import '../../ui/pulse_count.dart';
import 'dashboard_insights.dart';
import 'dashboard_repository.dart';
import '../../core/l10n.dart';

part 'compact_extras.dart';
part 'rn_dashboard.dart';

String _s(Object? v) => v?.toString() ?? '';

/// 1 when the "Downline" switch is on (team data), else 0.
final downlineProvider = StateProvider<int>((ref) => 0);

final dashboardProvider = FutureProvider.autoDispose<DashboardData>((ref) {
  final self = ref.watch(downlineProvider);
  return ref.watch(dashboardRepositoryProvider).dashboard(self: self);
});

/// Lead / visit / follow-up lists behind the compact dashboard's graphs and calendar.
final insightsProvider = FutureProvider.autoDispose<Insights>((ref) async {
  final down = ref.watch(downlineProvider) == 1;
  final lead = ref.watch(leadApiProvider);
  final fu = ref.watch(followupRepositoryProvider);
  Future<List<Map<String, dynamic>>> safe(
    Future<List<Map<String, dynamic>>> f,
  ) async {
    try {
      return await f;
    } catch (_) {
      return const [];
    }
  }

  final r = await Future.wait([
    safe(lead.list(visit: false, start: 1, pageSize: 200, downline: down)),
    safe(lead.list(visit: true, start: 1, pageSize: 200, downline: down)),
    safe(
      lead.list(
        visit: false,
        leadType: 3,
        start: 1,
        pageSize: 200,
        downline: down,
      ),
    ),
    safe(
      fu.list(
        FollowupTab.all,
        leadsVisit: 0,
        start: 1,
        pageSize: 200,
        downline: down,
      ),
    ),
    safe(
      fu.list(
        FollowupTab.all,
        leadsVisit: 1,
        start: 1,
        pageSize: 200,
        downline: down,
      ),
    ),
    safe(ref.watch(bookingRepositoryProvider).list(pageSize: 200)),
  ]);
  return Insights(
    leads: r[0],
    visits: r[1],
    fresh: r[2],
    leadFollowups: r[3],
    visitFollowups: r[4],
    bookings: r[5],
  );
});

final periodProvider = StateProvider<Period>((ref) => Period.month);

/// Lead-to-visit funnel from the server for one period.
final funnelProvider = FutureProvider.autoDispose
    .family<ConversionStats, Period>((ref, period) {
      final team = ref.watch(downlineProvider) == 1;
      return ref
          .watch(dashboardRepositoryProvider)
          .leadFunnel(period.name, teamwise: team);
    });

/// Re-inquiry / assign-lead summaries. Null when the server has no such endpoint yet,
/// in which case the cards stay hidden instead of showing made-up numbers.
final reInquiryProvider = FutureProvider.autoDispose<Map<String, int>?>((
  ref,
) async {
  final team = ref.watch(downlineProvider) == 1;
  try {
    return await ref
        .watch(dashboardRepositoryProvider)
        .reInquirySummary(teamwise: team);
  } catch (_) {
    return null;
  }
});

final assignSummaryProvider =
    FutureProvider.autoDispose<Map<String, List<int>>?>((ref) async {
      final team = ref.watch(downlineProvider) == 1;
      try {
        return await ref
            .watch(dashboardRepositoryProvider)
            .assignLeadSummary(teamwise: team);
      } catch (_) {
        return null;
      }
    });

final notificationCountProvider = FutureProvider.autoDispose<int>((ref) async {
  try {
    return await ref.watch(dashboardRepositoryProvider).notificationCount();
  } catch (_) {
    return 0;
  }
});

final lastSyncProvider = FutureProvider.autoDispose<DateTime?>((ref) {
  ref.watch(dashboardProvider);
  return ref.watch(dashboardRepositoryProvider).lastSync();
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardProvider);
    final sync = ref.watch(lastSyncProvider).value;
    Future<void> refresh() async {
      ref.invalidate(notificationCountProvider);
      ref.invalidate(dashboardProvider);
      await ref
          .read(dashboardProvider.future)
          .catchError(
            (_) => DashboardData(today: AgendaBlock(), pending: AgendaBlock()),
          );
    }

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          ref.watch(dashboardStyleProvider) == DashboardStyle.compact
              ? const _CompactHeader()
              : const _Hero(),
          data.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(0),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: FilledButton.icon(
                  onPressed: () => ref.invalidate(dashboardProvider),
                  icon: const Icon(Icons.refresh),
                  label: Text('Retry'.tr),
                ),
              ),
            ),
            data: (d) => Column(
              children: [
                if (d.banners.isNotEmpty &&
                    ref.watch(dashboardStyleProvider) != DashboardStyle.compact)
                  _Banner(images: d.banners),
                if (sync != null &&
                    ref.watch(dashboardStyleProvider) != DashboardStyle.compact)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Last sync: ${DateFormat('dd-MM-yyyy HH:mm:ss').format(sync)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                switch (ref.watch(dashboardStyleProvider)) {
                  DashboardStyle.classic => _Agenda(d: d),
                  DashboardStyle.compact => _CompactBody(d: d),
                  DashboardStyle.focus => _FocusBody(d: d),
                  DashboardStyle.rn => _RnBody(d: d),
                  DashboardStyle.calls => _Agenda(d: d),
                },
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- header

class _Hero extends ConsumerWidget {
  const _Hero();

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning'
        : h < 17
        ? 'Good afternoon'
        : 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = session?.userName ?? '';
    final count = ref.watch(notificationCountProvider).value ?? 0;
    final downline = ref.watch(downlineProvider) == 1;
    // JJ20261023: shorter purple header - smaller paddings, and the Downline switch sits
    // on the search row instead of a row of its own.
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 8,
        16,
        12,
      ), // JJ20261023
      decoration: BoxDecoration(
        gradient: Brand.heroGradient,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(36),
        ), // JJ20261023
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.menu_rounded,
                  color: Colors.white,
                  size: 26,
                ),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ), // JJ20261023
                    Text(
                      name.isEmpty ? 'Welcome' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ), // JJ20261023
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Posts'.tr,
                icon: const Icon(
                  Icons.dynamic_feed_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                onPressed: () => context.push('/posts'),
              ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact, // JJ20261023
                    icon: const Icon(
                      Icons.notifications_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    onPressed: () async {
                      await context.push('/notifications');
                      ref.invalidate(notificationCountProvider);
                    },
                  ),
                  if (count > 0)
                    Positioned(
                      right: 2,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: Brand.rose,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              GestureDetector(
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Brand.card,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  builder: (_) => const _ProfileMenu(),
                ),
                child: InitialAvatar(name, size: 38), // JJ20261023
              ),
            ],
          ),
          const SizedBox(height: 8), // JJ20261023
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => context.push('/search'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ), // JJ20261023
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          color: Colors.white70,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Search leads, visits, customers'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // The team switch is not shown for the main admin (id 1), as in RN.
              if (session != null && session.userId != '1') ...[
                const SizedBox(width: 8),
                Text(
                  'Downline'.tr,
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ), // JJ20261023
                Transform.scale(
                  scale: 0.8, // JJ20261023
                  child: Switch(
                    value: downline,
                    materialTapTargetSize:
                        MaterialTapTargetSize.shrinkWrap, // JJ20261023
                    activeThumbColor: Colors.white,
                    activeTrackColor: Colors.white38,
                    onChanged: (v) =>
                        ref.read(downlineProvider.notifier).state = v ? 1 : 0,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Opens the profile menu (Dashboard Style, attendance, logout...). Shared by every Home dashboard.
Future<void> showProfileMenu(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _ProfileMenu(),
    );

class _ProfileMenu extends ConsumerStatefulWidget {
  const _ProfileMenu();

  @override
  ConsumerState<_ProfileMenu> createState() => _ProfileMenuState();
}

class _ProfileMenuState extends ConsumerState<_ProfileMenu> {
  bool _assign = false;
  bool _multiCompany = false;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(dashboardRepositoryProvider);
    repo
        .assignLeadEnabled()
        .then((v) {
          if (mounted) setState(() => _assign = v);
        })
        .catchError((_) {});
    repo
        .multiCompany()
        .then((v) {
          if (mounted) setState(() => _multiCompany = v);
        })
        .catchError((_) {});
  }

  Future<void> _company() async {
    final repo = ref.read(dashboardRepositoryProvider);
    List<CompanyOption> companies;
    try {
      companies = await repo.companies();
    } catch (_) {
      if (mounted) toast(context, 'Could not load companies'.tr);
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<CompanyOption>(
      context: context,
      backgroundColor: Brand.card,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(
                icon: Icons.business_rounded,
                title: 'Company selection'.tr,
                subtitle: 'Switch to another company',
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              ),
              for (final c in companies)
                SheetOption(
                  icon: c.id == ref.read(sessionProvider)?.companyId
                      ? Icons.check_circle_rounded
                      : Icons.apartment_rounded,
                  label: c.name,
                  color: c.id == ref.read(sessionProvider)?.companyId
                      ? Brand.teal
                      : Brand.violet,
                  onTap: () => Navigator.pop(ctx, c),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final password = await _askPassword();
    if (password == null || !mounted) return;
    try {
      final email = await _loginEmail();
      final next = await repo.changeCompany(picked.id, email, password);
      ref.read(sessionProvider.notifier).state = next;
      ref.invalidate(dashboardProvider);
      if (mounted) {
        Navigator.pop(context);
        toast(context, 'Switched to ${picked.name}');
      }
    } on ApiResult catch (e) {
      if (mounted) toast(context, e.message);
    } catch (_) {
      if (mounted) toast(context, 'Could not change company'.tr);
    }
  }

  Future<String> _loginEmail() async {
    final p = await ref.read(dashboardRepositoryProvider).profile();
    return _s(p['email_id']);
  }

  Future<String?> _askPassword() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Confirm password'.tr),
        content: TextField(
          controller: c,
          obscureText: true,
          decoration: InputDecoration(labelText: 'Password'.tr),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'.tr),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, c.text),
            child: Text('OK'.tr),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    if (!await confirm(
          context,
          'Are you sure, You want to logout?',
          yes: 'Logout',
        ) ||
        !mounted) {
      return;
    }
    await ref.read(dashboardRepositoryProvider).logout();
    await Session.clear();
    ref.read(sessionProvider.notifier).state = null;
    ref.read(downlineProvider.notifier).state = 0;
    if (mounted) {
      Navigator.pop(context);
      context.go('/login');
    }
  }

  /// Square shortcut tile (My Profile, Attendance, Company).
  Widget _shortcut(IconData icon, String title, Color c, VoidCallback onTap) =>
      Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Ink(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    c.withValues(alpha: 0.16),
                    c.withValues(alpha: 0.05),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c, c.withValues(alpha: 0.7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: c.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(icon, size: 24, color: Colors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: Brand.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  /// Setting row with a trailing control (switch / segmented button).
  Widget _setting(IconData icon, String title, Color c, Widget trailing) =>
      Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: Brand.fill,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: c),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: Brand.ink,
                ),
              ),
            ),
            trailing,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(sessionProvider)?.userName ?? '';
    final dark = ref.watch(themeModeProvider) == ThemeMode.dark;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Brand.ink.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                decoration: BoxDecoration(gradient: Brand.heroGradient),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      top: -40,
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 70,
                      bottom: -45,
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white70,
                                width: 2,
                              ),
                            ),
                            child: InitialAvatar(name, size: 56),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name.isEmpty ? Flavor.appName : name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    Flavor.appName,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _shortcut(
                  Icons.person_rounded,
                  'My Profile'.tr,
                  Brand.violet,
                  () {
                    Navigator.pop(context);
                    context.push('/profile');
                  },
                ),
                const SizedBox(width: 10),
                _shortcut(
                  Icons.calendar_month_rounded,
                  'Attendance'.tr,
                  Brand.teal,
                  () {
                    Navigator.pop(context);
                    context.push('/attendance');
                  },
                ),
                if (_multiCompany) ...[
                  const SizedBox(width: 10),
                  _shortcut(
                    Icons.business_rounded,
                    'Company'.tr,
                    Brand.royal,
                    _company,
                  ),
                ],
              ],
            ),
            _setting(
              Icons.assignment_ind_rounded,
              'Assign Lead'.tr,
              Brand.amber,
              Switch(
                value: _assign,
                onChanged: (v) async {
                  final messenger = ScaffoldMessenger.of(context);
                  setState(() => _assign = v);
                  var ok = false;
                  try {
                    ok = await ref
                        .read(dashboardRepositoryProvider)
                        .setAssignLead(v);
                  } catch (_) {}
                  if (!ok && mounted) {
                    setState(() => _assign = !v);
                    messenger.showSnackBar(
                      SnackBar(content: Text('Could not update'.tr)),
                    );
                  }
                },
              ),
            ),
            //JJ20261125: Dashboard style is now in the under working, so this setting is removed from the profile menu.
            // InkWell(
            //   borderRadius: BorderRadius.circular(16),
            //   onTap: () {
            //     Navigator.pop(context);
            //     context.push('/settings/dashboard');
            //   },
            //   child: _setting(
            //     Icons.dashboard_customize_rounded,
            //     'Dashboard Style'.tr,
            //     Brand.teal,
            //     Row(
            //       mainAxisSize: MainAxisSize.min,
            //       children: [
            //         Text(
            //           ref.watch(dashboardStyleProvider).title,
            //           style: TextStyle(
            //             fontSize: 12.5,
            //             fontWeight: FontWeight.w600,
            //             color: Brand.ink.withValues(alpha: 0.6),
            //           ),
            //         ),
            //         const SizedBox(width: 2),
            //         Icon(
            //           Icons.chevron_right_rounded,
            //           size: 20,
            //           color: Brand.ink.withValues(alpha: 0.5),
            //         ),
            //       ],
            //     ),
            //   ),
            // ),
            _setting(
              dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              'Theme'.tr,
              const Color(0xFF8B5CF6),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_rounded, size: 16),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_rounded, size: 16),
                  ),
                ],
                selected: {dark ? ThemeMode.dark : ThemeMode.light},
                onSelectionChanged: (v) {
                  ref.read(themeModeProvider.notifier).state = v.first;
                  AppSettings.saveTheme(v.first);
                },
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text('Logout'.tr),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Brand.rose,
                  side: BorderSide(color: Brand.rose.withValues(alpha: 0.5)),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ banners

class _Banner extends StatefulWidget {
  const _Banner({required this.images});

  final List<String> images;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    child: Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 150,
            child: PageView(
              onPageChanged: (i) => setState(() => _index = i),
              children: [
                for (final url in widget.images)
                  Image.network(
                    url,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    errorBuilder: (_, _, _) => Container(
                      color: Brand.surface,
                      child: const Icon(Icons.image_not_supported_rounded),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (widget.images.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.images.length; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _index
                          ? Brand.violet
                          : Brand.ink.withValues(alpha: 0.2),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

// ------------------------------------------------------------------- agenda

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            gradient: Brand.heroGradient,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Brand.ink,
          ),
        ),
      ],
    ),
  );
}

class _Agenda extends StatelessWidget {
  const _Agenda({required this.d});

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AgendaCard(
            title: 'Today’s Agenda'.tr,
            subtitle: 'Get, Set, Action!'.tr,
            icon: Icons.today_rounded,
            color: Brand.violet,
            block: d.today,
            today: true,
          ),
          _AgendaCard(
            title: 'Pending Tasks'.tr,
            subtitle: 'The less you leave, the more you live!'.tr,
            icon: Icons.pending_actions_rounded,
            color: Brand.amber,
            block: d.pending,
            today: false,
          ),
          const _SectionTitle('Overview'),
          Row(
            children: [
              _MetricTile(
                title: 'Fresh Leads'.tr,
                icon: Icons.bolt_rounded,
                color: Brand.blue,
                count: d.freshLeads,
                onTap: () => context.push('/leads', extra: {'tab': 3}),
              ),
              const SizedBox(width: 10),
              _MetricTile(
                title: 'Projects'.tr,
                icon: Icons.apartment_rounded,
                color: Brand.teal,
                count: d.projects,
                onTap: () => context.push('/projects'),
              ),
              const SizedBox(width: 10),
              _MetricTile(
                title: 'Bookings'.tr,
                icon: Icons.verified_rounded,
                color: Brand.rose,
                count: d.bookings,
                onTap: () => context.push('/bookings'),
              ),
            ],
          ),
          const _SectionTitle('Quick access'),
          const _QuickAccess(),
        ],
      ),
    );
  }
}

/// Soft shadowed white card used by the dashboard sections.
BoxDecoration _cardDecoration() => BoxDecoration(
  color: Brand.card,
  borderRadius: BorderRadius.circular(24),
  boxShadow: [
    BoxShadow(
      color: Brand.ink.withValues(alpha: 0.07),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ],
);

/// Number tile on the agenda cards: count, label and a small share bar.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.count,
    required this.total,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final int total;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : count / total;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: 0.16),
                color.withValues(alpha: 0.05),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: color.withValues(alpha: 0.18)),
            borderRadius: BorderRadius.circular(18),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(icon, size: 14, color: color),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Brand.ink.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                      // Tiles that do not open anything (Follow-up) show no arrow.
                      if (onTap != null)
                        Icon(Icons.arrow_forward_rounded, size: 14, color: color),
                    ],
                  ),
                  const SizedBox(height: 6),
                  PulseCount(count, color: color, fontSize: 26),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 5,
                      backgroundColor: color.withValues(alpha: 0.15),
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AgendaCard extends StatefulWidget {
  const _AgendaCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.block,
    required this.today,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final AgendaBlock block;
  final bool today;

  @override
  State<_AgendaCard> createState() => _AgendaCardState();
}

class _AgendaCardState extends State<_AgendaCard> {
  bool _more = false;
  bool _lead = true; // lead vs visit breakdown

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final color = widget.color;
    final shown = _lead
        ? b.leadStatuses
        : b.visitStatuses; // every status the API returns
    final leadTotal = b.leadStatuses.fold<int>(0, (a, e) => a + e.count);
    final visitTotal = b.visitStatuses.fold<int>(0, (a, e) => a + e.count);
    final total = b.siteVisit + b.followUp;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Container(
        decoration: _cardDecoration(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withValues(alpha: 0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -26,
                      top: -34,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 60,
                      bottom: -40,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(widget.icon, color: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  widget.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 54,
                            height: 54,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Brand.card,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.18),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$total',
                                  style: TextStyle(
                                    fontSize: 18,
                                    height: 1,
                                    fontWeight: FontWeight.w900,
                                    color: color,
                                  ),
                                ),
                                Text(
                                  'total'.tr,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: color.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _StatTile(
                          label:
                              (widget.today ? 'Today visit' : 'Pending visit')
                                  .tr,
                          count: b.siteVisit,
                          total: total,
                          icon: Icons.place_rounded,
                          color: color,
                          onTap: () => context.push(
                            '/leads',
                            extra: {'tab': widget.today ? 4 : 5},
                          ),
                        ),
                        const SizedBox(width: 10),
                        _StatTile(
                          label: 'Follow-up'.tr,
                          count: b.followUp,
                          total: total,
                          icon: Icons.event_note_rounded,
                          color: color,
                          // No redirect from the card: only a status under "See more" opens the list.
                          onTap: null,
                        ),
                      ],
                    ),
                    // "See more" is always available, even when the breakdown is empty.
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _more = !_more),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _more ? 'Less' : 'See more',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Icon(
                              _more
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: color,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_more) ...[
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: true,
                              label: Text('Lead ($leadTotal)'),
                            ),
                            ButtonSegment(
                              value: false,
                              label: Text('Visit ($visitTotal)'),
                            ),
                          ],
                          selected: {_lead},
                          onSelectionChanged: (s) =>
                              setState(() => _lead = s.first),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (shown.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(8),
                          child: Text('No follow-ups in this section'.tr),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final st in shown)
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => context.push(
                                  '/followups',
                                  extra: {
                                    'tab': widget.today ? 1 : 0,
                                    'kind': _lead ? 0 : 1,
                                    'status': st.id,
                                  },
                                ),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    6,
                                    6,
                                    6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.08),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.3),
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        st.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Brand.ink,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        constraints: const BoxConstraints(
                                          minWidth: 22,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          '${st.count}',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gradient count tile (Fresh Leads / Projects / Bookings).
class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.count,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Brand.ink, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.32),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned(
                  right: -14,
                  bottom: -14,
                  child: Icon(
                    icon,
                    size: 74,
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(icon, size: 18, color: Colors.white),
                      ),
                      const SizedBox(height: 14),
                      PulseCount(count, color: Colors.white, fontSize: 20),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Shortcut grid to the other modules.
class _QuickAccess extends StatelessWidget {
  const _QuickAccess();

  static final _items = [
    ('Customers', Icons.people_alt_rounded, '/customers', Brand.blue),
    ('Associates', Icons.handshake_rounded, '/associates', Brand.teal),
    ('Quotation', Icons.request_quote_rounded, '/quotation', Brand.amber),
    ('Report', Icons.bar_chart_rounded, '/reports', Brand.violet),
    ('Attendance', Icons.calendar_month_rounded, '/attendance', Brand.rose),
    ('Posts', Icons.dynamic_feed_rounded, '/posts', Color(0xFF22C55E)),
    ('IVR', Icons.phone_in_talk_rounded, '/ivr', Brand.blue),
    ('Expense', Icons.payments_rounded, '/expense', Brand.teal),
  ];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
    decoration: _cardDecoration(),
    child: GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      childAspectRatio: 0.92,
      children: [
        for (final (label, icon, route, color) in _items)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push(route),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: color, size: 25),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Brand.ink,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

// ------------------------------------------------------- compact dashboard

// Palette of the SellXpert dashboard mock-up (blue #315CFD, navy text, ice tiles).
Color get _mBlue => Brand.royal;
Color get _mIce => Brand.isDark ? const Color(0xFF1B2740) : Brand.tint(0.07);
Color get _mPeach =>
    Brand.isDark ? const Color(0xFF2E2418) : const Color(0xFFFFF1E4);
const _mOrange = Color(0xFFF2994A);

final dashboardProjectsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      try {
        return await ref
            .watch(catalogRepositoryProvider)
            .projects(pageSize: 20);
      } catch (_) {
        return const [];
      }
    });

int _n(Object? v) => int.tryParse(_s(v)) ?? 0;

/// Light header of the compact style: brand + sync + bell + avatar, greeting with the date pill,
/// then the search box and the Downline switch.
class _CompactHeader extends ConsumerWidget {
  const _CompactHeader();

  String get _greeting {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good Morning'
        : h < 17
        ? 'Good Afternoon'
        : 'Good Evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = session?.userName ?? '';
    final first = name.trim().split(' ').first;
    final count = ref.watch(notificationCountProvider).value ?? 0;
    final sync = ref.watch(lastSyncProvider).value;
    final downline = ref.watch(downlineProvider) == 1;
    final now = DateTime.now();
    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        MediaQuery.of(context).padding.top + 6,
        14,
        10,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: Brand.isDark
              ? [const Color(0xFF13203A), Brand.surface]
              : [Brand.tint(0.07), Brand.tint(0.03)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.menu_rounded, color: Brand.ink),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(Flavor.iconAsset, height: 34),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: Flavor.appNameHead,
                            style: TextStyle(color: Brand.ink),
                          ),
                          TextSpan(
                            text: Flavor.appNameTail,
                            style: TextStyle(color: _mBlue),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (sync != null)
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Color(0xFF22C55E),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Synced ${DateFormat('d MMM • HH:mm').format(sync)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Brand.ink.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        'The Real Estate CRM'.tr,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.search_rounded, color: Brand.ink, size: 24),
                onPressed: () => context.push('/search'),
              ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.notifications_none_rounded,
                      color: Brand.ink,
                      size: 26,
                    ),
                    onPressed: () async {
                      await context.push('/notifications');
                      ref.invalidate(notificationCountProvider);
                    },
                  ),
                  if (count > 0)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF3B4E),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Brand.card, width: 1.5),
                        ),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              GestureDetector(
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Brand.card,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  builder: (_) => const _ProfileMenu(),
                ),
                child: Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Brand.navyLift, Brand.navy],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Brand.navy.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    name.isEmpty ? 'S' : name.trim()[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_greeting${first.isEmpty ? '' : ', $first'} 👋',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18.5,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: Brand.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        "Here's your sales overview for today",
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => showAppointments(context, ref),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(7, 7, 10, 7),
                    decoration: BoxDecoration(
                      color: Brand.card,
                      border: Border.all(color: Brand.line),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: _mIce,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.calendar_today_rounded,
                            size: 16,
                            color: _mBlue,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat('d MMM yyyy').format(now),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Brand.ink,
                              ),
                            ),
                            Text(
                              DateFormat('EEEE').format(now),
                              style: TextStyle(
                                fontSize: 11,
                                color: Brand.ink.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (session != null && session.userId != '1')
            Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...[
                    Text(
                      'Downline'.tr,
                      style: TextStyle(fontSize: 12, color: Brand.ink),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: downline,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: (v) =>
                            ref.read(downlineProvider.notifier).state = v
                            ? 1
                            : 0,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// White rounded section card with the mock's icon chip + title + optional "View all".
class _MCard extends StatelessWidget {
  const _MCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    this.subtitle,
    this.onViewAll,
    required this.child,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final VoidCallback? onViewAll;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
    decoration: BoxDecoration(
      color: Brand.card,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Brand.isDark ? Brand.line : Colors.white),
      boxShadow: [
        BoxShadow(
          color: Brand.navy.withValues(alpha: Brand.isDark ? 0.0 : 0.09),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                ],
              ),
            ),
            if (onViewAll != null)
              InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Row(
                    children: [
                      Text(
                        'View all'.tr,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _mBlue,
                        ),
                      ),
                      SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: _mBlue,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

/// Collapsible card (web "accordion"): icon chip, title, optional big value + caption, chevron.
class _MAccordion extends StatefulWidget {
  const _MAccordion({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    this.subtitle,
    this.value,
    this.caption,
    required this.child,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final String? value;
  final String? caption;
  final Widget child;

  @override
  State<_MAccordion> createState() => _MAccordionState();
}

class _MAccordionState extends State<_MAccordion> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Brand.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Brand.isDark ? Brand.line : Colors.white),
      boxShadow: [
        BoxShadow(
          color: Brand.navy.withValues(alpha: Brand.isDark ? 0 : 0.09),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    ),
    child: Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _open = !_open),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: widget.iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, size: 20, color: widget.iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Brand.ink,
                        height: 1.2,
                      ),
                    ),
                    if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
                      Text(
                        widget.subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.value != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      widget.value!,
                      style: TextStyle(
                        fontSize: 22,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: _mBlue,
                      ),
                    ),
                    if (widget.caption != null)
                      Text(
                        widget.caption!,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                  ],
                ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: _mIce, shape: BoxShape.circle),
                child: AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 20,
                    color: Brand.ink.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: widget.child,
                ),
        ),
      ],
    ),
  );
}

/// Follow-ups count tile that expands into a Lead / Visit switch and status-wise chips;
/// a chip opens the follow-up list filtered by that status.
class _MExpandTile extends StatefulWidget {
  const _MExpandTile({
    required this.title,
    required this.caption,
    required this.block,
    required this.today,
  });

  final String title;
  final String caption;
  final AgendaBlock block;
  final bool today;

  @override
  State<_MExpandTile> createState() => _MExpandTileState();
}

class _MExpandTileState extends State<_MExpandTile> {
  bool _open = false;
  bool _lead = true;

  static Color _dot(String name, int i) {
    final n = name.toLowerCase();
    if (n.contains('very')) return const Color(0xFF22C55E);
    if (n.contains('budget')) return const Color(0xFF8B5CF6);
    if (n.contains('not conn')) return const Color(0xFF8A94A6);
    if (n.contains('interested')) return const Color(0xFF2F5BFF);
    if (n.contains('warm')) return const Color(0xFFFFA928);
    if (n.contains('cold')) return const Color(0xFFF23B4F);
    const palette = [
      Color(0xFF2F5BFF),
      Color(0xFFFFA928),
      Color(0xFF22C55E),
      Color(0xFFF23B4F),
      Color(0xFF8B5CF6),
      Color(0xFF8A94A6),
    ];
    return palette[i % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final shown = _lead ? b.leadStatuses : b.visitStatuses;
    final leadTotal = b.leadStatuses.fold<int>(0, (a, e) => a + e.count);
    final visitTotal = b.visitStatuses.fold<int>(0, (a, e) => a + e.count);
    final total = _lead ? leadTotal : visitTotal;
    final tab = widget.today ? 1 : 0;

    Widget seg(String label, int n, bool lead) {
      final on = _lead == lead;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _lead = lead),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: on ? Brand.card : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: Brand.navy.withValues(alpha: 0.12),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: on ? _mBlue : Brand.ink.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 19),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: on ? _mBlue : Brand.ink.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$n',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: on
                          ? Colors.white
                          : Brand.ink.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget row(StatusCount st, int i) {
      final c = _dot(st.name, i);
      final frac = total == 0 ? 0.0 : (st.count / total).clamp(0.0, 1.0);
      return InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.push(
          '/followups',
          extra: {'tab': tab, 'kind': _lead ? 0 : 1, 'status': st.id},
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      st.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Brand.ink,
                      ),
                    ),
                  ),
                  Text(
                    '${st.count}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    Container(height: 4, color: _mIce),
                    FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [c.withValues(alpha: 0.55), c],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Two columns like the web: first half left, second half right.
    final half = (shown.length + 1) ~/ 2;
    final left = shown.take(half).toList();
    final right = shown.skip(half).toList();

    return Column(
      children: [
        _MCountTile(
          title: widget.title,
          caption: widget.caption,
          count: b.followUp,
          icon: Icons.chat_bubble_outline_rounded,
          color: _mOrange,
          bg: _mPeach,
          art: Icons.sticky_note_2_rounded,
          onTap: () => setState(() => _open = !_open),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: _mIce,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          children: [
                            seg('Lead', leadTotal, true),
                            seg('Visit', visitTotal, false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(
                            'No follow-ups in this section'.tr,
                            style: TextStyle(
                              color: Brand.ink.withValues(alpha: 0.55),
                            ),
                          ),
                        )
                      else
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    for (final (i, st) in left.indexed)
                                      row(st, i),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                color: Brand.line,
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    for (final (i, st) in right.indexed)
                                      row(st, i + half),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Big coloured count tile (Site Visits / Follow-ups) with a faded graphic on the right.
class _MCountTile extends StatelessWidget {
  const _MCountTile({
    required this.title,
    required this.caption,
    required this.count,
    required this.icon,
    required this.color,
    required this.bg,
    required this.art,
    required this.onTap,
  });

  final String title;
  final String caption;
  final int count;
  final IconData icon;
  final Color color;
  final Color bg;
  final IconData art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              Positioned(
                right: 56,
                bottom: -8,
                child: Icon(
                  art,
                  size: 70,
                  color: color.withValues(alpha: 0.13),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Brand.isDark ? Brand.card : Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Brand.navy.withValues(alpha: 0.12),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(icon, size: 22, color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Brand.ink,
                            ),
                          ),
                          Text(
                            caption,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Brand.ink.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    PulseCount(
                      count,
                      color: color,
                      fontSize: 18,
                      weight: FontWeight.w800,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CompactBody extends ConsumerWidget {
  const _CompactBody({required this.d});

  final DashboardData d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(dashboardProjectsProvider).value ?? const [];
    final dateLabel = DateFormat('d MMMM yyyy').format(DateTime.now());
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (projects.isNotEmpty)
            _FeaturedProjects(projects: projects.take(4).toList()),
          _MCard(
            icon: Icons.event_available_rounded,
            iconColor: _mBlue,
            iconBg: _mIce,
            title: 'Today’s Agenda'.tr,
            subtitle: dateLabel,
            child: Column(
              children: [
                _MCountTile(
                  title: 'Today visit'.tr,
                  caption: 'Scheduled for today',
                  count: d.today.siteVisit,
                  icon: Icons.place_outlined,
                  color: _mBlue,
                  bg: _mIce,
                  art: Icons.bar_chart_rounded,
                  onTap: () => context.push('/leads', extra: {'tab': 4}),
                ),
                _MExpandTile(
                  title: 'Follow-ups'.tr,
                  caption: 'Due today',
                  block: d.today,
                  today: true,
                ),
              ],
            ),
          ),
          _MCard(
            icon: Icons.schedule_rounded,
            iconColor: const Color(0xFFE5484D),
            iconBg: Brand.isDark
                ? const Color(0xFF3A1D22)
                : const Color(0xFFFFE9EA),
            title: 'Pending Tasks'.tr,
            subtitle: 'Needs your attention'.tr,
            child: Column(
              children: [
                _MCountTile(
                  title: 'Pending visit'.tr,
                  caption: 'Pending site visit tasks',
                  count: d.pending.siteVisit,
                  icon: Icons.place_outlined,
                  color: _mBlue,
                  bg: _mIce,
                  art: Icons.bar_chart_rounded,
                  onTap: () => context.push('/leads', extra: {'tab': 5}),
                ),
                _MExpandTile(
                  title: 'Follow-ups'.tr,
                  caption: 'Pending follow-ups',
                  block: d.pending,
                  today: false,
                ),
              ],
            ),
          ),
          _FreshLeadsCard(d: d),
          const _ReInquiryCard(),
          const _AssignLeadsCard(),
          const _ConversionCard(),
          const _SourceCard(),
          if (projects.isNotEmpty)
            _InventoryCard(
              projects: projects.take(6).toList(),
              total: d.projects,
            ),
          const _ActivityCard(),
        ],
      ),
    );
  }
}

/// Dark "Featured project" carousel; the first projects of the company, auto-advancing.
class _FeaturedProjects extends StatefulWidget {
  const _FeaturedProjects({required this.projects});

  final List<Map<String, dynamic>> projects;

  @override
  State<_FeaturedProjects> createState() => _FeaturedProjectsState();
}

class _FeaturedProjectsState extends State<_FeaturedProjects> {
  final _page = PageController();
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.projects.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!_page.hasClients) return;
        _page.animateToPage(
          (_i + 1) % widget.projects.length,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
        );
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 6),
    height: 200,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: Brand.navy.withValues(alpha: 0.35),
          blurRadius: 28,
          offset: const Offset(0, 14),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          PageView.builder(
            controller: _page,
            itemCount: widget.projects.length,
            onPageChanged: (v) => setState(() => _i = v),
            itemBuilder: (_, i) => _FeaturedSlide(row: widget.projects[i]),
          ),
          Positioned(
            right: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'Project'.tr,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF14213D),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push('/posts'),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: Text(
                        'Posts'.tr,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 14,
            bottom: 14,
            child: Row(
              children: [
                for (var k = 0; k < widget.projects.length; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.only(left: 5),
                    width: k == _i ? 24 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: k == _i ? Colors.white : Colors.white54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _FeaturedSlide extends StatelessWidget {
  const _FeaturedSlide({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final name = _s(row['project_name']);
    final image = _s(row['projecturl']);
    final booked = _n(row['Booked'] ?? row['booked']);
    final available = _n(row['Available'] ?? row['available']);
    final type = _s(row['project_type_name']);
    final place = _s(row['address']);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF0B1B3F)),
        if (image.startsWith('http'))
          Image.network(
            image,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xF20B1B3F), Color(0xCC0B1B3F), Color(0x330B1B3F)],
              stops: [0, 0.5, 1],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(8, 5, 11, 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: Color(0xFFFFB020),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Featured Project'.tr,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 15,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      [
                        if (place.isNotEmpty) place,
                        if (type.isNotEmpty) type,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.apartment_rounded,
                    size: 22,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 7),
                  _FeatStat('${booked + available}', 'Units'),
                  Container(
                    width: 1,
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: Colors.white24,
                  ),
                  const Icon(
                    Icons.bar_chart_rounded,
                    size: 22,
                    color: Colors.white70,
                  ),
                  const SizedBox(width: 7),
                  _FeatStat('$available', 'Available'),
                ],
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () =>
                    context.push('/project-detail', extra: {'project': row}),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View Project'.tr,
                        style: TextStyle(
                          color: _mBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      SizedBox(width: 7),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: _mBlue,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeatStat extends StatelessWidget {
  const _FeatStat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          height: 1.05,
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(
        label,
        style: const TextStyle(color: Colors.white70, fontSize: 11.5),
      ),
    ],
  );
}

/// Available vs booked units for the first projects.
class _InventoryCard extends StatelessWidget {
  const _InventoryCard({required this.projects, required this.total});

  final List<Map<String, dynamic>> projects;
  final int total;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final p in projects)
        (
          _s(p['project_name']),
          _n(p['Available'] ?? p['available']),
          _n(p['Booked'] ?? p['booked']),
        ),
    ];
    final maxTotal = rows.fold<int>(
      1,
      (m, r) => (r.$2 + r.$3) > m ? r.$2 + r.$3 : m,
    );
    Widget legend(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          t,
          style: TextStyle(
            fontSize: 11.5,
            color: Brand.ink.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: _MAccordion(
        icon: Icons.apartment_rounded,
        iconColor: const Color(0xFF6B4EE6),
        iconBg: Brand.isDark
            ? const Color(0xFF2A2350)
            : const Color(0xFFEDE8FF),
        title: 'CRM Projects'.tr,
        value: '$total',
        caption: 'Total Projects',
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                legend(Brand.royalPale, 'Available'),
                const SizedBox(width: 12),
                legend(Brand.royalDark, 'Booked'),
              ],
            ),
            const SizedBox(height: 10),
            for (final (name, avail, booked) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Brand.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, t, _) => Container(
                            height: 11,
                            color: Brand.isDark
                                ? Brand.line
                                : const Color(0xFFE6ECF6),
                            child: FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: ((avail + booked) / maxTotal * t)
                                  .clamp(0.0, 1.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: avail,
                                    child: Container(color: Brand.royalPale),
                                  ),
                                  Expanded(
                                    flex: booked,
                                    child: Container(color: Brand.royalDark),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '$avail',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Brand.ink,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '$booked',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Brand.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------- focus dashboard

/// "Focus": one donut with the day's workload, status bars and pill shortcuts.
class _FocusBody extends StatelessWidget {
  const _FocusBody({required this.d});

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Today visits', d.today.siteVisit, Brand.violet),
      ('Today follow-ups', d.today.followUp, Brand.blue),
      ('Pending visits', d.pending.siteVisit, Brand.amber),
      ('Pending follow-ups', d.pending.followUp, Brand.rose),
    ];
    final total = parts.fold<int>(0, (a, e) => a + e.$2);
    final todayTotal = d.today.siteVisit + d.today.followUp;
    final statuses = [...d.pending.leadStatuses, ...d.pending.visitStatuses]
      ..sort((a, b) => b.count.compareTo(a.count));
    final top = statuses.take(5).toList();
    final maxCount = top.isEmpty ? 1 : top.first.count.clamp(1, 1 << 30);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (_, t, _) => CustomPaint(
                          painter: _DonutPainter(
                            values: [for (final p in parts) p.$2.toDouble()],
                            colors: [for (final p in parts) p.$3],
                            track: Brand.line,
                            progress: t,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PulseCount(
                                  total,
                                  color: Brand.ink,
                                  fontSize: 24,
                                ),
                                Text(
                                  'open tasks'.tr,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Brand.ink.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          for (final p in parts)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: p.$3,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      p.$1,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Brand.ink.withValues(
                                          alpha: 0.75,
                                        ),
                                      ),
                                    ),
                                  ),
                                  PulseCount(p.$2, color: p.$3, fontSize: 14),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Brand.violet.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.today_rounded, size: 18, color: Brand.violet),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          todayTotal == 0
                              ? 'Nothing scheduled for today. Clear some pending tasks!'
                              : '$todayTotal task${todayTotal == 1 ? '' : 's'} scheduled for today',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Brand.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const _SectionTitle('Jump to'),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _Pill(
                  'Fresh leads',
                  d.freshLeads,
                  Icons.bolt_rounded,
                  Brand.teal,
                  () => context.push('/leads', extra: {'tab': 3}),
                ),
                _Pill(
                  'Projects',
                  d.projects,
                  Icons.apartment_rounded,
                  Brand.blue,
                  () => context.push('/projects'),
                ),
                _Pill(
                  'Bookings',
                  d.bookings,
                  Icons.verified_rounded,
                  Brand.rose,
                  () => context.push('/bookings'),
                ),
                _Pill(
                  'Follow-ups',
                  d.pending.followUp,
                  Icons.event_note_rounded,
                  Brand.amber,
                  () => context.push('/followups', extra: {'tab': 0}),
                ),
              ],
            ),
          ),
          if (top.isNotEmpty) ...[
            const _SectionTitle('Pending by status'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardDecoration(),
              child: Column(
                children: [
                  for (final (i, st) in top.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 96,
                            child: Text(
                              st.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Brand.ink.withValues(alpha: 0.8),
                              ),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  begin: 0,
                                  end: st.count / maxCount,
                                ),
                                duration: Duration(milliseconds: 600 + i * 120),
                                curve: Curves.easeOutCubic,
                                builder: (_, v, _) => LinearProgressIndicator(
                                  value: v,
                                  minHeight: 9,
                                  backgroundColor: Brand.line,
                                  valueColor: AlwaysStoppedAnimation(
                                    Brand.accents[i % Brand.accents.length],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 34,
                            child: Text(
                              '${st.count}',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Brand.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const _SectionTitle('Quick access'),
          const _QuickAccess(),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.count, this.icon, this.color, this.onTap);

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 10),
    child: Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Brand.ink,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Donut chart: one arc per value; an empty ring is drawn when every value is zero.
class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.values,
    required this.colors,
    required this.track,
    required this.progress,
  });

  final List<double> values;
  final List<Color> colors;
  final Color track;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 6.2832, false, base..color = track);
    final total = values.fold<double>(0, (a, e) => a + e);
    if (total <= 0) return;
    const gap = 0.08;
    var start = -1.5708;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = (values[i] / total) * 6.2832 * progress;
      final arc = (sweep - gap).clamp(0.02, 6.2832);
      canvas.drawArc(
        rect,
        start + gap / 2,
        arc,
        false,
        base..color = colors[i],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress || old.values != values || old.track != track;
}
