import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/fancy_menu.dart';
import 'booking_approval.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../common/list_filter.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _date(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy').format(d);
}

class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});

  @override
  ConsumerState<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends ConsumerState<BookingsScreen> {
  ListFilter _filter = ListFilter(); // JJ20261023
  var _reloads = 0;
  Map<String, dynamic> _perm = {};

  // The API sends permission flags as true, 1 or "1".
  static bool _flag(Object? v) =>
      v == true || '$v' == '1' || '$v'.toLowerCase() == 'true';

  bool _can(String k) => _perm.isEmpty || _flag(_perm[k]);

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(bookingRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Bookings'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_can('booking_add'))
            HeaderAddButton(
              onTap: () async {
                final added = await context.push<bool>('/bookings/form');
                if (added == true) setState(() => _reloads++);
              },
            ),
        ],
      ),
      body: PagedList(
        reloadKey: '${_filter.signature}#$_reloads',
        searchHint: 'Search customer, unit, project',
        searchTrailing: FilterButton(
          kind: FilterKind.booking,
          filter: _filter,
          onChanged: (f) => setState(() => _filter = f),
        ),
        // The booking API is zero-based: offset = rows already loaded.
        loader: (start, search) async {
          final rows = await repo.list(
            start: start - 1,
            search: search,
            filter: _filter,
          );
          if (repo.permission.isNotEmpty &&
              mounted &&
              repo.permission.toString() != _perm.toString()) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _perm = Map.of(repo.permission));
            });
          }
          return rows;
        },
        itemBuilder: (context, r, reload) {
          final name = _s(r['customer_name']);
          final phone = _s(r['customer_phone']);
          // RN: Pending / Reject show the approval state, otherwise the booking status.
          final approval = _s(r['status']);
          final pending = approval == 'Pending';
          final status = approval == 'Pending' || approval == 'Reject'
              ? approval
              : _s(r['booking_status_name']).isNotEmpty
              ? _s(r['booking_status_name'])
              : approval;
          final canDecide =
              pending &&
              (_perm.isEmpty ||
                  _flag(_perm['aprroval_add']) ||
                  _flag(_perm['approval_add']));
          final approved = approval.isEmpty || approval == 'Approved';
          final typeName = _s(r['project_type_name']).toUpperCase();
          final due = _s(r['due_amount']);
          // RN: Pending / Reject keep the orange text; others use the API colours.
          final chipBg = approved ? parseHex(r['colorcode']) : null;
          final finalAmt = double.tryParse(_s(r['final_amount'])) ?? 0;
          final recvAmt = double.tryParse(_s(r['total_received_amount'])) ?? 0;
          final progress = finalAmt <= 0
              ? 0.0
              : (recvAmt / finalAmt).clamp(0.0, 1.0).toDouble();
          final accent = !approved
              ? const Color(0xFFF39C12)
              : (chipBg != null && chipBg.computeLuminance() < 0.6
                    ? chipBg
                    : Brand.violet);
          Future<void> decide(bool approve) async {
            if (await showBookingApproval(
              context,
              bookingId: _s(r['booking_id']),
              approve: approve,
            )) {
              reload();
            }
          }

          Widget swipeBg(bool approve) => Container(
            alignment: approve ? Alignment.centerLeft : Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(
              color: approve ? Brand.teal : Brand.rose,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  approve ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: Colors.white,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Text(
                  approve ? 'Approve' : 'Reject',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          );

          final card = Container(
            decoration: BoxDecoration(
              color: Brand.card,
              borderRadius: BorderRadius.circular(18),
              border: Border(left: BorderSide(color: accent, width: 5)),
              boxShadow: [
                BoxShadow(
                  color: Brand.ink.withValues(alpha: 0.07),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () async {
                  if (!approved) {
                    return toast(
                      context,
                      canDecide
                          ? 'Swipe right to approve, left to reject'
                          : 'This booking is not approved',
                    );
                  }
                  await context.push(
                    '/bookings/detail',
                    extra: {'id': _s(r['booking_id']), 'name': name},
                  );
                  reload();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              _typeIcon(typeName),
                              color: accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: Brand.ink,
                                  ),
                                ),
                                Text(
                                  '#${_s(r['booking_id'])} · ${_date(r['booking_date'])}'
                                  '${_s(r['associate_name']).isEmpty ? '' : ' · ${_s(r['associate_name'])}'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Brand.ink.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (status.isNotEmpty)
                            StatusChip(
                              status,
                              bg: accent.withValues(alpha: 0.16),
                              fg: accent,
                            ),
                          if (phone.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: CallIconButton(
                                onTap: () =>
                                    launchUrl(Uri(scheme: 'tel', path: phone)),
                              ),
                            ),
                          PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.more_vert_rounded,
                              size: 18,
                              color: Color(0xFF8FA0B3),
                            ),
                            onSelected: (v) async {
                              if (v == 'delete') {
                                if (!await confirm(
                                  context,
                                  'Are you sure you want to delete?',
                                )) {
                                  return;
                                }
                                final res = await repo.deleteBooking(
                                  _s(r['booking_id']),
                                );
                                if (!context.mounted) return;
                                toast(
                                  context,
                                  res.message.isEmpty
                                      ? (res.ok ? 'Deleted' : 'Failed')
                                      : res.message,
                                );
                                if (res.ok) reload();
                              } else if (v == 'edit') {
                                final saved = await context.push<bool>(
                                  '/bookings/form',
                                  extra: {'bookingId': _s(r['booking_id'])},
                                );
                                if (saved == true) reload();
                              }
                            },
                            itemBuilder: (_) => [
                              if (approved) fancyMenuItem('edit', 'Edit'.tr),
                              fancyMenuItem('delete', 'Delete'.tr),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        [
                          _s(r['project_name']),
                          _s(r['unit_detail']),
                        ].where((e) => e.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _lineStyle,
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          backgroundColor: Brand.line,
                          color: const Color(0xFF28B463),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _amount(
                            'Total',
                            _money(r['final_amount']),
                            Brand.blue,
                          ),
                          _amount(
                            'Received',
                            _money(r['total_received_amount']),
                            const Color(0xFF28B463),
                          ),
                          _amount(
                            'Due',
                            due.isEmpty ? '0' : _money(due),
                            const Color(0xFFF39C12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: canDecide
                ? Dismissible(
                    key: ValueKey('bk-${_s(r['booking_id'])}'),
                    background: swipeBg(true),
                    secondaryBackground: swipeBg(false),
                    confirmDismiss: (dir) async {
                      await decide(dir == DismissDirection.startToEnd);
                      return false; // the list reloads itself
                    },
                    child: card,
                  )
                : card,
          );
        },
      ),
    );
  }
}

TextStyle get _lineStyle =>
    TextStyle(fontSize: 12.5, color: Brand.ink.withValues(alpha: 0.75));

Widget _amount(String label, String value, Color color) => Expanded(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '₹ $value',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: Brand.ink.withValues(alpha: 0.55),
        ),
      ),
    ],
  ),
);

/// RN prints amounts as plain numbers (101000, not 101000.0).
String _money(Object? v) {
  final t = _s(v);
  final n = double.tryParse(t);
  if (n == null) return t.isEmpty ? '0' : t;
  return n == n.truncateToDouble() ? n.toInt().toString() : n.toString();
}

IconData _typeIcon(String type) => switch (type) {
  'PLOT' => Icons.landscape_rounded,
  'APARTMENT' => Icons.apartment_rounded,
  'ROWHOUSE' => Icons.home_work_rounded,
  'FARMLAND' => Icons.agriculture_rounded,
  'COMMERCIAL' => Icons.storefront_rounded,
  _ => Icons.person_rounded,
};
