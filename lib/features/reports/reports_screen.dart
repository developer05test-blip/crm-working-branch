import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/paged_list.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

/// One report from the RN "Report" menu: its endpoint and how the request body is built.
class _Report {
  const _Report(this.title, this.icon, this.build, {this.emi = false});

  final String title;
  final IconData icon;

  /// Returns (path, body) for the chosen range; `team` is the "my team" switch.
  final (String, Map<String, dynamic>) Function(
    String user,
    DateTime from,
    DateTime to,
    bool team,
  )
  build;

  /// Upcoming EMI / EMI Due are only offered when the user's `charges_flag` is 1.
  final bool emi;
}

String _d(DateTime d, String f) => DateFormat(f).format(d);

final _reports = <_Report>[
  _Report(
    'Associate Ledger',
    Icons.menu_book_rounded,
    (u, f, t, team) => (
      'api/v2/associate/ledger',
      {
        'FromDate': _d(f, 'yyyy/MM/dd'),
        'ToDate': _d(t, 'yyyy/MM/dd'),
        'AssociateId': u,
      },
    ),
  ),
  _Report(
    'Associate Wise Booking',
    Icons.verified_rounded,
    (u, f, t, team) => (
      'api/report/associate-wise-booking',
      {
        'FromDate': _d(f, 'MM-dd-yyyy'),
        'ToDate': _d(t, 'MM-dd-yyyy'),
        'AssociateID': u,
        'TeamWise': team ? 1 : 0,
        'UnitTypeId': null,
        'ProjectId': null,
      },
    ),
  ),
  _Report(
    'Daily Task',
    Icons.today_rounded,
    (u, f, t, team) => (
      'api/report/dailytask?offset=0&pagesize=30',
      {
        'FromDate': _d(f, 'yyyy/MM/dd'),
        'ToDate': _d(t, 'yyyy/MM/dd'),
        'AssociateID': u,
        'team_wise': team ? 1 : 0,
      },
    ),
  ),
  _Report(
    'Project Daily Task',
    Icons.today_rounded,
    (u, f, t, team) => (
      'api/report/projectwisedailytask?offset=0&pagesize=30',
      {
        'FromDate': _d(f, 'yyyy/MM/dd'),
        'ToDate': _d(t, 'yyyy/MM/dd'),
        'AssociateID': u,
        'team_wise': team ? 1 : 0,
      },
    ),
  ),
  _Report(
    'Upcoming EMI',
    Icons.event_available_rounded,
    emi: true,
    (u, f, t, team) => (
      'api/report/UpComingEMI?offset=0&pagesize=20',
      {
        'TeamWise': team ? 1 : 0,
        'preOffset': 0,
        'nextOffset': 20,
        'SearchText': '',
        'FromDate': _d(f, 'yyyy-MM-dd'),
        'ToDate': _d(t, 'yyyy-MM-dd'),
        'AssociateId': u,
        'UnitTypeId': null,
        'ProjectId': null,
        'UnitId': null,
      },
    ),
  ),
  _Report(
    'EMI Due',
    Icons.event_busy_rounded,
    emi: true,
    (u, f, t, team) => (
      'api/report/EMIDue?offset=0&pagesize=20',
      {
        'TeamWise': team ? 1 : 0,
        'preOffset': 0,
        'nextOffset': 20,
        'SearchText': '',
        'FromDate': _d(f, 'yyyy-MM-dd'),
        'ToDate': _d(t, 'yyyy-MM-dd'),
        'AssociateId': u,
        'UnitTypeId': null,
        'ProjectId': null,
        'UnitId': null,
      },
    ),
  ),
  _Report(
    'Associate (Size) Details',
    Icons.straighten_rounded,
    (u, f, t, team) => (
      'api/v1/AssociateWiseBookingSize',
      {
        'PreOffset': 0,
        'NextOffset': 40,
        'from_date': _d(f, 'yyyy-MM-dd'),
        'to_date': _d(t, 'yyyy-MM-dd'),
        'associated_id': u,
        'team_wise': team ? 1 : 0,
        'unit_type': 0,
        'project_id': [],
        'detail_type': 0,
        'unit_id': '',
      },
    ),
  ),
  _Report(
    'Associate (Size) Summary',
    Icons.summarize_rounded,
    (u, f, t, team) => (
      'api/v1/AssociateWiseBookingSize',
      {
        'PreOffset': 0,
        'NextOffset': 40,
        'from_date': _d(f, 'yyyy-MM-dd'),
        'to_date': _d(t, 'yyyy-MM-dd'),
        'associated_id': u,
        'team_wise': team ? 1 : 0,
        'unit_type': 0,
        'project_id': [],
        'detail_type': 1,
        'unit_id': '',
      },
    ),
  ),
  _Report(
    'Day Wise Summary',
    Icons.calendar_view_day_rounded,
    (u, f, t, team) => (
      'api/report/DayWiseSummary?offset=0&pagesize=30',
      {
        'FromDate': _d(f, 'yyyy/MM/dd'),
        'ToDate': _d(t, 'yyyy/MM/dd'),
        'AssociateID': u,
        'team_wise': team ? 1 : 0,
      },
    ),
  ),
  _Report(
    'Call Log Summary',
    Icons.phone_in_talk_rounded,
    (u, f, t, team) => (
      'api/v1/calllogsummary',
      {
        'CompanyID': 1,
        'PreOffset': 0,
        'NextOffset': 20,
        'fromdate': _d(f, 'yyyy-MM-dd'),
        'todate': _d(t, 'yyyy-MM-dd'),
        'associate_id': u,
        'Calltype': '',
        'SearchText': '',
        'Leadvisit': 1,
        'findnum': '',
        'device_id': '',
        'iscall': 1,
      },
    ),
  ),
];

