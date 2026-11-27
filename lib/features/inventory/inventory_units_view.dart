import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../projects/catalog_repository.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

/// Units of one project with the RN filters (status, facing, building, floor, size)
/// and a unit detail sheet.
class InventoryUnitsView extends ConsumerStatefulWidget {
  const InventoryUnitsView({
    super.key,
    required this.projectId,
    required this.projectType,
    this.showHeader = true,
  });

  final String projectId;
  final String projectType;
  final bool showHeader;

  @override
  ConsumerState<InventoryUnitsView> createState() => _InventoryUnitsViewState();
}

class _InventoryUnitsViewState extends ConsumerState<InventoryUnitsView> {
  InventoryFilters _filters = InventoryFilters();
  List<CatalogOption> _buildings = [];
  List<CatalogOption> _floors = [];
  List<CatalogOption> _sizes = [];
  CatalogOption? _status;
  CatalogOption? _facing;
  CatalogOption? _building;
  CatalogOption? _floor;
  CatalogOption? _size;
  late Future<List<Map<String, dynamic>>> _units;

  // Buildings and floors only apply to apartments (1) and commercial (6).
  bool get _hasBuildings =>
      widget.projectType == '1' || widget.projectType == '6';

  @override
  void initState() {
    super.initState();
    _units = _fetch();
    final repo = ref.read(catalogRepositoryProvider);
    repo
        .filters()
        .then((f) {
          if (mounted) setState(() => _filters = f);
        })
        .catchError((_) {});
    repo
        .sizes(widget.projectId)
        .then((s) {
          if (mounted) setState(() => _sizes = s);
        })
        .catchError((_) {});
    if (_hasBuildings) {
      repo
          .buildings(widget.projectId)
          .then((b) {
            if (mounted) setState(() => _buildings = b);
          })
          .catchError((_) {});
    }
  }

  Future<List<Map<String, dynamic>>> _fetch() => ref
      .read(catalogRepositoryProvider)
      .plots(
        projectId: widget.projectId,
        projectType: widget.projectType,
        facingId: _facing?.id ?? '',
        status: _status?.id ?? '-1',
        buildingId: _building?.id ?? '',
        floorId: _floor?.id ?? '',
        size:
            (_size == null || _size!.name == 'All' || _size!.name == 'All Size')
            ? ''
            : _size!.name,
      );

  void _reload() => setState(() => _units = _fetch());

  Future<void> _pick(
    String title,
    List<CatalogOption> items,
    CatalogOption? current,
    ValueChanged<CatalogOption?> onPicked,
  ) async {
    // The API already returns an "All" entry; show a single one.
    final options = items
        .where((o) => !o.name.trim().toLowerCase().startsWith('all'))
        .toList();
    final picked = await showModalBottomSheet<CatalogOption?>(
      context: context,
      backgroundColor: Brand.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) =>
          _PickSheet(title: title, options: options, currentId: current?.id),
    );
    if (picked == null) return;
    onPicked(picked.id.isEmpty ? null : picked);
    _reload();
  }

  Widget _filterChip(String label, CatalogOption? value, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ActionChip(
          label: Text(value == null ? label : '$label: ${value.name}'),
          onPressed: onTap,
          labelStyle: TextStyle(color: Brand.ink),
          backgroundColor: value == null
              ? Brand.card
              : Brand.violet.withValues(alpha: 0.14),
          side: BorderSide.none,
        ),
      );

  Future<void> _openUnit(Map<String, dynamic> unit) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => UnitDetailSheet(
        projectId: widget.projectId,
        unitId: _s(unit['PlotId']),
        unitType: _s(unit['project_type_id']).isEmpty
            ? widget.projectType
            : _s(unit['project_type_id']),
        label: _s(unit['Plot']),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    _filterChip(
                      'Status',
                      _status,
                      () => _pick('Status', _filters.statuses, _status, (v) {
                        _status = v;
                        setState(() {});
                      }),
                    ),
                    _filterChip(
                      'Facing',
                      _facing,
                      () => _pick('Facing', _filters.facings, _facing, (v) {
                        _facing = v;
                        setState(() {});
                      }),
                    ),
                    if (_hasBuildings)
                      _filterChip(
                        'Building',
                        _building,
                        () =>
                            _pick('Building', _buildings, _building, (v) async {
                              _building = v;
                              _floor = null;
                              _floors = [];
                              setState(() {});
                              if (v != null) {
                                try {
                                  final f = await ref
                                      .read(catalogRepositoryProvider)
                                      .floors(v.id);
                                  if (mounted) setState(() => _floors = f);
                                } catch (_) {}
                              }
                            }),
                      ),
                    if (_hasBuildings && _building != null)
                      _filterChip(
                        'Floor',
                        _floor,
                        () => _pick('Floor', _floors, _floor, (v) {
                          _floor = v;
                          setState(() {});
                        }),
                      ),
                    _filterChip(
                      'Size',
                      _size,
                      () => _pick('Size', _sizes, _size, (v) {
                        _size = v;
                        setState(() {});
                      }),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _units,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(
                  child: FilledButton(
                    onPressed: _reload,
                    child: Text('Retry'.tr),
                  ),
                );
              }
              final units = snap.data ?? [];
              if (units.isEmpty)
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.grid_view_rounded,
                        size: 44,
                        color: Brand.ink.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No units found'.tr,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Brand.ink,
                        ),
                      ),
                    ],
                  ),
                );
              return RefreshIndicator(
                onRefresh: () async => _reload(),
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 92,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1,
                  ),
                  itemCount: units.length,
                  itemBuilder: (context, i) {
                    final u = units[i];
                    // The API sends white / near-white for units without a status colour,
                    // which made the tiles invisible: fall back to a visible accent.
                    final api = parseHex(u['ColorCode']);
                    final color =
                        api == null ||
                            api.a < 0.5 ||
                            api.computeLuminance() > 0.8
                        ? Brand.teal
                        : api;
                    final text = color.computeLuminance() > 0.5
                        ? Color.lerp(color, Colors.black, 0.45)!
                        : color;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _openUnit(u),
                      child: Container(
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          border: Border.all(color: color, width: 1.4),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _s(u['Plot']),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: text,
                            fontSize: 13,
                          ),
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
    );
  }
}

