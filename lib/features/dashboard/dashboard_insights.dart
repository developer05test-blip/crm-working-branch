import 'package:intl/intl.dart';

String _s(Object? v) => v?.toString() ?? '';

DateTime? parseDate(Object? v) => DateTime.tryParse(_s(v));

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Reporting windows shared by the conversion and lead-source cards.
enum Period {
  today('Today', 'Today', 'today'),
  week('This Week', 'Last 7 days', 'in the last 7 days'),
  month('This Month', 'Month to date', 'this month');

  const Period(this.tab, this.label, this.phrase);
  final String tab;
  final String label;
  final String phrase;

  bool contains(DateTime d, DateTime now) {
    var from = DateTime(now.year, now.month, now.day);
    if (this == Period.week) from = from.subtract(const Duration(days: 6));
    if (this == Period.month) from = DateTime(now.year, now.month, 1);
    return !d.isBefore(from) && !d.isAfter(now);
  }
}

/// One follow-up (lead or visit) shown on the calendar.
class CalendarItem {
  CalendarItem({
    required this.at,
    required this.name,
    required this.phone,
    required this.project,
    required this.status,
    required this.isVisit,
    required this.id,
    this.isBooking = false,
  });

  final DateTime at;
  final String name;
  final String phone;
  final String project;
  final String status;
  final bool isVisit;
  final String id;
  final bool isBooking;

  factory CalendarItem.fromRow(Map<String, dynamic> r, {required bool visit}) =>
      CalendarItem(
        at:
            parseDate(r['next_followup_schedule_at']) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        name: _s(r['customer_name']),
        phone: _s(r['dial_phone'] ?? r['customer_phone']),
        project: _s(r['project_name']),
        status: _s(r['inquiry_status_name']),
        isVisit: visit,
        id: _s(visit ? r['visit_id'] : r['lead_id']),
      );

