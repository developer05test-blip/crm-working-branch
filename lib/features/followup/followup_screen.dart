import 'package:flutter/material.dart';
import '../../ui/downline_toggle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/repositories.dart';
import '../../ui/app_bottom_bar.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../common/list_filter.dart';
import '../leads/lead_module_screen.dart' show leadReloadProvider;
import 'followup_card.dart';
import 'followup_repository.dart';
import '../../core/l10n.dart';

class FollowupScreen extends ConsumerStatefulWidget {
  const FollowupScreen({
    super.key,
    this.initialTab = 0,
    this.initialKind = 0,
    this.statusId = '',
    this.standalone = false,
  });

  /// 0 pending, 1 today, 2 all.
  final int initialTab;
  final int initialKind;
  final String statusId;
  final bool standalone;

  @override
  ConsumerState<FollowupScreen> createState() => _FollowupScreenState();
}

/// The follow-up list API does not return a count yet. Set to true once the backend sends it.
const _showFollowupCounts = false;

class _FollowupScreenState extends ConsumerState<FollowupScreen> {
  // 0 = lead follow-ups, 1 = site-visit follow-ups (same flag as the RN lists).
  late int _kind = widget.initialKind;
  late String _statusId = widget.statusId;
  ListFilter _filter = ListFilter(); // JJ20261023
  int _reload = 0;
  Map<int, int> _counts = {};
  String _countKey = '';
  List<({String id, String name})> _leadStatuses = [];
  List<({String id, String name})> _visitStatuses = [];

  @override
  void initState() {
    super.initState();
    ref
        .read(leadApiProvider)
        .formLists()
        .then((l) {
          if (!mounted) return;
          setState(() {
            _leadStatuses = [
              for (final s in l.leadStatuses) (id: s.id, name: s.name),
            ];
            _visitStatuses = [
              for (final s in l.visitStatuses) (id: s.id, name: s.name),
            ];
          });
        })
        .catchError((_) {});
  }

  Future<void> _loadCounts(bool downline) async {
    if (!_showFollowupCounts)
      return; // also skips the 3 extra 500-row API calls
    final repo = ref.read(followupRepositoryProvider);
    const tabs = [FollowupTab.pending, FollowupTab.today, FollowupTab.all];
    final res = await Future.wait([
      for (final t in tabs)
        repo
            .list(t, leadsVisit: _kind, pageSize: 500, downline: downline)
            .then<int?>((r) => r.length)
            .catchError((_) => null),
    ]);
    if (!mounted) return;
    setState(
      () => _counts = {
        for (var i = 0; i < tabs.length; i++)
          if (res[i] != null) i: res[i]!,
      },
    );
  }

  Widget _chip(String label, String id) {
    final on = _statusId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => setState(() => _statusId = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Brand.violet : Brand.violet.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: on ? Brand.violet : Brand.violet.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (on) ...[
                const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: on ? Colors.white : Brand.violet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(followupRepositoryProvider);
    final statuses = _kind == 0 ? _leadStatuses : _visitStatuses;
    final downline = ref.watch(downlineProvider('followup'));
    final saved = ref.watch(
      leadReloadProvider,
    ); // a follow-up was added elsewhere
    final key = '$_kind-$_reload-$saved-$downline';
    if (key != _countKey) {
      _countKey = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadCounts(downline);
      });
    }
    final body = DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: SegmentedButton<int>(
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text('Leads'.tr),
                  icon: Icon(Icons.bolt_rounded),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Visits'.tr),
                  icon: Icon(Icons.place_rounded),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() {
                _kind = s.first;
                _statusId = '';
                _filter = ListFilter();
              }),
            ),
          ),
          _FollowupTabs(counts: _counts),
          Expanded(
            child: TabBarView(
              children: [
                for (final tab in [
                  FollowupTab.pending,
                  FollowupTab.today,
                  FollowupTab.all,
                ])
                  PagedList(
                    key: ValueKey('$_kind-${tab.name}'),
                    reloadKey:
                        '$_reload-$saved-$_statusId-${_filter.signature}-$downline',
                    searchHint: 'Search name, phone, project',
                    searchTrailing: FilterButton(
                      kind: _kind == 0 ? FilterKind.lead : FilterKind.visit,
                      filter: _filter,
                      onChanged: (f) => setState(() => _filter = f),
                    ),
                    rowFilter: _filter.hasAge ? _filter.matchesAge : null,
                    // JJ20261023: status chips + filter button, as in the RN follow-up lists.
                    header: Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 8,
                        bottom: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 28,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  _chip('All', ''),
                                  for (final s in statuses) _chip(s.name, s.id),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    loader: (start, search) => repo.list(
                      tab,
                      leadsVisit: _kind,
                      start: start,
                      search: search,
                      inquiryStatus: _statusId,
                      downline: downline,
                      filter: _filter,
                    ),
                    itemBuilder: (context, r, reload) => FollowupCard(
                      row: r,
                      visit: _kind == 1,
                      onChanged: () => setState(() => _reload++),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!widget.standalone) return body;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Follow-ups'.tr,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: const [DownlineToggle(module: 'followup')],
      ),
      body: body,
      bottomNavigationBar: const AppBottomBar(selected: 3),
    );
  }
}

/// Pending / Today / All tabs with an icon, colour and live count.
class _FollowupTabs extends StatelessWidget {
  const _FollowupTabs({required this.counts});

  final Map<int, int> counts;

  static const _items = [
    ('Pending', Icons.hourglass_top_rounded, Color(0xFFE11D48)),
    ('Today', Icons.today_rounded, Color(0xFFF59E0B)),
    ('All', Icons.list_alt_rounded, Color(0xFF2563EB)),
  ];

  @override
  Widget build(BuildContext context) {
    final c = DefaultTabController.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: AnimatedBuilder(
        animation: c.animation!,
        builder: (context, _) => Row(
          children: [
            for (var i = 0; i < _items.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _tab(c, i)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tab(TabController c, int i) {
    final (label, icon, color) = _items[i];
    final on = c.index == i;
    final n = _showFollowupCounts ? counts[i] : null;
    return GestureDetector(
      onTap: () => c.animateTo(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: on ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? color : color.withValues(alpha: 0.25)),
          boxShadow: on
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: on ? Colors.white : color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: on ? Colors.white : Brand.ink,
                ),
              ),
            ),
            if (n != null) ...[
              const SizedBox(width: 6),
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: on
                      ? Colors.white.withValues(alpha: 0.25)
                      : color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$n',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: on ? Colors.white : color,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