// Field labels per unit kind, in the order the RN detail sheet shows them.
const _plotFields = {
  'plot_size': 'Dimension',
  'facing_name': 'Facing',
  'price_per_sft': 'Rate',
  'plc_charge': 'PLC charge',
  'total_amount': 'Amount',
  'taxable': 'Reg. value',
  'PlotStatus_Name': 'Status',
  'plot_description': 'Remark',
};
const _flatFields = {
  'buildup_area': 'Build area',
  'flat_size': 'Dimension',
  'facing_name': 'Facing',
  'plc': 'Rate',
  'plc_charge': 'PLC charge',
  'price': 'Amount',
  'taxable': 'Reg. value',
  'FlatStatus_Name': 'Status',
  'flat_description': 'Remark',
};
const _farmFields = {
  'farmland_size': 'Dimension',
  'farmLand_facing_name': 'Facing',
  'price_per_sft': 'Rate',
  'plc_charge': 'PLC charge',
  'total_amount': 'Amount',
  'taxable': 'Reg. value',
  'farmLand_status_name': 'Status',
  'farmland_description': 'Remark',
};
const _rowFields = {
  'rowhouse_size': 'Dimension',
  'facing_name': 'Facing',
  'price_per_sft': 'Rate',
  'plc_charge': 'PLC charge',
  'total_amount': 'Amount',
  'taxable': 'Reg. value',
  'RowHouseStatus_Name': 'Status',
  'rowhouse_description': 'Remark',
};

/// Detail of one unit from `api/v1/inventory`, with Share (PDF) and Booking.
class UnitDetailSheet extends ConsumerWidget {
  const UnitDetailSheet({
    super.key,
    required this.projectId,
    required this.unitId,
    required this.unitType,
    required this.label,
  });

  final String projectId;
  final String unitId;
  final String unitType;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: FutureBuilder<Map<String, dynamic>>(
        future: ref
            .read(catalogRepositoryProvider)
            .plotDetail(
              projectId: projectId,
              unitId: unitId,
              unitType: unitType,
            ),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final result = snap.data ?? {};
          final data = result['Data'];
          if (snap.hasError || data is! Map) {
            return Center(child: Text('Could not load unit details'.tr));
          }
          final d = Map<String, dynamic>.from(data);
          final fields = d.containsKey('flat_id')
              ? _flatFields
              : d.containsKey('rowhouse_id')
              ? _rowFields
              : d.containsKey('farmland_id')
              ? _farmFields
              : _plotFields;
          final status = [
            d['plot_status'],
            d['flat_status'],
            d['rowhouse_status'],
            d['farmland_status'],
          ].map(_s).where((e) => e.isNotEmpty).firstOrNull;
          final guest = ref.read(sessionProvider)?.isGuest ?? false;
          final bookable = !guest && (status == '0' || status == '1');
          final pdf = _s(result['PdfUrl']);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Brand.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    if (_s(d['customer_details']).isNotEmpty)
                      _row('Customer detail', _s(d['customer_details'])),
                    if (_s(d['associate_details']).isNotEmpty)
                      _row('Associate detail', _s(d['associate_details'])),
                    // Blank values are shown as "-" so the user can see the field is empty.
                    for (final e in fields.entries)
                      _row(
                        e.value,
                        _s(d[e.key]).trim().isEmpty ? '-' : _s(d[e.key]),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    if (pdf.isNotEmpty)
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.share_rounded),
                          label: Text('Share'.tr),
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(text: '$label\n$pdf'),
                          ),
                        ),
                      ),
                    if (pdf.isNotEmpty && bookable) const SizedBox(width: 12),
                    if (bookable)
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.verified_rounded),
                          label: Text('Booking'.tr),
                          onPressed: () {
                            Navigator.pop(context);
                            context.push('/bookings/form');
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            k,
            style: TextStyle(color: Brand.ink.withValues(alpha: 0.55)),
          ),
        ),
        Expanded(
          child: Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

/// Full-screen wrapper used from the inventory flow and the project card menu.
class InventoryUnitsScreen extends StatelessWidget {
  const InventoryUnitsScreen({
    super.key,
    required this.projectId,
    required this.name,
    required this.projectType,
  });

  final String projectId;
  final String name;
  final String projectType;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: InventoryUnitsView(projectId: projectId, projectType: projectType),
  );
}

class _PickSheet extends StatefulWidget {
  const _PickSheet({
    required this.title,
    required this.options,
    required this.currentId,
  });

  final String title;
  final List<CatalogOption> options;
  final String? currentId;

  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final q = _q.trim().toLowerCase();
    final shown = widget.options
        .where((o) => q.isEmpty || o.name.toLowerCase().contains(q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Search'.tr,
                  prefixIcon: Icon(Icons.search_rounded),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (q.isEmpty || 'all'.contains(q))
                    ListTile(
                      title: Text('All'.tr),
                      selected: widget.currentId == null,
                      onTap: () =>
                          Navigator.pop(context, CatalogOption('', 'All')),
                    ),
                  for (final o in shown)
                    ListTile(
                      title: Text(o.name),
                      selected: widget.currentId == o.id,
                      onTap: () => Navigator.pop(context, o),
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
