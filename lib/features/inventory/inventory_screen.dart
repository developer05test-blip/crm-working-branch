import 'package:flutter/material.dart';
import '../../ui/app_bottom_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/repositories.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

String _s(Object? v) => v?.toString() ?? '';

class _Type {
  const _Type(this.id, this.title, this.icon, this.color);
  final String id;
  final String title;
  final IconData icon;
  final Color color;
}

const _types = [
  _Type('2', 'Plot', Icons.landscape_rounded, Color(0xFF3B82F6)),
  _Type('3', 'Row House', Icons.house_rounded, Color(0xFF14B8A6)),
  _Type('1', 'Apartment', Icons.apartment_rounded, Color(0xFF8B5CF6)),
  _Type('5', 'Farm-Land', Icons.agriculture_rounded, Color(0xFF22C55E)),
  _Type(
    '6',
    'Commercial',
    Icons.store_mall_directory_rounded,
    Color(0xFFF59E0B),
  ),
];

/// Inventory: pick a project type, then a project, then browse its units.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key, this.embedded = false});

  /// Shown as a home tab: no app bar of its own, back goes from projects to the type grid.
  final bool embedded;

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  _Type? _type;

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return _type == null
          ? _typeGrid()
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => setState(() => _type = null),
                      ),
                      Text(
                        _type!.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _projects(_type!)),
              ],
            );
    }
    return PopScope(
      canPop: _type == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _type = null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _type?.title ?? 'Inventory',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
        ),
        body: _type == null ? _typeGrid() : _projects(_type!),
        bottomNavigationBar: const AppBottomBar(selected: 4),
      ),
    );
  }

  Widget _typeGrid() => GridView.count(
    padding: const EdgeInsets.all(16),
    crossAxisCount: 2,
    mainAxisSpacing: 14,
    crossAxisSpacing: 14,
    childAspectRatio: 1.1,
    children: [
      for (final t in _types)
        SoftCard(
          onTap: () => setState(() => _type = t),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: t.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(t.icon, color: t.color, size: 34),
              ),
              const SizedBox(height: 10),
              Text(
                t.title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: Brand.ink,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _projects(_Type type) {
    final repo = ref.watch(catalogRepositoryProvider);
    return PagedList(
      key: ValueKey(type.id),
      pageSize: 1000,
      gridColumns: 2,
      gridAspect: 1.35,
      searchHint: 'Search ${type.title.toLowerCase()} project',
      loader: (start, search) => start > 1
          ? Future.value(const [])
          : repo.inventoryProjects(projectType: type.id, search: search),
      itemBuilder: (context, r, reload) {
        final name = _s(r['Title'] ?? r['project_name']);
        final id = _s(r['ProjectId'] ?? r['project_id']);
        final booked = int.tryParse(_s(r['Booked'] ?? r['booked']));
        final available = int.tryParse(_s(r['Available'] ?? r['available']));
        final total = (booked ?? 0) + (available ?? 0);
        final c = type.color;
        final image = _s(
          r['projecturl'] ?? r['ProjectUrl'] ?? r['project_image'],
        );
        Widget fallback() => Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [c, Color.lerp(c, Brand.ink, 0.4)!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Icon(
            type.icon,
            size: 44,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        );
        return Container(
          decoration: BoxDecoration(
            color: Brand.card,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Brand.ink.withValues(alpha: 0.08),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => context.push(
                '/inventory/units',
                extra: {'projectId': id, 'name': name, 'type': type.id},
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        image.startsWith('http')
                            ? Image.network(
                                image,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => fallback(),
                              )
                            : fallback(),
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              type.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: Brand.ink,
                          ),
                        ),
                        if (booked != null || available != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.circle, size: 8, color: Brand.teal),
                              const SizedBox(width: 4),
                              Text(
                                '${available ?? 0}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Brand.teal,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(Icons.circle, size: 8, color: Brand.rose),
                              const SizedBox(width: 4),
                              Text(
                                '${booked ?? 0}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Brand.rose,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '$total units',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Brand.ink.withValues(alpha: 0.55),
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
      },
    );
  }
}
