import 'package:flutter/material.dart';
import '../../ui/downline_toggle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/repositories.dart';
import '../../ui/app_bottom_bar.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../common/list_filter.dart';
import 'lead_api.dart';
import 'lead_card.dart';
import 'lead_selection_bar.dart';

/// Whether the user may see the "All visit" tab (server flag `Is_AllvisitView`, as in RN).
final allVisitViewProvider = StateProvider<bool>((ref) => false);

/// Bumped by the header "Add" button so the lists reload after a lead / visit was saved.
final leadReloadProvider = StateProvider<int>((ref) => 0);

/// "+" button for the screen header (lead or visit form).
class AddHeaderButton extends ConsumerWidget {
  const AddHeaderButton({super.key, required this.visit});

  final bool visit;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(right: 12, left: 4),
    child: Material(
      color: Brand.violet,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () async {
          final saved = await context.push<bool>(
            '/lead-form',
            extra: {'visit': visit},
          );
          if (saved == true) ref.read(leadReloadProvider.notifier).state++;
        },
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.add_rounded, size: 20, color: Colors.white),
        ),
      ),
    ),
  );
}

class _TabSpec {
  const _TabSpec(
    this.title, {
    this.leadType = 0,
    this.closed = false,
    this.allVisits = false,
  });
  final String title;
  final int leadType;
  final bool closed;
  final bool allVisits;
}

/// Leads (All / Today visit / Pending visit / Closed) or Site visits (Visit / All visit).
/// Used both as a drawer screen and as a home tab.
class LeadModuleScreen extends ConsumerStatefulWidget {
  const LeadModuleScreen({
    super.key,
    required this.visit,
    this.embedded = false,
    this.initialTab = 0,
  });

  final bool visit;

  /// When shown inside the home tabs the app bar and add button come from the shell.
  final bool embedded;

  /// Tab to open first (e.g. the closed-lead tab from the drawer).
  final int initialTab;

  @override
  ConsumerState<LeadModuleScreen> createState() => _LeadModuleScreenState();
}

class _LeadModuleScreenState extends ConsumerState<LeadModuleScreen> {
  int _reload = 0;
  Map<int, int> _counts = {};
  String _countKey = '';
  final Map<int, List<String>> _selectable =
      {}; // tab index -> ids that can be ticked

  List<_TabSpec> get _tabs => widget.visit
      ? [
          const _TabSpec('Visit'),
          if (ref.watch(allVisitViewProvider))
            const _TabSpec('All visit', allVisits: true),
        ]
      : const [
          _TabSpec('leads'), //JJ20261111
          _TabSpec('Re-inquiry', leadType: 7), //JJ20261111
          _TabSpec('Assign lead', leadType: 6), //JJ20261111
          _TabSpec('Fresh lead', leadType: 3),
          _TabSpec('Today visit', leadType: 1),
          _TabSpec('Pending visit', leadType: 2),
          _TabSpec('Closed', closed: true),
        ];

