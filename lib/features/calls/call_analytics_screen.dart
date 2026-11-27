import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/api_client.dart';
import '../../core/providers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../dashboard/dashboard_screen.dart' show showProfileMenu;

// ---------------------------------------------------------------- data

String _s(Object? v) => v?.toString() ?? '';

String _pick(Map<String, dynamic> r, List<String> keys) {
  for (final k in keys) {
    final v = _s(r[k]).trim();
    if (v.isNotEmpty) return v;
  }
  return '';
}

class CallRow {
  CallRow(Map<String, dynamic> r)
    : time = DateTime.tryParse(_s(r['FromDateTime'])) ?? DateTime.now(),
      seconds = int.tryParse(_s(r['Duration'])) ?? 0,
      status = _s(r['CallStatus']).toLowerCase(),
      associate = _pick(r, [
        'AgentName',
        'AssociateName',
        'UserName',
        'user_name',
        'EmployeeName',
      ]),
      role = _pick(r, ['DesignationName', 'RoleName', 'Designation']),
      source = _pick(r, ['SourceName', 'source_name', 'LeadSource']);

  final DateTime time;
  final int seconds;
  final String status;
  final String associate;
  final String role;
  final String source;

  bool get connected => seconds > 0 && status != 'missed';
}

/// Call log rows (same endpoint the IVR screen uses). Filtering and every figure on
/// the dashboard is computed on the device from these rows.
final callRowsProvider = FutureProvider.autoDispose<List<CallRow>>((ref) async {
  final api = ref.watch(apiProvider);
  final s = ref.watch(sessionProvider)!;
  final json = await api.post('api/IVRCalling/GetIVRCalling/${s.userId}', {});
  final r = json['Result'];
  final list = r is List ? r : (r is Map ? (r['Data'] ?? r['data']) : null);
  return list is List
      ? list
            .whereType<Map>()
            .map((e) => CallRow(Map<String, dynamic>.from(e)))
            .toList()
      : <CallRow>[];
});

typedef _Query = ({
  String from,
  String to,
  int assocId,
  String assocName,
  String status,
});

/// Asks the server for the analytics; if the endpoint is missing or fails, falls back
/// to computing the same figures from the call log on the device.
final callStatsProvider = FutureProvider.autoDispose.family<_Stats, _Query>((
  ref,
  q,
) async {
  final api = ref.watch(apiProvider);
  final s = ref.watch(sessionProvider)!;
  try {
    final json = await api
        .post('api/CallAnalytics/GetCallAnalytics/${s.userId}', {
          'FromDate': q.from,
          'ToDate': q.to,
          'AssociateId': q.assocId,
          'Status': q.status == 'Connected'
              ? 'Connected'
              : q.status == 'Not Connected'
              ? 'NotConnected'
              : 'All',
        });
    final r = json['Result'];
    if (r is Map && r['Summary'] is Map)
      return _Stats.fromApi(Map<String, dynamic>.from(r));
  } on SessionExpired {
    rethrow;
  } catch (_) {}
  final all = await ref.watch(callRowsProvider.future);
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final from = DateTime.parse(q.from), to = DateTime.parse(q.to);
  return _Stats(
    all.where((r) {
      final d = day(r.time);
      if (d.isBefore(from) || d.isAfter(to)) return false;
      if (q.assocName != 'All' && r.associate != q.assocName) return false;
      if (q.status == 'Connected' && !r.connected) return false;
      if (q.status == 'Not Connected' && r.connected) return false;
      return true;
    }).toList(),
  );
});

String _dur(int sec) {
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
  return h > 0
      ? '${h}h ${m}m'
      : '${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s';
}

String _hourLabel(int h) {
  final x = h % 12 == 0 ? 12 : h % 12;
  return '$x ${h < 12 ? 'AM' : 'PM'}';
}

