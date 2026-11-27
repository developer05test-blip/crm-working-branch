import '../../core/api_client.dart' show networkMessage;
import '../../core/crop_image.dart';
import 'package:flutter/material.dart';
import '../../ui/fancy_menu.dart';
import '../../core/last_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/app_log.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/source_logo.dart';
import '../../ui/sheet_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../common/modules_repository.dart';
import '../associates/choice_picker.dart';
import '../../core/l10n.dart';

/// Ids of the leads / visits ticked for a bulk assign (`true` = the visit list).
final leadSelectionProvider = StateProvider.family<Set<String>, bool>(
  (ref, visit) => <String>{},
);

/// Id of a lead / visit row (as used by the assign API).
String leadRowId(Map<String, dynamic> row, bool visit) =>
    _s(visit ? row['visit_id'] : row['lead_id']);

/// False for rows that cannot be (re-)assigned: closed or already visited.
bool leadRowAssignable(Map<String, dynamic> row) {
  final code = _s(row['inquiry_status_code']);
  final name = _s(row['inquiry_status_name']).toLowerCase();
  return !(code == 'LEAD_CLOSED' ||
      code == 'VISIT_CLOSED' ||
      code.toUpperCase().contains('VISITED') ||
      name == 'visited');
}

/// How many times the lead came from its source (the API's source-count field), or null.
/// Looks for a `source` field that also has a count / times / total word in its name
/// (e.g. `source_count`, `lead_source_count`, `SourceCnt`); `source_history` lists count by length.
int? leadSourceCount(Map<String, dynamic> row) {
  int? asInt(Object? v) =>
      v is num ? v.toInt() : int.tryParse('${v ?? ''}'.trim());
  for (final e in row.entries) {
    final k = e.key.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (k.contains('source') &&
        RegExp(r'count|cnt|times|total|repeat').hasMatch(k)) {
      final n = asInt(e.value);
      if (n != null && n > 0) return n;
    }
    if (k.contains('source') && k.contains('history') && e.value is List) {
      final n = (e.value as List).length;
      if (n > 0) return n;
    }
  }
  return null;
}

String _s(Object? v) => v?.toString() ?? '';

bool _loggedKeys = false;

final Map<String, Future<DateTime?>> _nextFuCache = {};

/// Next follow-up of a lead / visit, from its follow-up history (newest entry with a date).
Future<DateTime?> _lazyNextFollowup(WidgetRef ref, String id, int type) =>
    _nextFuCache.putIfAbsent('$type-$id', () async {
      try {
        final rows = await ref.read(leadApiProvider).followupHistory(id, type);
        DateTime? best;
        DateTime? bestCreated;
        for (final r in rows) {
          final next = DateTime.tryParse(
            _s(r['next_followup_schedule_at'] ?? r['next_schdule_date']),
          );
          final created = DateTime.tryParse(
            _s(r['created_at'] ?? r['created_date'] ?? r['followup_date']),
          );
          if (next == null) continue;
          if (best == null ||
              (created != null &&
                  (bestCreated == null || created.isAfter(bestCreated)))) {
            best = next;
            bestCreated = created;
          }
        }
        return best;
      } catch (_) {
        return null;
      }
    });

/// The follow-up key differs between the lists, so fall back to any "next ... follow-up /
/// schedule" key that holds a date.
DateTime? _anyNextFollowup(Map<String, dynamic> row) {
  for (final e in row.entries) {
    // Ignore case, `_` and `-` so `nextfollowup`, `NextFollowUpDate`, `next_follow_up` all match.
    final k = e.key.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (k.contains('next') && (k.contains('follow') || k.contains('sch'))) {
      final d = _parseFu(e.value);
      if (d != null) return d;
    }
  }
  return null;
}

/// Parses the API's follow-up date: ISO, or the common `dd/MM/yyyy`, `dd-MM-yyyy`,
/// `dd MMM yyyy` forms (with or without time, 12 / 24 hour).
DateTime? _parseFu(Object? v) {
  final t = _s(v).trim();
  if (t.isEmpty || t.toLowerCase() == 'null') return null;
  final iso = DateTime.tryParse(t);
  if (iso != null) return iso;
  const patterns = [
    'dd/MM/yyyy hh:mm a',
    'dd/MM/yyyy, hh:mm a',
    'dd/MM/yyyy HH:mm:ss',
    'dd/MM/yyyy HH:mm',
    'dd/MM/yyyy',
    'dd-MM-yyyy hh:mm a',
    'dd-MM-yyyy HH:mm:ss',
    'dd-MM-yyyy HH:mm',
    'dd-MM-yyyy',
    'dd MMM yyyy hh:mm a',
    'dd MMM yyyy, hh:mm a',
    'dd MMM yyyy HH:mm',
    'dd MMM yyyy',
    'MM/dd/yyyy hh:mm:ss a',
    'MM/dd/yyyy HH:mm:ss',
  ];
  for (final p in patterns) {
    try {
      return DateFormat(p).parseStrict(t);
    } catch (_) {}
  }
  return null;
}

