import 'package:flutter/material.dart';
import '../../core/last_page.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _date(Object? v, [String pattern = 'dd MMM yyyy']) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? '' : DateFormat(pattern).format(d);
}

/// Follow-up card: avatar + status, then a colour-coded "next follow-up" chip (overdue / today /
/// upcoming) as the focus, and compact history / add / call actions.
class FollowupCard extends StatelessWidget {
  const FollowupCard({
    super.key,
    required this.row,
    required this.visit,
    required this.onChanged,
  });

  final Map<String, dynamic> row;
  final bool visit;
  final VoidCallback onChanged;

  String get _id => _s(visit ? row['visit_id'] : row['lead_id']);
  String get _phone => _s(row['dial_phone'] ?? row['customer_phone']);
  bool get _closed {
    final code = _s(row['inquiry_status_code']);
    return code == 'LEAD_CLOSED' || code == 'VISIT_CLOSED';
  }

  Map<String, dynamic> get _args => {
    'refNo': _id,
    'type': visit ? 2 : 1,
    'statusName': row['inquiry_status_name'],
    'project': row['project_name'],
    'customer': row['customer_name'],
  };

  /// Urgency of the next follow-up: overdue = red, today = amber, later = blue.
  ({String label, Color color, IconData icon})? _next() {
    final at = DateTime.tryParse(_s(row['next_followup_schedule_at']));
    if (at == null) return null;
    final now = DateTime.now();
    final sameDay =
        at.year == now.year && at.month == now.month && at.day == now.day;
    if (at.isBefore(now) && !sameDay) {
      final days = now.difference(at).inDays;
      return (
        label:
            'Overdue ${days <= 0 ? '' : '${days}d · '}${DateFormat('dd MMM, hh:mm a').format(at)}',
        color: Brand.rose,
        icon: Icons.warning_amber_rounded,
      );
    }
    if (sameDay) {
      return (
        label: 'Today · ${DateFormat('hh:mm a').format(at)}',
        color: Brand.amber,
        icon: Icons.alarm_rounded,
      );
    }
    return (
      label: 'Next · ${DateFormat('dd MMM, hh:mm a').format(at)}',
      color: Brand.blue,
      icon: Icons.schedule_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = parseHex(row['colorcode']);
    final bar = api ?? Brand.violet;
    final name = _s(row['customer_name']);
    final status = _s(row['inquiry_status_name']);
    final age = _s(row['lead_age']);
    final count = _s(row['total_followup_hostory_count']);
    final registered = _date(row['customer_registration_date'], 'dd MMM yy');
    final last = _date(row['followup_date'], 'dd MMM');
    final assigned = _s(row['lead_assign_by_name']);
    final project = _s(row['project_name']);
    final next = _next();

    Widget small(String text, {Color? color, double size = 11}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color ?? Brand.ink.withValues(alpha: 0.6),
      ),
    );

    final info = [
      if (_phone.isNotEmpty) _phone,
      if (project.isNotEmpty) project,
    ].join(' • ');
    final foot = [
      '#$_id',
      if (assigned.isNotEmpty) 'By $assigned',
      if (age.isNotEmpty) age.toLowerCase(),
    ].join(' • ');
    final dates = [
      if (last.isNotEmpty) 'Last $last',
      if (registered.isNotEmpty) 'Reg $registered',
    ].join(' • ');

    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Brand.ink.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: bar),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    await context.push(
                      '/lead-detail',
                      extra: {'id': _id, 'visit': visit},
                    );
                    onChanged();
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 9, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InitialAvatar(name, size: 32),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          name.toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: Brand.ink,
                                          ),
                                        ),
                                      ),
                                      if (status.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        StatusChip(
                                          status,
                                          bg: api,
                                          fg: parseHex(row['textcolor']),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (info.isNotEmpty)
                                    small(
                                      info,
                                      color: Brand.ink.withValues(alpha: 0.75),
                                    ),
                                ],
                              ),
                            ),
                            CallIconButton(
                              onTap: _phone.isEmpty
                                  ? null
                                  : () => callThenFollowup(
                                      _phone,
                                      _closed ? null : _args,
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            if (next != null)
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: next.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        next.icon,
                                        size: 13,
                                        color: next.color,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          next.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: next.color,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (dates.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Expanded(child: small(dates)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(child: small(foot, color: Brand.blue)),
                            if (!_closed) ...[
                              _Pill(
                                icon: Icons.history_rounded,
                                label: count.isEmpty ? '0' : count,
                                color: Brand.amber,
                                onTap: () => context.push(
                                  '/followup-history',
                                  extra: {
                                    'refNo': _id,
                                    'type': visit ? 2 : 1,
                                    'name': name,
                                  },
                                ),
                              ),
                              const SizedBox(width: 6),
                              _Pill(
                                icon: Icons.add_rounded,
                                label: 'Follow-up'.tr,
                                color: Brand.violet,
                                filled: true,
                                onTap: () async {
                                  await openAddFollowup(context, _args);
                                  onChanged();
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: filled ? Colors.white : color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: filled ? Colors.white : color,
            ),
          ),
        ],
      ),
    ),
  );
}