class _Stats {
  _Stats(this.rows) {
    _total = rows.length;
    for (final r in rows) {
      byHour.putIfAbsent(r.time.hour, () => [0, 0]);
      byHour[r.time.hour]![0]++;
      byDay[r.time.weekday - 1][r.connected ? 0 : 1]++;
      final src = r.source.isEmpty ? 'Not a lead / Unknown' : r.source;
      bySource.putIfAbsent(src, () => [0, 0]);
      bySource[src]![0]++;
      if (r.connected) {
        connected++;
        talk += r.seconds;
        byHour[r.time.hour]![1]++;
        bySource[src]![1]++;
      }
      final a = r.associate.isEmpty ? 'Unknown' : r.associate;
      final ag = byAssoc.putIfAbsent(a, () => _Assoc(a, r.role));
      ag.total++;
      if (r.connected) {
        ag.connected++;
        ag.talk += r.seconds;
      }
    }
  }

  /// Builds the same figures from the server's `Result` (see CALL_ANALYTICS_API.md).
  _Stats.fromApi(Map<String, dynamic> r) : rows = const [], fromServer = true {
    int i(Object? v) => (v is num) ? v.toInt() : int.tryParse(_s(v)) ?? 0;
    List<Map<String, dynamic>> l(Object? v) => v is List
        ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];
    final sum = Map<String, dynamic>.from((r['Summary'] as Map?) ?? {});
    _total = i(sum['TotalCalls']);
    connected = i(sum['ConnectedCalls']);
    talk = i(sum['TotalTalkSeconds']);
    _avgTalk = i(sum['AvgTalkSeconds']);
    _uniqueAssociates = i(sum['UniqueAssociates']);
    for (final h in l(r['PeakHours'])) {
      byHour[i(h['Hour'])] = [i(h['TotalCalls']), i(h['ConnectedCalls'])];
    }
    for (final d in l(r['CallsByDay'])) {
      final idx = i(d['DayOfWeek']) - 1; // 1 = Monday ... 7 = Sunday
      if (idx >= 0 && idx < 7)
        byDay[idx] = [i(d['Connected']), i(d['NotConnected'])];
    }
    for (final x in l(r['CallsBySource'])) {
      final name = _s(x['Source']).isEmpty
          ? 'Not a lead / Unknown'
          : _s(x['Source']);
      bySource[name] = [i(x['TotalCalls']), i(x['ConnectedCalls'])];
    }
    for (final x in l(r['CallsByAssociate'])) {
      final a = _Assoc(_s(x['AssociateName']), _s(x['Role']))
        ..total = i(x['TotalCalls'])
        ..connected = i(x['ConnectedCalls'])
        ..talk = i(x['AvgTalkSeconds']) * i(x['ConnectedCalls']);
      byAssoc[a.name] = a;
    }
    for (final x in l(r['Associates'])) {
      associates[_s(x['Name'])] = i(x['Id']);
    }
    final bt = Map<String, dynamic>.from((r['BestTimeToCall'] as Map?) ?? {});
    if (_s(bt['Label']).isNotEmpty)
      _bestTime = (
        _s(bt['Label']),
        (bt['ConnectionRate'] as num?)?.toDouble() ?? 0,
      );
    final bd = Map<String, dynamic>.from((r['BestDayToCall'] as Map?) ?? {});
    if (_s(bd['Day']).isNotEmpty)
      _bestDay = (_s(bd['Day']), i(bd['CallsPicked']));
    _peakLabel = _s(r['PeakLabel']).isEmpty ? null : _s(r['PeakLabel']);
    final dl = Map<String, dynamic>.from((r['DelayCallAverage'] as Map?) ?? {});
    delaySeconds = dl['AvgDelaySeconds'] == null
        ? null
        : i(dl['AvgDelaySeconds']);
    dialCalls = i(dl['TotalDialCalls']);
  }

  final List<CallRow> rows;
  bool fromServer = false;
  int connected = 0, talk = 0;
  int _total = 0, _avgTalk = 0, _uniqueAssociates = 0;
  (String, double)? _bestTime;
  (String, int)? _bestDay;
  String? _peakLabel;
  int? delaySeconds;
  int dialCalls = 0;
  final associates = <String, int>{}; // name -> id (server only)
  final byHour = <int, List<int>>{}; // hour -> [total, connected]
  final byDay = List.generate(7, (_) => [0, 0]); // [connected, not connected]
  final bySource = <String, List<int>>{};
  final byAssoc = <String, _Assoc>{};

  int get total => _total;
  int get uniqueAssociates => fromServer ? _uniqueAssociates : byAssoc.length;
  int get notConnected => total - connected;
  double pct(int n) => total == 0 ? 0 : n * 100 / total;
  int get avgTalk =>
      fromServer ? _avgTalk : (connected == 0 ? 0 : talk ~/ connected);

  /// Best 2-hour window by connection rate (ties: more calls).
  (String, double) get bestTime {
    if (_bestTime != null) return _bestTime!;
    var best = (-1, -1.0, 0);
    for (var h = 0; h < 24; h += 2) {
      final t = (byHour[h]?[0] ?? 0) + (byHour[h + 1]?[0] ?? 0);
      final c = (byHour[h]?[1] ?? 0) + (byHour[h + 1]?[1] ?? 0);
      if (t == 0) continue;
      final rate = c * 100 / t;
      if (rate > best.$2 || (rate == best.$2 && t > best.$3))
        best = (h, rate, t);
    }
    if (best.$1 < 0) return ('-', 0);
    return (
      '${_hourLabel(best.$1)} - ${_hourLabel((best.$1 + 2) % 24)}',
      best.$2,
    );
  }

  (String, int) get bestDay {
    if (_bestDay != null) return _bestDay!;
    const names = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    var bi = -1, bc = 0;
    for (var i = 0; i < 7; i++) {
      if (byDay[i][0] > bc) {
        bc = byDay[i][0];
        bi = i;
      }
    }
    return bi < 0 ? ('-', 0) : (names[bi], bc);
  }

  /// Peak = the 2-hour window with most calls.
  String get peak {
    if (_peakLabel != null) return _peakLabel!;
    var bh = -1, bc = 0;
    for (var h = 0; h < 24; h++) {
      final t = (byHour[h]?[0] ?? 0) + (byHour[h + 1]?[0] ?? 0);
      if (t > bc) {
        bc = t;
        bh = h;
      }
    }
    return bh < 0 ? '-' : '${_hourLabel(bh)} - ${_hourLabel((bh + 2) % 24)}';
  }
}