  /// A booking, placed on its booking date.
  factory CalendarItem.fromBooking(Map<String, dynamic> r) => CalendarItem(
    at: parseDate(r['booking_date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    name: _s(r['customer_name']),
    phone: _s(r['customer_phone']),
    project: _s(r['project_name']),
    status: _s(r['booking_status_name']).isNotEmpty
        ? _s(r['booking_status_name'])
        : _s(r['status']),
    isVisit: false,
    isBooking: true,
    id: _s(r['booking_id']),
  );
}

class ConversionStats {
  const ConversionStats(
    this.total,
    this.converted,
    this.scheduled, {
    this.stages = const [],
    this.booked = 0,
    this.summary = '',
  });
  final int total;
  final int converted;
  final int scheduled;

  /// Funnel stages (label, count) built from the real lead / visit data.
  final List<(String, int)> stages;
  final int booked;

  /// Server-written sentence for the card footer (empty when computed locally).
  final String summary;
  double get rate => total == 0 ? 0 : booked / total;

  /// Builds the funnel from `GetLeadToVisitFunnel`'s `Result` object.
  factory ConversionStats.fromApi(Map<dynamic, dynamic> r) {
    int n(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
    final steps = r['Steps'] is List
        ? (r['Steps'] as List).whereType<Map>().toList()
        : <Map>[];
    steps.sort((a, b) => n(a['Step']).compareTo(n(b['Step'])));
    return ConversionStats(
      n(r['TotalLeads']),
      n(r['SiteVisits']),
      0,
      booked: n(r['Converted']),
      summary: _s(r['Summary']),
      stages: [for (final e in steps) (_s(e['Label']), n(e['Count']))],
    );
  }
}

class ActivityEntry {
  const ActivityEntry(this.at, this.name, this.text, this.tag, this.kind);
  final DateTime at;
  final String name;
  final String text;
  final String tag; // New Lead / Follow-up / Site Visit
  final String kind;
}

/// Everything the compact dashboard's graphs and calendar need, derived from the latest
/// lead, visit and follow-up lists (up to 200 rows each).
class Insights {
  Insights({
    required this.leads,
    required this.visits,
    required this.fresh,
    required this.leadFollowups,
    required this.visitFollowups,
    this.bookings = const [],
  });

  final List<Map<String, dynamic>> leads;
  final List<Map<String, dynamic>> visits;
  final List<Map<String, dynamic>> fresh;
  final List<Map<String, dynamic>> leadFollowups;
  final List<Map<String, dynamic>> visitFollowups;
  final List<Map<String, dynamic>> bookings;

  late final DateTime now = DateTime.now();

  DateTime? _leadDate(Map<String, dynamic> r) =>
      parseDate(r['lead_date'] ?? r['customer_registration_date']);

  List<Map<String, dynamic>> leadsIn(Period p) => leads.where((l) {
    final d = _leadDate(l);
    return d != null && p.contains(d, now);
  }).toList();

  int freshIn(Period p) => fresh.where((l) {
    final d = _leadDate(l);
    return d != null && p.contains(d, now);
  }).length;

  /// New leads per day for the last [days] days, oldest first.
  List<int> dailyLeads(int days) {
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (var i = days - 1; i >= 0; i--)
        leads.where((l) {
          final d = _leadDate(l);
          return d != null && sameDay(d, today.subtract(Duration(days: i)));
        }).length,
    ];
  }

  static final _dump = RegExp(
    r'dump|junk|invalid|wrong|not interested|lost|fake|spam',
    caseSensitive: false,
  );

  ConversionStats conversion(Period p) {
    final el = leadsIn(p);
    final visitKeys = <String, int>{};
    final bookedKeys = <String>{};
    final future = <String>{};
    for (final v in visits) {
      final keys = [
        _s(v['lead_id']),
        _s(v['customer_phone']),
      ].where((k) => k.isNotEmpty && k != '0');
      final bid = _s(v['booking_id']);
      final booked = bid.isNotEmpty && bid != '0';
      for (final k in keys) {
        visitKeys[k] = (visitKeys[k] ?? 0) + 1;
        if (booked) bookedKeys.add(k);
      }
      final at = parseDate(v['visit_date']);
      if (at != null && at.isAfter(now)) future.addAll(keys);
    }
    final freshIds = {for (final f in fresh) _s(f['lead_id'])};
    bool has(Set<String> set, Map<String, dynamic> l) =>
        set.contains(_s(l['lead_id'])) || set.contains(_s(l['customer_phone']));
    int visitsOf(Map<String, dynamic> l) {
      final a = visitKeys[_s(l['lead_id'])] ?? 0;
      final b = visitKeys[_s(l['customer_phone'])] ?? 0;
      return a > b ? a : b;
    }

    final done = el.where((l) => visitsOf(l) > 0).toList();
    final sched = done.where((l) => has(future, l)).length;
    final dump = el
        .where((l) => _dump.hasMatch(_s(l['inquiry_status_name'])))
        .length;
    final contacted = el
        .where((l) => !freshIds.contains(_s(l['lead_id'])) || visitsOf(l) > 0)
        .length;
    final revisit = el.where((l) => visitsOf(l) > 1).length;
    final booked = el.where((l) => has(bookedKeys, l)).length;
    return ConversionStats(
      el.length,
      done.length,
      sched,
      booked: booked,
      stages: [
        ('Total leads', el.length),
        ('Dump leads', dump),
        ('Contacted', contacted),
        ('Site visits', done.length),
        ('Revisits', revisit),
        ('Converted', booked),
      ],
    );
  }

  /// Lead count per source for [p], largest first.
  List<(String, int)> sources(Period p) {
    final counts = <String, int>{};
    for (final l in leadsIn(p)) {
      final s = _s(l['source_name']).trim();
      counts[s.isEmpty ? 'Other' : s] =
          (counts[s.isEmpty ? 'Other' : s] ?? 0) + 1;
    }
    return counts.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Follow-ups grouped by calendar day (`yyyy-MM-dd`).
  Map<String, List<CalendarItem>> get calendar {
    final out = <String, List<CalendarItem>>{};
    void add(List<Map<String, dynamic>> rows, bool visit) {
      for (final r in rows) {
        final it = CalendarItem.fromRow(r, visit: visit);
        if (it.at.millisecondsSinceEpoch == 0) continue;
        out.putIfAbsent(dayKey(it.at), () => []).add(it);
      }
    }

    add(leadFollowups, false);
    add(visitFollowups, true);
    for (final b in bookings) {
      final it = CalendarItem.fromBooking(b);
      if (it.at.millisecondsSinceEpoch == 0) continue;
      out.putIfAbsent(dayKey(it.at), () => []).add(it);
    }
    for (final v in out.values) {
      v.sort((a, b) => a.at.compareTo(b.at));
    }
    return out;
  }

  List<ActivityEntry> get activity {
    final out = <ActivityEntry>[];
    for (final l in leads) {
      final d = _leadDate(l);
      if (d == null) continue;
      final src = _s(l['source_name']);
      out.add(
        ActivityEntry(
          d,
          _s(l['customer_name']),
          src.isEmpty ? 'New enquiry received' : 'Enquiry received via $src',
          'New Lead',
          'lead',
        ),
      );
    }
    for (final r in leadFollowups) {
      final d = parseDate(r['followup_date']);
      if (d == null) continue;
      out.add(
        ActivityEntry(
          d,
          _s(r['customer_name']),
          'Follow-up • ${_s(r['inquiry_status_name'])}',
          'Follow-up',
          'followup',
        ),
      );
    }
    for (final v in visits) {
      final d = parseDate(v['visit_date']);
      if (d == null) continue;
      final future = d.isAfter(now);
      out.add(
        ActivityEntry(
          future ? now : d,
          _s(v['customer_name']),
          future
              ? 'Site visit scheduled for ${DateFormat('d MMM, hh:mm a').format(d)}'
              : 'Site visit • ${_s(v['project_name'])}',
          'Site Visit',
          'visit',
        ),
      );
    }
    out.removeWhere((e) => e.at.isAfter(now));
    out.sort((a, b) => b.at.compareTo(a.at));
    return out.take(6).toList();
  }
}

String dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