/// Report menu: grid of report cards.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chargesOn = ref.watch(_chargesFlagProvider).value ?? false;
    final items = [
      for (final r in _reports)
        if (!r.emi || chargesOn) r,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Report'.tr,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          FormHero(
            icon: Icons.insights_rounded,
            title: 'Reports'.tr,
            subtitle: '${items.length} reports available',
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.15,
            children: [
              for (var i = 0; i < items.length; i++)
                _ReportTile(
                  report: items[i],
                  accent: Brand.accents[i % Brand.accents.length],
                  onTap: () => context.push('/report', extra: items[i].title),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({
    required this.report,
    required this.accent,
    required this.onTap,
  });

  final _Report report;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [accent, accent.withValues(alpha: 0.68)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              Positioned(
                right: -22,
                top: -22,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              ),
              Positioned(
                right: 6,
                bottom: 4,
                child: Icon(
                  report.icon,
                  size: 54,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(report.icon, color: Colors.white, size: 22),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            report.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ],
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

final _chargesFlagProvider = FutureProvider<bool>((ref) async {
  // RN reads charges_flag from the login response; fall back to the profile for old sessions.
  if (ref.read(sessionProvider)?.chargesFlag == '1') return true;
  final p = await ref.read(dashboardRepositoryProvider).profile();
  return '${p['charges_flag']}' == '1';
});

/// A single report: date range + "my team" switch, results as cards.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.title});

  final String title;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  late final _Report _report = _reports.firstWhere(
    (r) => r.title == widget.title,
  );
  var _from = DateTime.now();
  var _to = DateTime.now();
  var _team = true;
  var _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Results come back as a list, or as an object wrapping the list (`Data`, ...).
  List<Map<String, dynamic>> _extract(Object? result) {
    List<Map<String, dynamic>> maps(List l) =>
        l.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (result is List) return maps(result);
    if (result is Map) {
      if (result['Data'] is List) return maps(result['Data'] as List);
      for (final v in result.values) {
        if (v is List && v.isNotEmpty && v.first is Map) return maps(v);
      }
      return [Map<String, dynamic>.from(result)];
    }
    return const [];
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = ref.read(sessionProvider)!.userId;
      final (path, body) = _report.build(user, _from, _to, _team);
      final json = await ref.read(apiProvider).post(path, body);
      if (!mounted) return;
      if (json['StatusCode'] == 200) {
        setState(() => _rows = _extract(json['Result']));
      } else {
        setState(() {
          _rows = const [];
          _error = '${json['Message'] ?? 'No data'}';
        });
      }
    } on SessionExpired {
      if (mounted) context.go('/login');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load report');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick() async {
    final r = await showDateRangePicker(
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (r == null) return;
    _from = r.start;
    _to = r.end;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('dd MMM yyyy');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.title} report',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            decoration: BoxDecoration(
              gradient: Brand.heroGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Brand.royal.withValues(alpha: 0.22),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pick,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.date_range_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${f.format(_from)} - ${f.format(_to)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Team'.tr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Switch(
                  value: _team,
                  activeThumbColor: Colors.white,
                  activeTrackColor: Colors.white.withValues(alpha: 0.35),
                  onChanged: (v) {
                    _team = v;
                    _load();
                  },
                ),
              ],
            ),
          ),
          if (!_loading && _rows.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: StatusChip('${_rows.length} records'),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_rounded,
                          size: 48,
                          color: Brand.ink.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 8),
                        Text(_error ?? 'No data found'),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                      itemCount: _rows.length,
                      itemBuilder: (_, i) => _ReportRow(
                        index: i + 1,
                        row: _rows[i],
                        accent:
                            Brand.accents[_reports.indexOf(_report) %
                                Brand.accents.length],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// One result of a report: numbered header, highlighted amounts, then every field.
class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.index,
    required this.row,
    required this.accent,
  });

  final int index;
  final Map<String, dynamic> row;
  final Color accent;

  static bool _isMoney(String k) {
    final l = k.toLowerCase();
    return l.contains('amount') ||
        l.contains('balance') ||
        l.contains('due') ||
        l.contains('credit') ||
        l.contains('debit') ||
        l.contains('total');
  }

  @override
  Widget build(BuildContext context) {
    String val(String k) => '${row[k] ?? ''}'.trim();
    bool usable(MapEntry<String, dynamic> e) =>
        e.value != null &&
        e.value is! Map &&
        e.value is! List &&
        val(e.key).isNotEmpty &&
        val(e.key) != 'null';
    final named = row.entries.where(usable).where((e) {
      final l = e.key.toLowerCase();
      return l.contains('name') ||
          l.contains('associate') ||
          l.contains('project');
    });
    final title = named.isNotEmpty
        ? val(named.first.key)
        : (row.entries.where(usable).isEmpty
              ? 'Record $index'
              : val(row.entries.where(usable).first.key));
    final money = row.entries
        .where(usable)
        .where((e) => _isMoney(e.key) && num.tryParse(val(e.key)) != null)
        .take(3)
        .toList();
    String label(String k) => k
        .replaceAll('_', ' ')
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Brand.line),
        boxShadow: [
          BoxShadow(
            color: Brand.royal.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 5)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accent, accent.withValues(alpha: 0.65)],
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                ),
              ],
            ),
            if (money.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final m in money)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label(m.key),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Brand.ink.withValues(alpha: 0.6),
                            ),
                          ),
                          Text(
                            '₹ ${val(m.key)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 6),
                dense: true,
                title: Text(
                  'All details'.tr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                children: [DetailFields(row)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