class _Assoc {
  _Assoc(this.name, this.role);
  final String name, role;
  int total = 0, connected = 0, talk = 0;
}

// ---------------------------------------------------------------- screen

class CallAnalyticsScreen extends ConsumerStatefulWidget {
  const CallAnalyticsScreen({super.key, this.embedded = false});

  /// True when shown as the Home tab (no own app bar; the menu opens Home's drawer).
  final bool embedded;
  @override
  ConsumerState<CallAnalyticsScreen> createState() =>
      _CallAnalyticsScreenState();
}

class _CallAnalyticsScreenState extends ConsumerState<CallAnalyticsScreen> {
  DateTimeRange _range = DateTimeRange(start: _today(), end: _today());
  String _assoc = 'All', _status = 'All';
  Map<String, int> _assocIds = {};
  static final _fmt = DateFormat('dd MMM yyyy');
  static final _iso = DateFormat('yyyy-MM-dd');

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool get _isToday => _range.start == _today() && _range.end == _today();
  int get _activeFilters =>
      (_isToday ? 0 : 1) +
      (_assoc != 'All' ? 1 : 0) +
      (_status != 'All' ? 1 : 0);

  String get _rangeText => _range.start == _range.end
      ? (_isToday ? 'Today' : _fmt.format(_range.start))
      : '${_fmt.format(_range.start)} - ${_fmt.format(_range.end)}';

