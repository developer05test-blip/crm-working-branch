import '../../ui/search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/repositories.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

List<Map<String, dynamic>> _rows(Object? v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const [];

/// Resale ("open") projects, with the All / Apartment / Plot / Villa filter.
class OpenProjectsScreen extends ConsumerStatefulWidget {
  const OpenProjectsScreen({super.key});

  @override
  ConsumerState<OpenProjectsScreen> createState() => _OpenProjectsScreenState();
}

class _OpenProjectsScreenState extends ConsumerState<OpenProjectsScreen> {
  static const _filters = ['All Projects', 'Apartment', 'Plot', 'Villa'];
  String _filter = 'All Projects';
  String _search = '';
  late Future<List<Map<String, dynamic>>> _future = _fetch();

  Future<List<Map<String, dynamic>>> _fetch() async {
    final r = await ref
        .read(catalogRepositoryProvider)
        .resalePlots(search: _search);
    return _rows(r['Data'] ?? r['Details']);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Open projects'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              style: compactSearchTextStyle,
              decoration: compactSearchDecoration('Search'),
              onSubmitted: (v) => setState(() {
                _search = v.trim();
                _future = _fetch();
              }),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in _filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      showCheckmark: false,
                      selectedColor: Brand.violet,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _filter == f ? Colors.white : Brand.ink,
                      ),
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                var rows = snap.data ?? [];
                if (_filter != 'All Projects') {
                  rows = rows
                      .where(
                        (r) => _s(
                          r['project_type_name'],
                        ).toLowerCase().contains(_filter.toLowerCase()),
                      )
                      .toList();
                }
                if (snap.hasError || rows.isEmpty) {
                  return Center(
                    child: Text(
                      snap.hasError ? 'Could not load' : 'No projects',
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => setState(() => _future = _fetch()),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final r = rows[i];
                      final images = _s(r['images']);
                      final image = images.contains(',')
                          ? images.split(',').first
                          : images;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: SoftCard(
                          padding: EdgeInsets.zero,
                          onTap: () => context.push(
                            '/open-project-detail',
                            extra: {'plotId': _s(r['plot_id']), 'item': r},
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(20),
                                ),
                                child: SizedBox(
                                  width: 110,
                                  height: 110,
                                  child: image.isEmpty
                                      ? Container(
                                          color: Brand.surface,
                                          child: const Icon(
                                            Icons.home_work_rounded,
                                            size: 40,
                                          ),
                                        )
                                      : Image.network(
                                          image,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            color: Brand.surface,
                                            child: const Icon(
                                              Icons.home_work_rounded,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _s(r['project_type_name']),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: Brand.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _s(r['plot_size']).isNotEmpty
                                            ? '${r['plot_size']} sq.ft'
                                            : 'Plot size not available',
                                      ),
                                      Text(
                                        _s(r['total_building']).isNotEmpty
                                            ? 'Buildings: ${r['total_building']}'
                                            : 'No building info',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Brand.ink.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _s(r['Address']).isEmpty
                                            ? 'No address provided'
                                            : _s(r['Address']),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Brand.ink.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class OpenProjectDetailScreen extends ConsumerWidget {
  const OpenProjectDetailScreen({
    super.key,
    required this.plotId,
    required this.item,
  });

  final String plotId;
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Project details'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: ref.read(catalogRepositoryProvider).resalePlots(plotId: plotId),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final result = snap.data ?? {};
          final details = _rows(result['Details']);
          final plot =
              details.where((p) => _s(p['plot_id']) == plotId).firstOrNull ??
              item;
          final matched = [
            for (final i in _rows(result['Images']))
              if (_s(i['ResidentialPropertyId']) == _s(plot['Id']))
                _s(i['FIlePath']),
          ];
          final fallback = _s(
            item['images'],
          ).split(',').where((e) => e.isNotEmpty).toList();
          final images = matched.isNotEmpty ? matched : fallback;
          String v(String k, [String empty = 'N/A']) =>
              _s(plot[k]).isEmpty ? empty : _s(plot[k]);
          final rows = <(String, String)>[
            ('Plot ID', v('plot_id')),
            ('Plot number', v('plot_number')),
            ('Address', v('Address', 'No address')),
            ('Postal code', v('AddressPostalCode')),
            ('Category', v('Category_name')),
            ('Facing', v('facing_name')),
            ('Depth x width', '${v('plot_depth')} x ${v('plot_width')} ft'),
            ('TNC approved', v('PlotTNCApproved')),
            ('Possession status', v('PlotPossessionStatus')),
            ('Covered campus', v('PlotCoveredCampus')),
            ('Borewell allowed', v('PlotBorewellAllowed')),
            ('Construction', v('AnyConstructionDone')),
            ('Transaction type', v('TransactionType')),
            (
              'Negotiable',
              _s(plot['NegotiableApplicable']).isEmpty ||
                      _s(plot['NegotiableApplicable']) == '0' ||
                      _s(plot['NegotiableApplicable']) == 'false'
                  ? 'No'
                  : 'Yes',
            ),
            ('Remarks', v('Remark', 'No remarks')),
            (
              'Created date',
              _s(plot['created_date']).split('T').first.isEmpty
                  ? 'N/A'
                  : _s(plot['created_date']).split('T').first,
            ),
          ];
          return ListView(
            children: [
              SizedBox(
                height: 220,
                child: images.isEmpty
                    ? Container(
                        color: Brand.surface,
                        child: const Icon(Icons.home_work_rounded, size: 64),
                      )
                    : PageView(
                        children: [
                          for (final url in images)
                            Image.network(
                              url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: Brand.surface,
                                child: const Icon(Icons.broken_image_rounded),
                              ),
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SoftCard(
                  child: Column(
                    children: [
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 130,
                                child: Text(
                                  r.$1,
                                  style: TextStyle(
                                    color: Brand.ink.withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  r.$2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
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
        },
      ),
    );
  }
}