String _fmtFu(DateTime d) => DateFormat('dd/MM/yyyy, hh:mm a').format(d);

String _date(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? '' : DateFormat('dd MMM yyyy').format(d);
}

/// One lead / visit / closed-lead row with the same quick actions as the RN card:
/// call, SMS, WhatsApp, follow-up, history and a menu for the rest.
class LeadCard extends ConsumerWidget {
  const LeadCard({
    super.key,
    required this.row,
    required this.visit,
    required this.onChanged,
    this.closed = false,
    this.restricted = false,
    this.allowAssign = true,
  });

  final Map<String, dynamic> row;
  final bool visit;
  final bool closed;

  /// "All visit" rows belong to other associates: no contact details, no details page.
  final bool restricted;

  /// False when the list is filtered by status "All" (it mixes in closed / booked rows).
  final bool allowAssign;
  final VoidCallback onChanged;

  String get _id => _s(visit ? row['visit_id'] : row['lead_id']);

  // Own visits in "All visit" keep full access; only other associates' rows are restricted.
  bool _isMine(String me) => [
    'site_visited_by',
    'visit_assign_to',
    'assign_to_id',
    'AssignToId',
    'lead_assign_to',
    'visit_created_by',
    'created_by',
  ].any((k) => me.isNotEmpty && _s(row[k]) == me);

  String get _phone => _s(row['dial_phone'] ?? row['customer_phone']);

  // The "all" status filter also returns closed rows, which cannot be re-assigned.
  bool get _rowClosed {
    final code = _s(row['inquiry_status_code']);
    // A lead that is already "Visited" cannot be re-assigned either.
    final name = _s(row['inquiry_status_name']).toLowerCase();
    return code == 'LEAD_CLOSED' ||
        code == 'VISIT_CLOSED' ||
        code.toUpperCase().contains('VISITED') ||
        name == 'visited';
  }

  // Editing or deleting is only allowed until the next stage exists, as in RN.
  bool get _editable => visit
      ? _s(row['booking_id']) == '0' || _s(row['booking_id']).isEmpty
      : _s(row['visit_id']) == '0' || _s(row['visit_id']).isEmpty;

  void _toggle(WidgetRef ref) {
    final n = ref.read(leadSelectionProvider(visit).notifier);
    final cur = {...n.state};
    if (!cur.remove(_id)) cur.add(_id);
    n.state = cur;
  }