  Future<void> _loadCounts(List<_TabSpec> tabs, bool downline) async {
    final api = ref.read(leadApiProvider);
    final results = await Future.wait([
      for (final t in tabs)
        api
            .count(
              visit: widget.visit,
              leadType: t.leadType,
              allVisits: t.allVisits,
              downline: downline,
              closed: t.closed,
            )
            .then<int?>((n) => n)
            .catchError((_) => null),
    ]);
    if (!mounted) return;
    setState(
      () => _counts = {
        for (var i = 0; i < tabs.length; i++)
          if (results[i] != null) i: results[i]!,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final downline = ref.watch(
      downlineProvider(widget.visit ? 'visit' : 'lead'),
    );
    final int bump = ref.watch(leadReloadProvider);
    final int reload = _reload + bump;
    final key = '$reload-$downline-${tabs.length}';
    if (key != _countKey) {
      _countKey = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadCounts(tabs, downline);
      });
    }
    final body = DefaultTabController(
      key: ValueKey(tabs.length),
      length: tabs.length,
      initialIndex: widget.initialTab,
      child: Column(
        children: [
          Builder(
            builder: (ctx) => LeadSelectionBar(
              visit: widget.visit,
              selectableIds: () =>
                  _selectable[DefaultTabController.of(ctx).index] ?? const [],
              onAssigned: () => ref.read(leadReloadProvider.notifier).state++,
            ),
          ),
          const SizedBox(height: 6),
          _TabPills(tabs: [for (final t in tabs) t.title], counts: _counts),
          Expanded(
            child: TabBarView(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  _LeadTab(
                    key: ValueKey('${widget.visit}-${tabs[i].title}'),
                    visit: widget.visit,
                    spec: tabs[i],
                    onSelectable: (ids) => _selectable[i] = ids,
                    reloadKey: reload,
                    onChanged: () => setState(() => _reload++),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.visit ? 'Visits' : 'Leads',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          DownlineToggle(module: widget.visit ? 'visit' : 'lead'),
          AddHeaderButton(visit: widget.visit),
        ],
      ),
      body: body,
      bottomNavigationBar: AppBottomBar(selected: widget.visit ? 2 : 1),
    );
  }
}

class _LeadTab extends ConsumerStatefulWidget {
  const _LeadTab({
    super.key,
    required this.visit,
    required this.spec,
    required this.reloadKey,
    required this.onChanged,
    required this.onSelectable,
  });

  final bool visit;
  final _TabSpec spec;
  final int reloadKey;
  final VoidCallback onChanged;

  /// Reports the ids of the loaded rows that can be ticked for a bulk assign.
  final void Function(List<String> ids) onSelectable;

  @override
  ConsumerState<_LeadTab> createState() => _LeadTabState();
}

class _LeadTabState extends ConsumerState<_LeadTab>
    with AutomaticKeepAliveClientMixin {
  String _statusId = '';
  ListFilter _filter = ListFilter(); // JJ20261023
  List<({String id, String name})> _statuses = [];

  FilterKind get _kind => widget.spec.closed
      ? FilterKind.closed
      : widget.visit
      ? FilterKind.visit
      : widget.spec.leadType == 3
      ? FilterKind.fresh
      : FilterKind.lead;

  // Lead filter status 2 = "Visited": those leads cannot be assigned again.
  bool get _allowAssign =>
      _filter.status != '999' &&
      _filter.status != 'all' &&
      (widget.visit || _filter.status != '2');

  // Fresh lead tab: only leads without an inquiry status (no follow-up yet).
  bool get _freshOnly => !widget.visit && widget.spec.leadType == 3;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (!widget.spec.closed) {
      ref
          .read(leadApiProvider)
          .formLists()
          .then((l) {
            if (!mounted) return;
            final src = widget.visit ? l.visitStatuses : l.leadStatuses;
            setState(
              () => _statuses = [for (final s in src) (id: s.id, name: s.name)],
            );
          })
          .catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final api = ref.watch(leadApiProvider);
    final spec = widget.spec;
    final downline = ref.watch(
      downlineProvider(widget.visit ? 'visit' : 'lead'),
    );
    return PagedList(
      reloadKey:
          '${widget.reloadKey}-$_statusId-${_filter.signature}-$downline',
      searchHint: 'Search name, phone, project',
      onRowsChanged: (rows) => widget.onSelectable(
        spec.closed || spec.allVisits || !_allowAssign
            ? const []
            : [
                for (final r in rows)
                  if (leadRowAssignable(r)) leadRowId(r, widget.visit),
              ],
      ),
      rowFilter: _freshOnly
          ? (r) =>
                LeadApi.isFreshLeadRow(r) &&
                (!_filter.hasAge || _filter.matchesAge(r))
          : (_filter.hasAge ? _filter.matchesAge : null),
      searchTrailing: FilterButton(
        kind: _kind,
        filter: _filter,
        onChanged: (f) => setState(() => _filter = f),
      ),
      header: spec.closed || _statuses.isEmpty
          ? null
          : Container(
              height: 30,
              margin: const EdgeInsets.only(
                bottom: 2,
              ), // gap above comes from PagedList
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _chip('All', ''),
                  for (final s in _statuses) _chip(s.name, s.id),
                ],
              ),
            ),
      loader: (start, search) async {
        if (spec.closed) {
          return api.closedLeads(
            offset: start - 1,
            search: search,
            filter: _filter,
          );
        }
        final rows = await api.list(
          visit: widget.visit,
          leadType: spec.leadType,
          start: start,
          search: search,
          inquiryStatus: _statusId,
          allVisits: spec.allVisits,
          downline: downline,
          filter: _filter,
        );
        if (widget.visit &&
            mounted &&
            ref.read(allVisitViewProvider) != api.allVisitView) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted)
              ref.read(allVisitViewProvider.notifier).state = api.allVisitView;
          });
        }
        return rows;
      },
      itemBuilder: (context, r, reload) => LeadCard(
        row: r,
        visit: widget.visit,
        closed: spec.closed,
        restricted: spec.allVisits,
        allowAssign: _allowAssign,
        onChanged: widget.onChanged,
      ),
    );
  }

  Widget _chip(String label, String id) {
    final on = _statusId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => setState(() => _statusId = id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Brand.navy : Brand.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? Brand.navy : Brand.line),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
              color: on ? Colors.white : Brand.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Small scrollable pill tabs with a count badge (white, bordered; the active one is solid primary).
class _TabPills extends StatelessWidget {
  const _TabPills({required this.tabs, this.counts = const {}});

  final List<String> tabs;
  final Map<int, int> counts;

  @override
  Widget build(BuildContext context) {
    final c = DefaultTabController.of(context);
    return SizedBox(
      height: 34,
      child: AnimatedBuilder(
        animation: c.animation!,
        builder: (context, _) {
          final cur = c.index;
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 1),
            itemCount: tabs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final on = i == cur;
              return GestureDetector(
                onTap: () => c.animateTo(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? Brand.violet : Brand.card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: on ? Brand.violet : Brand.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: on
                              ? Colors.white
                              : Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                      if (counts[i] != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: on
                                ? Colors.white.withValues(alpha: 0.22)
                                : Brand.tint(0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${counts[i]}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: on ? Colors.white : Brand.violet,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