  Future<void> _openFilters(List<String> assocs) async {
    final r = await showModalBottomSheet<_CallFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _FilterSheet(
        initial: _CallFilter(_range, _assoc, _status),
        assocs: assocs,
      ),
    );
    if (r != null) {
      setState(() {
        _range = r.range;
        _assoc = r.assoc;
        _status = r.status;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = (
      from: _iso.format(_range.start),
      to: _iso.format(_range.end),
      assocId: _assocIds[_assoc] ?? 0,
      assocName: _assoc,
      status: _status,
    );
    final async = ref.watch(callStatsProvider(q));
    final cached = async.asData?.value;
    if (cached != null && cached.fromServer && cached.associates.isNotEmpty)
      _assocIds = cached.associates;
    final assocs =
        (_assocIds.isNotEmpty
                ? _assocIds.keys
                : (cached?.byAssoc.keys ?? const <String>[]))
            .toList()
          ..sort();
    final filterButton = _FilterButton(
      count: _activeFilters,
      onTap: () => _openFilters(assocs),
    );
    final content = RefreshIndicator(
      onRefresh: () async => ref.refresh(callStatsProvider(q).future),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(
                  'Could not load. Pull to retry.',
                  style: TextStyle(color: Brand.ink.withValues(alpha: 0.6)),
                ),
              ),
            ),
          ],
        ),
        data: (st) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _activeChips(),
            _hero(st),
            const SizedBox(height: 14),
            _kpis(st),
            const SizedBox(height: 14),
            _insights(st),
            const SizedBox(height: 14),
            _peakHours(st),
            const SizedBox(height: 14),
            _byDay(st),
            const SizedBox(height: 14),
            _bySource(st),
            const SizedBox(height: 14),
            _byAssociate(st),
          ],
        ),
      ),
    );
    if (widget.embedded) {
      return Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.menu_rounded, color: Brand.ink),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                  const Expanded(
                    child: Text(
                      'Call Analytics',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                  ),
                  filterButton,
                  const SizedBox(width: 10),
                  // Same profile menu as the other dashboards: Dashboard Style lives here.
                  GestureDetector(
                    onTap: () => showProfileMenu(context),
                    child: InitialAvatar(
                      ref.watch(sessionProvider)?.userName ?? '',
                      size: 36,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Call Analytics',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: filterButton,
          ),
        ],
      ),
      body: content,
    );
  }

  // ------------------------------------------------------------ filter chips + hero

  Widget _activeChips() {
    Widget chip(String label, VoidCallback onDelete) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Brand.violet,
          ),
        ),
        backgroundColor: Brand.tint(0.1),
        side: BorderSide(color: Brand.tint(0.25)),
        deleteIconColor: Brand.violet,
        onDeleted: onDelete,
        visualDensity: VisualDensity.compact,
      ),
    );
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(
            _rangeText,
            () => setState(
              () => _range = DateTimeRange(start: _today(), end: _today()),
            ),
          ),
          if (_assoc != 'All')
            chip(_assoc, () => setState(() => _assoc = 'All')),
          if (_status != 'All')
            chip(_status, () => setState(() => _status = 'All')),
        ],
      ),
    );
  }

  Widget _hero(_Stats st) {
    final rate = st.pct(st.connected);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: Brand.heroGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: rate / 100,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    color: Colors.white,
                  ),
                ),
                Text(
                  '${rate.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Connection rate',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  '${st.connected} of ${st.total} calls connected',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.timer_rounded,
                      size: 14,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_dur(st.talk)} talk time',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ KPI tiles

  Widget _kpis(_Stats st) {
    final tiles = [
      _Kpi(
        Icons.phone_rounded,
        Brand.blue,
        '${st.total}',
        'Total Calls',
        badge: '${st.uniqueAssociates}',
        badgeIcon: Icons.groups_rounded,
        badgeColor: Brand.blue,
      ),
      _Kpi(
        Icons.phone_callback_rounded,
        const Color(0xFF16A34A),
        '${st.connected}',
        'Connected Calls',
        badge: '${st.pct(st.connected).toStringAsFixed(1)}%',
        badgeIcon: Icons.trending_up_rounded,
        badgeColor: const Color(0xFF16A34A),
      ),
      _Kpi(
        Icons.phone_missed_rounded,
        Brand.rose,
        '${st.notConnected}',
        'Not Connected',
        badge: '${st.pct(st.notConnected).toStringAsFixed(1)}%',
        badgeIcon: Icons.trending_down_rounded,
        badgeColor: Brand.rose,
      ),
      _Kpi(
        Icons.timer_rounded,
        const Color(0xFF7C3AED),
        _dur(st.talk),
        'Total Talk Time',
      ),
      _Kpi(
        Icons.hourglass_bottom_rounded,
        Brand.amber,
        _dur(st.avgTalk),
        'Avg Talk Time',
      ),
    ];
    return LayoutBuilder(
      builder: (_, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var i = 0; i < tiles.length; i++)
              SizedBox(width: i == 4 ? c.maxWidth : w, child: tiles[i]),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------ insights

  Widget _insights(_Stats st) {
    final (time, rate) = st.bestTime;
    final (day, picked) = st.bestDay;
    return Column(
      children: [
        _insight(
          Icons.access_time_rounded,
          'BEST TIME TO CALL',
          time,
          'Highest connection rate recorded',
          '${rate.toStringAsFixed(0)}%',
          'Connection Rate',
        ),
        const SizedBox(height: 12),
        _insight(
          Icons.event_available_rounded,
          'BEST DAY TO CALL',
          day,
          'Highest call response volume',
          '$picked',
          'Calls Picked',
        ),
        const SizedBox(height: 12),
        _insight(
          Icons.person_outline_rounded,
          'DELAY CALL AVERAGE',
          st.delaySeconds == null ? '-' : _dur(st.delaySeconds!),
          'Per call Average',
          '${st.dialCalls}',
          'Total Dial Calls',
        ),
      ],
    );
  }

  Widget _insight(
    IconData icon,
    String label,
    String value,
    String sub,
    String big,
    String bigLabel,
  ) => SoftCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 14, color: Brand.blue),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Brand.blue,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Brand.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sub,
                style: TextStyle(
                  fontSize: 12,
                  color: Brand.ink.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 110,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: Brand.blue.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Brand.blue.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Text(
                big,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Brand.blue,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                bigLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Brand.blue,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  // ------------------------------------------------------------ charts

  Widget _cardHeader(
    IconData icon,
    String title,
    String sub, {
    Color? color,
    Widget? trailing,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color ?? Brand.blue),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              sub,
              style: TextStyle(
                fontSize: 12,
                color: Brand.ink.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
      ?trailing,
    ],
  );

  Widget _legend(List<(String, Color)> items) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final i in items) ...[
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: i.$2, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(i.$1, style: TextStyle(fontSize: 11, color: Brand.ink)),
        const SizedBox(width: 12),
      ],
    ],
  );

  Widget _peakHours(_Stats st) {
    final hours = st.byHour.keys.toList()..sort();
    final peak = st.peak;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.bar_chart_rounded,
            'Peak Calling Hours',
            'Hourly call distribution and connection peak periods',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Brand.blue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Peak: $peak',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Brand.blue,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _legend([
            ('Total Calls', Brand.blue.withValues(alpha: 0.35)),
            ('Connected Calls', const Color(0xFF4CAF50)),
          ]),
          const SizedBox(height: 8),
          if (hours.isEmpty)
            const _Empty()
          else
            SizedBox(
              height: 220,
              child: CustomPaint(
                size: Size.infinite,
                painter: _BarPainter(
                  labels: [for (final h in hours) _hourLabel(h)],
                  totals: [for (final h in hours) st.byHour[h]![0]],
                  connected: [for (final h in hours) st.byHour[h]![1]],
                  totalColor: Brand.blue,
                  textColor: Brand.ink,
                  gridColor: Brand.line,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _byDay(_Stats st) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _cardHeader(
          Icons.calendar_month_rounded,
          'Calls by Day',
          'Connected vs Not Connected activity',
        ),
        const SizedBox(height: 12),
        _legend([
          ('Connected', const Color(0xFF16A34A)),
          ('Not Connected', Brand.rose),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: CustomPaint(
            size: Size.infinite,
            painter: _LinePainter(
              labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
              a: [for (final d in st.byDay) d[0]],
              b: [for (final d in st.byDay) d[1]],
              colorA: const Color(0xFF16A34A),
              colorB: Brand.rose,
              textColor: Brand.ink,
              gridColor: Brand.line,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _bySource(_Stats st) {
    final entries = st.bySource.entries.toList()
      ..sort((a, b) => b.value[0].compareTo(a.value[0]));
    final colors = [Brand.navy, Brand.blue, Brand.amber, Brand.rose];
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.hub_rounded,
            'Calls by Source',
            'Lead source connectivity share',
            color: const Color(0xFF7C3AED),
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty) const _Empty(),
          for (var i = 0; i < entries.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    entries[i].key,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Brand.ink,
                    ),
                  ),
                ),
                Text(
                  '${entries[i].value[0]} calls (${(entries[i].value[1] * 100 / entries[i].value[0]).round()}% connected)',
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.ink.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: entries[i].value[1] / entries[i].value[0],
                backgroundColor: Brand.line,
                color: colors[i % colors.length],
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _byAssociate(_Stats st) {
    final list = st.byAssoc.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));
    TextStyle head = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w800,
      color: Brand.ink.withValues(alpha: 0.6),
    );
    Widget cell(double w, Widget c) => SizedBox(width: w, child: c);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.groups_rounded,
            'Calls by Associate',
            'Individual team connectivity & talk-time performance',
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const _Empty()
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                children: [
                  Container(
                    color: Brand.fill,
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 8,
                    ),
                    child: Row(
                      children: [
                        cell(170, Text('ASSOCIATE NAME', style: head)),
                        cell(90, Text('TOTAL CALLS', style: head)),
                        cell(90, Text('CONNECTED', style: head)),
                        cell(110, Text('NOT CONNECTED', style: head)),
                        cell(120, Text('CONNECTION RATE', style: head)),
                        cell(110, Text('AVG TALK TIME', style: head)),
                        cell(100, Text('PERFORMANCE', style: head)),
                      ],
                    ),
                  ),
                  for (var i = 0; i < list.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: Brand.line)),
                      ),
                      child: Row(
                        children: [
                          cell(
                            170,
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: Brand.blue.withValues(
                                    alpha: 0.15,
                                  ),
                                  child: Text(
                                    _initials(list[i].name),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Brand.blue,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        list[i].name,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Brand.ink,
                                          fontSize: 13,
                                        ),
                                      ),
                                      if (list[i].role.isNotEmpty)
                                        Text(
                                          list[i].role,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Brand.ink.withValues(
                                              alpha: 0.6,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          cell(
                            90,
                            Text(
                              '${list[i].total}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Brand.ink,
                              ),
                            ),
                          ),
                          cell(
                            90,
                            Text(
                              '${list[i].connected}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ),
                          cell(
                            110,
                            Text(
                              '${list[i].total - list[i].connected}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Brand.rose,
                              ),
                            ),
                          ),
                          cell(
                            120,
                            Text(
                              '${(list[i].connected * 100 / math.max(1, list[i].total)).toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Brand.ink,
                              ),
                            ),
                          ),
                          cell(
                            110,
                            Text(
                              _dur(
                                list[i].connected == 0
                                    ? 0
                                    : list[i].talk ~/ list[i].connected,
                              ),
                              style: TextStyle(color: Brand.ink),
                            ),
                          ),
                          cell(
                            100,
                            i == 0
                                ? const _Badge('Top Caller')
                                : const SizedBox(),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _initials(String n) {
    final p = n.trim().split(RegExp(r'\s+'));
    return (p.first.isEmpty
            ? '?'
            : p.first[0] + (p.length > 1 ? p.last[0] : ''))
        .toUpperCase();
  }
}

// ---------------------------------------------------------------- small widgets

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Center(
      child: Text(
        'No data for the selected filters',
        style: TextStyle(color: Brand.ink.withValues(alpha: 0.5)),
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFF16A34A).withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: Color(0xFF16A34A),
      ),
    ),
  );
}

class _Kpi extends StatelessWidget {
  const _Kpi(
    this.icon,
    this.color,
    this.value,
    this.label, {
    this.badge,
    this.badgeIcon,
    this.badgeColor,
  });
  final IconData icon;
  final Color color;
  final String value, label;
  final String? badge;
  final IconData? badgeIcon;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor!.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, size: 12, color: badgeColor),
                    const SizedBox(width: 4),
                    Text(
                      badge!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: badgeColor,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: Brand.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Brand.ink.withValues(alpha: 0.6),
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- painters

int _niceMax(int m) {
  if (m <= 4) return 4;
  final step = (m / 4).ceil();
  return step * 4;
}

void _text(
  Canvas c,
  String s,
  Offset o,
  Color color, {
  TextAlign align = TextAlign.center,
  double size = 10,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(color: color, fontSize: size),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final dx = align == TextAlign.right ? o.dx - tp.width : o.dx - tp.width / 2;
  tp.paint(c, Offset(dx, o.dy - tp.height / 2));
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.labels,
    required this.totals,
    required this.connected,
    required this.totalColor,
    required this.textColor,
    required this.gridColor,
  });
  final List<String> labels;
  final List<int> totals, connected;
  final Color totalColor, textColor, gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0, bottom = 22.0;
    final h = size.height - bottom, w = size.width - left;
    final maxV = _niceMax(totals.fold(0, math.max));
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = h - h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      _text(
        canvas,
        '${maxV * i ~/ 4}',
        Offset(left - 6, y),
        textColor.withValues(alpha: 0.6),
        align: TextAlign.right,
      );
    }
    final n = labels.length, slot = w / n, bw = math.min(26.0, slot * 0.32);
    final peak = totals.indexOf(totals.fold(0, math.max));
    for (var i = 0; i < n; i++) {
      final cx = left + slot * i + slot / 2;
      final strong = i == peak || totals[i] >= totals.fold(0, math.max) * 0.8;
      void bar(double x, int v, Color col) {
        final bh = h * v / maxV;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, h - bh, bw, bh),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()..color = col,
        );
      }

      bar(
        cx - bw - 1,
        totals[i],
        totalColor.withValues(alpha: strong ? 1 : 0.28),
      );
      bar(
        cx + 1,
        connected[i],
        const Color(0xFF4CAF50).withValues(alpha: 0.75),
      );
      _text(
        canvas,
        labels[i],
        Offset(cx, h + 12),
        textColor.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) => true;
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.labels,
    required this.a,
    required this.b,
    required this.colorA,
    required this.colorB,
    required this.textColor,
    required this.gridColor,
  });
  final List<String> labels;
  final List<int> a, b;
  final Color colorA, colorB, textColor, gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0, bottom = 22.0, pad = 12.0;
    final h = size.height - bottom - 8, w = size.width - left - pad * 2;
    final maxV = _niceMax([...a, ...b].fold(0, math.max));
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = 8 + h - h * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), grid);
      _text(
        canvas,
        '${maxV * i ~/ 4}',
        Offset(left - 6, y),
        textColor.withValues(alpha: 0.6),
        align: TextAlign.right,
      );
    }
    Offset pt(int i, int v) =>
        Offset(left + pad + w * i / (labels.length - 1), 8 + h - h * v / maxV);
    void series(List<int> d, Color col) {
      final pts = [for (var i = 0; i < d.length; i++) pt(i, d[i])];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 0; i < pts.length - 1; i++) {
        final mx = (pts[i].dx + pts[i + 1].dx) / 2;
        path.cubicTo(
          mx,
          pts[i].dy,
          mx,
          pts[i + 1].dy,
          pts[i + 1].dx,
          pts[i + 1].dy,
        );
      }
      final fill = Path.from(path)
        ..lineTo(pts.last.dx, 8 + h)
        ..lineTo(pts.first.dx, 8 + h)
        ..close();
      canvas.drawPath(fill, Paint()..color = col.withValues(alpha: 0.08));
      canvas.drawPath(
        path,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      for (final p in pts) {
        canvas.drawCircle(p, 3.5, Paint()..color = Colors.white);
        canvas.drawCircle(
          p,
          3.5,
          Paint()
            ..color = col
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }

    series(a, colorA);
    series(b, colorB);
    for (var i = 0; i < labels.length; i++) {
      _text(
        canvas,
        labels[i],
        Offset(left + pad + w * i / (labels.length - 1), size.height - 8),
        textColor.withValues(alpha: 0.7),
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter o) => true;
}

// ---------------------------------------------------------------- filter UI (same look as the list filters)

class _CallFilter {
  _CallFilter(this.range, this.assoc, this.status);
  DateTimeRange range;
  String assoc, status;
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Brand.tint(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Brand.tint(0.25)),
          ),
          child: Icon(Icons.tune_rounded, size: 18, color: Brand.violet),
        ),
      ),
      if (count > 0)
        Positioned(
          right: -4,
          top: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Brand.rose,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
    ],
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.assocs});
  final _CallFilter initial;
  final List<String> assocs;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final _f = _CallFilter(
    widget.initial.range,
    widget.initial.assoc,
    widget.initial.status,
  );
  static final _fmt = DateFormat('dd MMM yyyy');

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  void _preset(DateTime from, DateTime to) =>
      setState(() => _f.range = DateTimeRange(start: from, end: to));

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      context: context,
      firstDate: DateTime(2018),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _f.range,
    );
    if (r != null) setState(() => _f.range = r);
  }

  Future<void> _pickAssoc() async {
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AssocPicker(items: widget.assocs, selected: _f.assoc),
    );
    if (v != null) setState(() => _f.assoc = v);
  }

  Widget _chip(String label, bool on, VoidCallback tap) => ChoiceChip(
    label: Text(label),
    selected: on,
    showCheckmark: false,
    selectedColor: Brand.violet,
    backgroundColor: Brand.violet.withValues(alpha: 0.06),
    side: BorderSide(
      color: on ? Brand.violet : Brand.violet.withValues(alpha: 0.18),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    labelStyle: TextStyle(
      color: on ? Colors.white : Brand.ink,
      fontWeight: FontWeight.w600,
    ),
    onSelected: (_) => tap(),
  );

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
  );

  @override
  Widget build(BuildContext context) {
    final t = _today;
    final r = _f.range;
    bool is_(DateTime a, DateTime b) => r.start == a && r.end == b;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    gradient: Brand.heroGradient,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                Expanded(
                  child: Text(
                    'Filters',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    _CallFilter(DateTimeRange(start: t, end: t), 'All', 'All'),
                  ),
                  child: const Text('Clear filter'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _title('Date'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _chip('Today', is_(t, t), () => _preset(t, t)),
                      _chip(
                        'Yesterday',
                        is_(
                          t.subtract(const Duration(days: 1)),
                          t.subtract(const Duration(days: 1)),
                        ),
                        () => _preset(
                          t.subtract(const Duration(days: 1)),
                          t.subtract(const Duration(days: 1)),
                        ),
                      ),
                      _chip(
                        'Last 7 days',
                        is_(t.subtract(const Duration(days: 6)), t),
                        () => _preset(t.subtract(const Duration(days: 6)), t),
                      ),
                      _chip(
                        'This month',
                        is_(DateTime(t.year, t.month, 1), t),
                        () => _preset(DateTime(t.year, t.month, 1), t),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  title: const Text(
                    'From - to date',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    r.start == r.end
                        ? _fmt.format(r.start)
                        : '${_fmt.format(r.start)} - ${_fmt.format(r.end)}',
                  ),
                  trailing: const Icon(Icons.date_range_rounded, size: 18),
                  onTap: _pickRange,
                ),
                ListTile(
                  title: const Text(
                    'Associate',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(_f.assoc),
                  trailing: _f.assoc == 'All'
                      ? const Icon(Icons.chevron_right_rounded)
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _f.assoc = 'All'),
                        ),
                  onTap: _pickAssoc,
                ),
                _title('Status'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final s in const [
                        'All',
                        'Connected',
                        'Not Connected',
                      ])
                        _chip(
                          s,
                          _f.status == s,
                          () => setState(() => _f.status = s),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, _f),
                child: const Text('Show result'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssocPicker extends StatefulWidget {
  const _AssocPicker({required this.items, required this.selected});
  final List<String> items;
  final String selected;
  @override
  State<_AssocPicker> createState() => _AssocPickerState();
}

class _AssocPickerState extends State<_AssocPicker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final shown = [
      'All',
      ...widget.items,
    ].where((n) => n.toLowerCase().contains(_q)).toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Associate',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search',
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(shown[i]),
                  trailing: shown[i] == widget.selected
                      ? Icon(Icons.check_rounded, color: Brand.violet)
                      : null,
                  onTap: () => Navigator.pop(context, shown[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