  Future<void> _addSelfie(BuildContext context, WidgetRef ref) async {
    final source = await showImageSourceSheet(context);
    if (source == null) return;
    final file = await ImagePicker().pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 600,
      maxHeight: 600,
    );
    if (file == null || !context.mounted) return;
    final selfiePath = await cropPickedImage(
      file.path,
      square: true,
      title: 'Crop selfie'.tr,
    );
    if (selfiePath == null || !context.mounted) return;
    final ok = await ref
        .read(leadApiProvider)
        .addVisitSelfie(_id, selfiePath)
        .catchError((_) => false);
    if (!context.mounted) return;
    toast(context, ok ? 'Selfie added' : 'Could not upload selfie');
    if (ok) onChanged();
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirm(context, 'Are you sure you want to delete?') ||
        !context.mounted) {
      return;
    }
    final res = await ref.read(leadApiProvider).delete(_id, visit: visit);
    if (!context.mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Deleted' : 'Failed') : res.message,
    );
    if (res.ok) onChanged();
  }

  Future<void> _assign(BuildContext context, WidgetRef ref) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => AssignSheet(ids: _id, visit: visit),
    );
    if (done == true) onChanged();
  }

  Future<void> _reopen(BuildContext context, WidgetRef ref) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ReopenSheet(row: row),
    );
    if (done == true) onChanged();
  }

  Widget _info(
    IconData icon,
    String? label,
    String value, {
    bool expand = true,
  }) {
    final text = Text.rich(
      TextSpan(
        children: [
          if (label != null)
            TextSpan(
              text: '$label: ',
              style: TextStyle(color: Brand.ink.withValues(alpha: 0.5)),
            ),
          TextSpan(
            text: value,
            style: TextStyle(fontWeight: FontWeight.w600, color: Brand.ink),
          ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5),
    );
    return Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Brand.violet),
        const SizedBox(width: 8),
        expand ? Expanded(child: text) : text,
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restricted =
        this.restricted && !_isMine(ref.read(sessionProvider)?.userId ?? '');
    final phone = restricted ? '' : _phone;
    final selected = ref.watch(leadSelectionProvider(visit));
    final selecting = selected.isNotEmpty;
    final canSelect = !restricted && !closed && allowAssign && !_rowClosed;
    final isSelected = selected.contains(_id);
    final name = _s(row['customer_name']);
    final status = _s(row['inquiry_status_name']);
    final project = _s(row['project_name']);
    final source = _s(row['source_name']);
    final sourceCount = leadSourceCount(row);
    final when = _date(visit ? row['visit_date'] : row['lead_date']);
    final assignedBy = _s(row['lead_assign_by_name']);
    final age = _s(row['lead_age']).toLowerCase();
    final visitedBy = [
      row['site_leaded_by'],
      row['visit_assign_by_name'],
      row['visited_by_name'],
    ].map(_s).firstWhere((v) => v.isNotEmpty && v != 'null', orElse: () => '');
    // API colours can be missing or near-white (invisible), so fall back to a stable accent.
    final api = parseHex(row['colorcode']);
    // ...and near-black ones vanish on the dark card.
    final usable =
        api != null &&
        api.a > 0.5 &&
        api.computeLuminance() < 0.85 &&
        (!Brand.isDark || api.computeLuminance() > 0.08);
    final accent = usable
        ? api
        : Brand.accents[(status.isEmpty ? 0 : status.codeUnitAt(0)) %
              Brand.accents.length];
    final onAccent = usable
        ? (parseHex(row['textcolor']) ??
              (accent.computeLuminance() > 0.6 ? Brand.ink : Colors.white))
        : Colors.white;
    final menu = PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      icon: const Icon(
        Icons.more_vert_rounded,
        size: 18,
        color: Color(0xFF8FA0B3),
      ),
      onSelected: (v) async {
        switch (v) {
          case 'Followup':
            if (!context.mounted) return;
            await openAddFollowup(context, {
              'refNo': _id,
              'type': visit ? 2 : 1,
              'statusName': row['inquiry_status_name'],
              'project': row['project_name'],
              'customer': row['customer_name'],
            });
            onChanged();
          case 'Selfie':
            if (context.mounted) {
              _addSelfie(context, ref);
            }
          case 'detail':
            await context.push(
              '/lead-detail',
              extra: {'id': _id, 'visit': visit, 'closed': closed},
            );
            onChanged();
          case 'edit':
            final saved = await context.push<bool>(
              '/lead-form',
              extra: {'visit': visit, 'id': _id},
            );
            if (saved == true) onChanged();
          case 'delete':
            if (context.mounted) {
              _delete(context, ref);
            }
          case 'assign':
            if (context.mounted) {
              _assign(context, ref);
            }
          case 'visit':
            final saved = await context.push<bool>(
              '/lead-form',
              extra: {
                'visit': true,
                'fromLead': _id,
                'name': name,
                'phone': _s(row['customer_phone']),
              },
            );
            if (saved == true) onChanged();
          case 'booking':
            if (context.mounted) {
              context.push(
                '/bookings/form',
                extra: {'visitId': visit ? _id : null},
              );
            }
          case 'reopen':
            if (context.mounted) {
              _reopen(context, ref);
            }
        }
      },
      itemBuilder: (_) => [
        fancyMenuItem('Followup', 'Add followup'.tr),
        if (!closed && visit && _editable)
          fancyMenuItem('Selfie', 'Add Selfie'.tr),

        if (closed) fancyMenuItem('reopen', 'Back to interested'.tr),

        if (!closed && !visit && _editable)
          fancyMenuItem('visit', 'Create site visit'.tr),

        if (!closed && visit && _editable)
          fancyMenuItem('booking', 'Create booking'.tr),

        if (!closed && _editable) ...[
          fancyMenuItem('edit', 'Edit'.tr),
          if (ref.read(leadApiProvider).canDelete(visit: visit))
            fancyMenuItem('delete', 'Delete'.tr),
        ],
      ],
    );
    final assigned = assignedBy.isNotEmpty;
    // The lead list returns the next follow-up as `next_follow_dt`, so it goes first; the
    // other keys are fallbacks for the visit / follow-up lists. The first one that parses wins.
    final fuDate =
        [
          row['next_follow_dt'],
       
          row['followup_date'],
        ].map(_parseFu).firstWhere((d) => d != null, orElse: () => null) ??
        _anyNextFollowup(row);
    if (!_loggedKeys) {
      _loggedKeys = true;
      AppLog.add(
        'LIST ROW follow-up keys: ${row.entries.where((e) => e.key.toLowerCase().contains('follow') || e.key.toLowerCase().contains('next')).map((e) => '${e.key}=${e.value}').join(' | ')}',
      );
    }
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final muted = Brand.ink.withValues(alpha: 0.55);
    // The lead / visit lists do not return the next follow-up, so it is looked up from the
    // follow-up history (cached) when the row has none.
    Widget followLine(DateTime? date) {
      String? tone;
      if (date != null) {
        final d1 = DateTime(date.year, date.month, date.day);
        tone = d1.isBefore(d0)
            ? 'Overdue'
            : d1 == d0
            ? 'Due today'
            : 'Follow-up';
      }
      final color = tone == 'Overdue'
          ? const Color(0xFFC23B3B)
          : tone == 'Due today'
          ? const Color(0xFFA8600A)
          : const Color(0xFF2167B0);
      return tone != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.event_available_outlined, size: 15, color: color),
                  const SizedBox(width: 6),
                  Text(
                    '$tone · ${_fmtFu(date!)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ],
              ),
            )
          : Row(
              children: [
                Icon(Icons.calendar_today_outlined, size: 14, color: muted),
                const SizedBox(width: 6),
                Text(
                  'No follow-up scheduled'.tr,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            );
    }

    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? Brand.violet : Brand.line,
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Brand.ink.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Brand.card,
          child: InkWell(
            onLongPress: canSelect ? () => _toggle(ref) : null,
            onTap: selecting && canSelect
                ? () => _toggle(ref)
                : restricted
                ? null
                : () async {
                    await context.push(
                      '/lead-detail',
                      extra: {'id': _id, 'visit': visit, 'closed': closed},
                    );
                    onChanged();
                  },
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 3, color: accent),
                ),
                if (assigned)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      height: 19,
                      padding: const EdgeInsets.only(left: 8, right: 10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE3F6F1),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_rounded,
                            size: 11,
                            color: Color(0xFF0E7A64),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Assigned'.tr,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0E7A64),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(15, 11, 8, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isSelected)
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Brand.violet,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                              ),
                            )
                          else
                            InitialAvatar(name, size: 40),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 1.3,
                                      color: Brand.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Wrap(
                                    spacing: 10,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (phone.isNotEmpty)
                                        Text(
                                          phone,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: muted,
                                          ),
                                        ),
                                      if (when.isNotEmpty)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.calendar_today_outlined,
                                              size: 12,
                                              color: muted,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              when,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (!restricted)
                            Padding(
                              padding: EdgeInsets.only(top: assigned ? 16 : 8),
                              child: SizedBox(
                                width: 30,
                                height: 38,
                                child: menu,
                              ),
                            ),
                        ],
                      ),
                      if (status.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 11),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(
                                alpha: usable ? 1 : 0.14,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: usable ? onAccent : accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    status.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: usable ? onAccent : accent,
                                      fontSize: 9.5,
                                      letterSpacing: 0.4,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 11),
                      Container(
                        padding: const EdgeInsets.only(
                          top: 11,
                          right: 6,
                          bottom: 16,
                        ),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: Brand.line)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (project.isNotEmpty) ...[
                              _info(Icons.apartment_rounded, null, project),
                              const SizedBox(height: 9),
                            ],
                            if (visit && visitedBy.isNotEmpty) ...[
                              _info(
                                Icons.directions_walk_rounded,
                                'Visited by',
                                visitedBy,
                              ),
                              const SizedBox(height: 9),
                            ],
                            if (age.isNotEmpty && age != 'null') ...[
                              _info(
                                Icons.hourglass_bottom_rounded,
                                'Lead age',
                                age,
                              ),
                              const SizedBox(height: 9),
                            ],
                            if (assignedBy.isNotEmpty || source.isNotEmpty) ...[
                              Row(
                                children: [
                                  if (assignedBy.isNotEmpty)
                                    Expanded(
                                      child: _info(
                                        Icons.person_outline_rounded,
                                        null,
                                        assignedBy,
                                      ),
                                    ),
                                  if (source.isNotEmpty) ...[
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SourceLogo(source),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              source,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: muted,
                                              ),
                                            ),
                                          ),
                                          if (sourceCount != null)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                left: 4,
                                              ),
                                              child: Text(
                                                '($sourceCount)',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Brand.violet,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 9),
                            ],
                            if (fuDate != null || closed || restricted)
                              followLine(fuDate)
                            else
                              FutureBuilder<DateTime?>(
                                future: _lazyNextFollowup(
                                  ref,
                                  _id,
                                  visit ? 2 : 1,
                                ),
                                builder: (_, snap) => followLine(snap.data),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!restricted && !selecting)
                  Positioned(
                    right: 12,
                    bottom: 10,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: phone.isEmpty
                          ? null
                          : () => callThenFollowup(
                              phone,
                              closed
                                  ? null
                                  : {
                                      'refNo': _id,
                                      'type': visit ? 2 : 1,
                                      'statusName': row['inquiry_status_name'],
                                      'project': row['project_name'],
                                      'customer': row['customer_name'],
                                    },
                            ),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Brand.tint(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Brand.tint(0.25)),
                        ),
                        child: Icon(
                          Icons.call_outlined,
                          size: 18,
                          color: Brand.violet,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Assign a lead or visit to an associate (`api/lead_assign` / `api/visit_assign`).
class AssignSheet extends ConsumerStatefulWidget {
  const AssignSheet({super.key, required this.ids, required this.visit});

  final String ids;
  final bool visit;

  @override
  ConsumerState<AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<AssignSheet> {
  final _remark = TextEditingController();
  List<Choice> _assignees = [];
  Choice? _to;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(leadApiProvider).formLists().then((l) {
      if (mounted) {
        setState(
          () => _assignees = l.assignees
              .map((c) => Choice(c.id, c.name, c.extra))
              .toList(),
        );
      }
    });
  }

  Future<void> _save() async {
    if (_to == null) return toast(context, 'Please select associate.'.tr);
    if (_remark.text.trim().isEmpty)
      return toast(context, 'Please fill remark.'.tr);
    if (_saving) return;
    setState(() => _saving = true);
    final ApiResult res;
    try {
      res = await ref
          .read(leadApiProvider)
          .assign(
            visit: widget.visit,
            ids: widget.ids,
            assignToId: _to!.id,
            remark: _remark.text.trim(),
          )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      if (mounted) toast(context, networkMessage(e));
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Assigned' : 'Failed') : res.message,
    );
    if (res.ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      MediaQuery.of(context).viewInsets.bottom + 20,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.visit
              ? 'Assign visit to associate'
              : 'Assign lead to associate',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Brand.ink,
          ),
        ),
        const SizedBox(height: 16),
        ChoiceField(
          label: 'Associate'.tr,
          value: _to?.name,
          items: _assignees,
          onSelected: (c) => setState(() => _to = c),
        ),
        TextField(
          controller: _remark,
          maxLines: 2,
          decoration: InputDecoration(labelText: 'Remark *'.tr),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Text('Assign'.tr),
        ),
      ],
    ),
  );
}

