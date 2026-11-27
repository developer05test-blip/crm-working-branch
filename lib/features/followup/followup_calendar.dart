import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../ui/theme.dart';
import '../../core/l10n.dart';

/// A follow-up day with this many (or more) already scheduled asks for confirmation.
const followupDayLimit = 1000;

/// Compact month calendar (same look as the dashboard's Appointments calendar) that shows,
/// on each date, how many follow-ups are already scheduled and the daily limit.
/// Returns the picked day, or null when dismissed.
Future<DateTime?> pickFollowupDate(
  BuildContext context, {
  required Future<Map<String, int>> counts,
  required Future<int> Function(DateTime day) exactCount,
  DateTime? initial,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Brand.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _FollowupCalendar(
      counts: counts,
      exactCount: exactCount,
      initial: initial,
    ),
  );
}

class _FollowupCalendar extends StatefulWidget {
  const _FollowupCalendar({
    required this.counts,
    required this.exactCount,
    this.initial,
  });

  final Future<Map<String, int>> counts;
  final Future<int> Function(DateTime day) exactCount;
  final DateTime? initial;

  @override
  State<_FollowupCalendar> createState() => _FollowupCalendarState();
}

class _FollowupCalendarState extends State<_FollowupCalendar> {
  static final _key = DateFormat('yyyy-MM-dd');
  static const _wk = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  final _now = DateTime.now();
  late int _y;
  late int _m;
  late DateTime _sel;
  Map<String, int>? _counts;
  final _exact = <String, int>{}; // per-date counts asked from the server

  Color get _blue => Brand.royal;
  Color get _ice => Brand.isDark ? const Color(0xFF1B2740) : Brand.tint(0.07);

  @override
  void initState() {
    super.initState();
    final i = widget.initial ?? _now;
    _sel = DateTime(i.year, i.month, i.day);
    _y = i.year;
    _m = i.month;
    _refine(_sel);
    widget.counts
        .then((c) {
          if (mounted) setState(() => _counts = c);
        })
        .catchError((_) {
          if (mounted) setState(() => _counts = {});
        });
  }

  void _go(int delta) => setState(() {
    _m += delta;
    if (_m < 1) {
      _m = 12;
      _y--;
    } else if (_m > 12) {
      _m = 1;
      _y++;
    }
  });

  bool _same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _past(DateTime d) =>
      d.isBefore(DateTime(_now.year, _now.month, _now.day));

  int _count(DateTime d) {
    final k = _key.format(d);
    final a = _counts?[k] ?? 0;
    final b = _exact[k] ?? 0;
    return a > b ? a : b;
  }

  /// The month lists are capped, so the chosen date is counted again on the server.
  Future<void> _refine(DateTime d) async {
    final k = _key.format(d);
    final n = await widget.exactCount(d);
    if (mounted) setState(() => _exact[k] = n);
  }

  Widget _navBtn(IconData i, VoidCallback f) => InkWell(
    onTap: f,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: _ice,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(i, color: _blue),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final first = DateTime(_y, _m, 1);
    final lead = first.weekday % 7; // Sunday = 0
    final days = DateTime(_y, _m + 1, 0).day;
    final cells = ((lead + days) / 7).ceil() * 7;
    final selCount = _count(_sel);
    final full = selCount >= followupDayLimit;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _ice,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.event_note_rounded, size: 20, color: _blue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Next follow-up date'.tr,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Brand.ink,
                      ),
                    ),
                    Text(
                      'Number on a date = follow-ups already scheduled '
                      '(max $followupDayLimit)',
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _ice,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded, color: _blue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _navBtn(Icons.chevron_left_rounded, () => _go(-1)),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Brand.card,
                    border: Border.all(color: Brand.line),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    DateFormat('MMMM yyyy').format(first),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _navBtn(Icons.chevron_right_rounded, () => _go(1)),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() {
                  _y = _now.year;
                  _m = _now.month;
                  _sel = DateTime(_now.year, _now.month, _now.day);
                }),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _blue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Today'.tr,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final w in _wk)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Brand.ink.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (_counts == null)
            LinearProgressIndicator(minHeight: 2, color: _blue),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.95,
            children: [
              for (var i = 0; i < cells; i++)
                _cell(DateTime(_y, _m, 1 - lead + i)),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: full ? Brand.rose.withValues(alpha: 0.12) : _ice,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${DateFormat('EEE, d MMM yyyy').format(_sel)}  •  '
              '$selCount of $followupDayLimit follow-ups scheduled'
              '${full ? '  (limit reached)' : ''}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: full ? Brand.rose : Brand.ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _past(_sel)
                  ? null
                  : () => Navigator.pop(context, _sel),
              child: Text('Select date'.tr),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(DateTime d) {
    final n = _count(d);
    final other = d.month != _m;
    final sel = _same(d, _sel);
    final today = _same(d, _now);
    final past = _past(d);
    final full = n >= followupDayLimit;
    final badge = full ? Brand.rose : _blue;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: past
          ? null
          : () {
              setState(() {
                _sel = d;
                _y = d.year;
                _m = d.month;
              });
              _refine(d);
            },
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 42,
          height: 50,
          decoration: BoxDecoration(
            color: sel ? _blue : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: !sel && today ? Border.all(color: _blue, width: 1.5) : null,
            boxShadow: sel
                ? [
                    BoxShadow(
                      color: _blue.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${d.day}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: sel
                      ? Colors.white
                      : (other || past)
                      ? Brand.ink.withValues(alpha: 0.3)
                      : Brand.ink,
                ),
              ),
              const SizedBox(height: 2),
              if (n > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: sel ? Colors.white : badge.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$n',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: sel && !full ? _blue : badge,
                    ),
                  ),
                )
              else
                const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}
