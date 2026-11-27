import 'package:flutter/material.dart';
import '../../ui/fancy_menu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/repositories.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

final resaleEnabledProvider = FutureProvider.autoDispose<bool>((ref) async {
  try {
    return await ref.watch(catalogRepositoryProvider).resaleEnabled();
  } catch (_) {
    return false;
  }
});

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(catalogRepositoryProvider);
    final resale = ref.watch(resaleEnabledProvider).value ?? false;
    return Scaffold(
      appBar: embedded
          ? null
          : AppBar(
              title: Text(
                'Projects'.tr,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
      body: PagedList(
        pageSize: 40,
        searchHint: 'Search project',
        header: resale
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SoftCard(
                  onTap: () => context.push('/open-projects'),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: Brand.heroGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Open projects (resale)'.tr,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Brand.ink,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              )
            : null,
        loader: (start, search) => repo.projects(start: start, search: search),
        itemBuilder: (context, r, reload) => _ProjectCard(row: r),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.row});

  final Map<String, dynamic> row;

  bool get _hasLocation =>
      _s(row['latitude']).isNotEmpty && _s(row['longitude']).isNotEmpty;

  static int _n(Object? v) => int.tryParse(_s(v)) ?? 0;

  Future<void> _locate() async {
    await launchUrl(
      Uri.parse('geo:0,0?q=${row['latitude']},${row['longitude']}'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _s(row['project_name']);
    final image = _s(row['projecturl']);
    final type = _s(row['project_type_name']);
    final address = _s(row['address']);
    final booked = _n(row['Booked'] ?? row['booked']);
    final available = _n(row['Available'] ?? row['available']);
    final visits = _n(row['SiteVisit'] ?? row['total_sitevisit']);
    final total = booked + available;
    final sold = total == 0 ? 0.0 : booked / total;
    final accent =
        Brand.accents[(name.isEmpty ? 0 : name.codeUnitAt(0)) %
            Brand.accents.length];

    Widget glass(Widget child) => Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        shape: BoxShape.circle,
      ),
      child: child,
    );

    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Brand.ink.withValues(alpha: 0.09),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => context.push('/project-detail', extra: {'project': row}),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 112,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (image.isEmpty)
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                accent,
                                Color.lerp(accent, Brand.ink, 0.45)!,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Icon(
                            Icons.apartment_rounded,
                            size: 56,
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        )
                      else
                        Image.network(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  accent,
                                  Color.lerp(accent, Brand.ink, 0.45)!,
                                ],
                              ),
                            ),
                            child: Icon(
                              Icons.apartment_rounded,
                              size: 48,
                              color: Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                      // Darkens the lower half so the name stays readable on any photo.
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0x00000000), Color(0xCC0B1B2E)],
                            begin: Alignment.center,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      if (type.isNotEmpty)
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.home_work_rounded,
                                  size: 13,
                                  color: accent,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  type.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    letterSpacing: 0.4,
                                    fontWeight: FontWeight.w800,
                                    // The pill is white in both themes.
                                    color: Brand.inkLight.withValues(
                                      alpha: 0.85,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: glass(
                          PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert_rounded,
                              color: Colors.white,
                            ),
                            onSelected: (v) {
                              if (v == 'share') {
                                SharePlus.instance.share(
                                  ShareParams(
                                    text:
                                        '$name${address.isEmpty ? '' : '\n$address'}',
                                  ),
                                );
                              } else if (v == 'locate') {
                                _locate();
                              } else if (v == 'inventory') {
                                context.push(
                                  '/inventory/units',
                                  extra: {
                                    'projectId': _s(row['project_id']),
                                    'name': name,
                                    'type': _s(row['project_type']),
                                  },
                                );
                              }
                            },
                            itemBuilder: (_) => [
                              fancyMenuItem('share', 'Share'.tr),
                              if (_hasLocation)
                                fancyMenuItem('locate', 'Locate on map'.tr),
                              fancyMenuItem('inventory', 'Inventory'.tr),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: 12,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            if (address.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.place_rounded,
                                      size: 13,
                                      color: Colors.white70,
                                    ),
                                    const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        address,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white70,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _ProjectStat(
                            Icons.verified_rounded,
                            '$booked',
                            'Booked',
                            Brand.rose,
                          ),
                          const SizedBox(width: 8),
                          _ProjectStat(
                            Icons.sell_rounded,
                            '$available',
                            'Available',
                            Brand.teal,
                          ),
                          const SizedBox(width: 8),
                          _ProjectStat(
                            Icons.place_rounded,
                            '$visits',
                            'Site visit',
                            Brand.blue,
                          ),
                        ],
                      ),
                      if (total > 0) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: LinearProgressIndicator(
                                  value: sold,
                                  minHeight: 5,
                                  backgroundColor: Brand.teal.withValues(
                                    alpha: 0.18,
                                  ),
                                  valueColor: const AlwaysStoppedAnimation(
                                    Brand.rose,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${(sold * 100).round()}% sold',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Brand.ink.withValues(alpha: 0.7),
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
      ),
    );
  }
}

class _ProjectStat extends StatelessWidget {
  const _ProjectStat(this.icon, this.value, this.label, this.color);

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Brand.ink.withValues(alpha: 0.65),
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