/// Moves a closed lead back to an open status (`api/lead_backto_interested`).
class ReopenSheet extends ConsumerStatefulWidget {
  const ReopenSheet({super.key, required this.row});

  final Map<String, dynamic> row;

  @override
  ConsumerState<ReopenSheet> createState() => _ReopenSheetState();
}

class _ReopenSheetState extends ConsumerState<ReopenSheet> {
  final _remark = TextEditingController();
  List<Choice> _statuses = [];
  Choice? _status;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(leadApiProvider).formLists().then((l) {
      if (mounted) {
        setState(
          () => _statuses = l.leadStatuses
              .where((s) => s.extra['inquiry_status_code'] != 'LEAD_CLOSED')
              .map((c) => Choice(c.id, c.name, c.extra))
              .toList(),
        );
      }
    });
  }

  Future<void> _save() async {
    if (_status == null) return toast(context, 'Please select status.'.tr);
    if (_saving) return;
    setState(() => _saving = true);
    final ApiResult res;
    try {
      res = await ref
          .read(leadApiProvider)
          .reopen(
            leadId: _s(widget.row['lead_id']),
            statusId: _status!.id,
            remark: _remark.text.trim(),
            project: _s(widget.row['project_name']),
          )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      if (mounted) toast(context, networkMessage(e));
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty
          ? (res.ok ? 'Lead re-opened' : 'Failed')
          : res.message,
    );
    if (res.ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      MediaQuery.of(context).viewInsets.bottom + 20,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Back to interested'.tr,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Brand.ink,
          ),
        ),
        const SizedBox(height: 16),
        ChoiceField(
          label: 'Inquiry status'.tr,
          value: _status?.name,
          items: _statuses,
          onSelected: (c) => setState(() => _status = c),
        ),
        TextField(
          controller: _remark,
          maxLines: 2,
          decoration: InputDecoration(labelText: 'Remark'.tr),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Text('Save'.tr),
        ),
      ],
    ),
  );
}
