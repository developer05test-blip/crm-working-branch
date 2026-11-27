import '../../core/crop_image.dart';
import 'package:flutter/material.dart';
import '../../core/last_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../ui/selfie_viewer.dart';
import 'package:intl/intl.dart';

import '../../core/repositories.dart';
import '../../ui/detail_kit.dart';
import '../../ui/dialogs.dart';
import '../../ui/paged_list.dart';
import '../../ui/sheet_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../common/list_filter.dart';
import 'lead_card.dart';
import 'lead_module_screen.dart' show leadReloadProvider;
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _dt(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy, hh:mm a').format(d);
}

/// Full lead / visit detail with the same actions as the RN "more details" popup.
class LeadDetailScreen extends ConsumerStatefulWidget {
  const LeadDetailScreen({
    super.key,
    required this.id,
    required this.visit,
    this.closed = false,
  });

  final String id;
  final bool visit;
  final bool closed;

  @override
  ConsumerState<LeadDetailScreen> createState() => _LeadDetailScreenState();
}

class _LeadDetailScreenState extends ConsumerState<LeadDetailScreen> {
  late Future<Map<String, dynamic>> _future = _fetch();
  Future<List<Map<String, dynamic>>>? _visits;
  bool _changed = false;
  Map<String, dynamic> _detail = {};

  Future<Map<String, dynamic>> _fetch() async {
    final api = ref.read(leadApiProvider);
    final d = await api.detail(widget.id, visit: widget.visit);
    _detail = d;
    if (!widget.visit) {
      _visits = api.list(visit: true, leadId: widget.id, pageSize: 50);
    }
    return d;
  }

  void _reload() => setState(() {
    _changed = true;
    _future = _fetch();
  });

  @override
  Widget build(BuildContext context) {
    // A follow-up added (e.g. right after a call) refreshes this record.
    ref.listen<int>(leadReloadProvider, (_, _) => _reload());
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(0.5),
            child: Container(color: Brand.fill, height: 0.5),
          ),
          title: Text(
            widget.visit ? 'Visit details' : 'Lead details',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              tooltip: widget.visit ? 'Visit remark' : 'Lead remark',
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: _showRemark,
            ),
          ],
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snap.data ?? {};
            if (snap.hasError || d.isEmpty) {
              return Center(child: Text('Could not load details'.tr));
            }
            return _body(d);
          },
        ),
      ),
    );
  }

  void _showRemark() {
    final d = _detail;
    final items = <(String, String)>[
      if (widget.visit)
        ('Visit remark', _first(d, ['visit_description', 'remark']))
      else
        ('Lead remark', _first(d, ['lead_description', 'remark'])),
      if (widget.visit) ('Lead remark', _first(d, ['lead_description'])),
    ].where((e) => e.$2.isNotEmpty).toList();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: Brand.violet),
            const SizedBox(width: 8),
            Text(widget.visit ? 'Visit remark' : 'Lead remark'),
          ],
        ),
        content: items.isEmpty
            ? Text('No remark added'.tr)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in items) ...[
                    if (items.length > 1)
                      Text(
                        e.$1,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Brand.violet,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(e.$2),
                    ),
                  ],
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'.tr),
          ),
        ],
      ),
    );
  }

  String _first(Map<String, dynamic> d, List<String> keys) {
    for (final k in keys) {
      final v = _s(d[k]);
      if (v.isNotEmpty && v != 'null') return v;
    }
    return '';
  }

  String _daysText(int? days) => days == null
      ? ''
      : days == 0
      ? 'today'
      : '$days day${days == 1 ? '' : 's'} ago';

  String _ageText(Map<String, dynamic> d) {
    final t = _first(d, ['lead_age']);
    return t.isNotEmpty ? t.toLowerCase() : _daysText(leadAgeDays(d));
  }

  /// The server's score when the record has one; otherwise a 0-100 score worked out from
  /// how complete and how engaged the lead is (contact, budget, project, interest, follow-ups).
  String _scoreText(Map<String, dynamic> d) {
    final given = _first(d, ['lead_score', 'lead_scoring', 'score']);
    if (given.isNotEmpty) return given;
    bool has(List<String> k) => _first(d, k).isNotEmpty;
    final fl = d['followup_list'];
    final followups =
        int.tryParse(_first(d, ['total_followup_hostory_count'])) ??
        (fl is List ? fl.length : 0);
    var score = 0;
    if (has(['customer_phone'])) score += 10;
    if (has(['customer_email_id', 'customer_email'])) score += 10;
    if (has(['budget_to_name', 'budget_to'])) score += 20;
    if (has(['project_name', 'projects_ids', 'project_id'])) score += 15;
    if (has(['interested_in_name', 'interested_in'])) score += 10;
    score += (followups > 5 ? 5 : followups) * 7; // up to 35
    score = score.clamp(0, 100);
    final label = score >= 70 ? 'Hot' : (score >= 40 ? 'Warm' : 'Cold');
    return '$score / 100 · $label';
  }

  /// Closed leads only need the essentials, not every column of the record.
  Map<String, dynamic> _closedFields(Map<String, dynamic> d) {
    const keep = [
      'customer_name',
      'customer_phone',
      'customer_whatsapp',
      'customer_email_id',
      'inquiry_status_name',
      'budget_to_name',
      'interested_in_name',
      'lead_description',
      'remark',
      'lead_close_date',
      'close_date',
    ];
    return {
      for (final k in keep)
        if (_s(d[k]).isNotEmpty && _s(d[k]) != 'null') k: d[k],
    };
  }

  /// Keys already shown in the header / summary card, so Details skips them.
  static const _summaryKeys = {
    'customer_name',
    'full_name',
    'customer_phone',
    'inquiry_status_name',
    'lead_age',
    'lead_date',
    'visit_date',
    'created_at',
    'customer_registration_date',
    'lead_created_by_name',
    'created_by_name',
    'customer_created_by',
    'lead_assign_by_name',
    'lead_assign_to_name',
    'visit_assign_by_name',
    'site_leaded_by',
    'project_name',
    'source_name',
    'shared_by',
    'lead_time',
    'customer_whatsapp',
    'customer_email_id',
    'customer_email',
    'profession_name',
    'remark',
    'lead_description',
  };

  /// Web-CRM style sections: customer, contact, source, status, assignment.
  Widget _summary(Map<String, dynamic> d, List<Widget> afterCustomer) {
    String f(List<String> k) => _first(d, k);
    final next = f([
      'next_followup_schedule_at',
      'next_schdule_date',
      'next_followup_date',
    ]);
    final when = f(
      widget.visit
          ? ['visit_date', 'created_at', 'lead_date']
          : ['lead_date', 'created_at', 'customer_registration_date'],
    );
    return Column(
      children: [
        const SizedBox(height: 14),
        InfoSection('Scoring & age', Icons.speed_rounded, [
          ('Lead score', _scoreText(d)),
          ('Lead age', _ageText(d)),
          if (widget.visit)
            (
              'Visit age',
              _first(d, ['visit_age']).isEmpty
                  ? _daysText(visitAgeDays(d))
                  : _first(d, ['visit_age']).toLowerCase(),
            ),
          (
            'Follow-up age',
            _first(d, ['followup_age']).isEmpty
                ? _daysText(followupAgeDays(d))
                : _first(d, ['followup_age']).toLowerCase(),
          ),
        ]),
        ...afterCustomer,
        InfoSection('Contact information', Icons.phone_rounded, [
          ('Email', f(['customer_email_id', 'customer_email'])),
          (
            'Location',
            f([
              'customer_city_name',
              'city_name',
              'location',
              'customer_address',
            ]),
          ),
        ]),
        InfoSection('Lead source', Icons.campaign_rounded, [
          ('Platform', f(['source_name'])),
          ('Project', f(['project_name'])),
          ('Campaign / Form', f(['campaign_name', 'form_name'])),
        ]),
        InfoSection('Status & stage', Icons.layers_rounded, [
          ('Status', f(['inquiry_status_name'])),
          ('Next follow-up', next.isEmpty ? '' : _dt(next)),
          ('Remark', f(['remark', 'lead_description'])),
        ]),
        InfoSection('Assignment details', Icons.assignment_ind_rounded, [
          (
            widget.visit ? 'Visited by' : 'Assigned to',
            f(
              widget.visit
                  ? [
                      'site_leaded_by',
                      'visit_assign_by_name',
                      'lead_assign_by_name',
                    ]
                  : ['lead_assign_by_name', 'lead_assign_to_name'],
            ),
          ),
          if (widget.visit)
            ('Assigned to', f(['visit_assign_by_name', 'lead_assign_by_name'])),
          ('Shared by', f(['shared_by'])),
          (
            'Created by',
            f([
              'lead_created_by_name',
              'created_by_name',
              'customer_created_by',
            ]),
          ),
        ]),
      ],
    );
  }

  Future<void> _addSelfie() async {
    final source = await showImageSourceSheet(context);
    if (source == null) return;
    final file = await ImagePicker().pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 600,
      maxHeight: 600,
    );
    if (file == null || !mounted) return;
    final selfiePath = await cropPickedImage(
      file.path,
      square: true,
      title: 'Crop selfie'.tr,
    );
    if (selfiePath == null || !mounted) return;
    final ok = await ref
        .read(leadApiProvider)
        .addVisitSelfie(widget.id, selfiePath)
        .catchError((_) => false);
    if (!mounted) return;
    toast(context, ok ? 'Selfie added' : 'Could not upload selfie');
    if (ok)
      setState(
        () => _selfies0 = ref.read(leadApiProvider).visitSelfies(widget.id),
      );
  }

  late Future<List<Map<String, dynamic>>> _selfies0 = ref
      .read(leadApiProvider)
      .visitSelfies(widget.id)
      .catchError((_) => <Map<String, dynamic>>[]);

  Widget _selfies() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Selfie'.tr,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Brand.ink,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _addSelfie,
                icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                label: Text('Add selfie'.tr),
              ),
            ],
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _selfies0,
            builder: (context, snap) {
              final rows = snap.data ?? [];
              if (rows.isEmpty) return const SizedBox.shrink();
              return SizedBox(
                height: 120,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: GestureDetector(
                          onTap: () =>
                              showSelfieViewer(context, _s(r['file_url'])),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              _s(r['file_url']),
                              width: 90,
                              height: 120,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                width: 90,
                                color: Brand.fill,
                                child: const Icon(Icons.broken_image_rounded),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    ),
  );

  Widget _body(Map<String, dynamic> d) {
    final name = _s(d['customer_name'] ?? d['full_name']);
    final phone = _s(d['customer_phone']);
    final status = _s(d['inquiry_status_name']);
    final editable = widget.visit
        ? _s(d['booking_id']).isEmpty || _s(d['booking_id']) == '0'
        : _s(d['visit_id']).isEmpty || _s(d['visit_id']) == '0';
    final followups = d['followup_list'];
    final ctx = <String, dynamic>{
      'refNo': widget.id,
      'type': widget.visit ? 2 : 1,
      'statusName': status,
      'project': d['project_name'],
      'customer': name,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DetailHero(
          name: name,
          lines: [
            [
              '#${widget.id}',
              _first(d, ['project_name']),
              _dt(_first(d, ['lead_date', 'visit_date', 'created_at'])),
            ].where((e) => e.isNotEmpty && e != '#').join('  ·  '),
          ],
          chips: [
            if (status.isNotEmpty)
              StatusChip(
                status,
                bg: parseHex(d['colorcode']),
                fg: parseHex(d['textcolor']),
              ),
            metaChip(
              widget.visit ? 'Visit' : 'Lead',
              icon: Icons.account_tree_rounded,
            ),
            if (_first(d, ['budget_to_name', 'budget_name']).isNotEmpty)
              metaChip(
                _first(d, ['budget_to_name', 'budget_name']),
                icon: Icons.currency_rupee_rounded,
              ),
          ],
        ),
        PhoneBar(phone, onCall: () => callThenFollowup(phone, ctx)),
        const SizedBox(height: 8), //JJ20261111
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: IconActionBar([
            IconAction(
              Icons.edit_note_rounded,
              'Follow Up',
              Brand.violet,
              () async {
                await openAddFollowup(context, ctx);
                _reload();
              },
            ),
            IconAction(
              Icons.history_rounded,
              'Timeline',
              Brand.amber,
              () => context.push(
                '/followup-history',
                extra: {
                  'refNo': widget.id,
                  'type': widget.visit ? 2 : 1,
                  'name': name,
                },
              ),
            ),
            if (!widget.closed && editable)
              IconAction(Icons.edit_rounded, 'Edit', Brand.blue, () async {
                final saved = await context.push<bool>(
                  '/lead-form',
                  extra: {'visit': widget.visit, 'id': widget.id},
                );
                if (saved == true) _reload();
              }),
            if (!widget.closed)
              IconAction(
                Icons.person_pin_rounded,
                'Assign',
                Brand.teal,
                () async {
                  final done = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Brand.card,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    builder: (_) =>
                        AssignSheet(ids: widget.id, visit: widget.visit),
                  );
                  if (done == true) _reload();
                },
              ),
            if (!widget.closed && !widget.visit && editable)
              IconAction(
                Icons.place_rounded,
                'Create site visit',
                Brand.violet,
                () async {
                  final saved = await context.push<bool>(
                    '/lead-form',
                    extra: {
                      'visit': true,
                      'fromLead': widget.id,
                      'name': name,
                      'phone': phone,
                    },
                  );
                  if (saved == true) _reload();
                },
              ),
            if (!widget.closed && widget.visit && editable)
              IconAction(
                Icons.verified_rounded,
                'Create booking',
                Brand.violet,
                () => context.push(
                  '/bookings/form',
                  extra: {'visitId': widget.id},
                ),
              ),
            if (!widget.closed &&
                editable &&
                ref.read(leadApiProvider).canDelete(visit: widget.visit))
              IconAction(
                Icons.delete_outline_rounded,
                'Delete',
                Brand.rose,
                () async {
                  if (!await confirm(
                        context,
                        'Are you sure you want to delete?',
                      ) ||
                      !mounted) {
                    return;
                  }
                  final res = await ref
                      .read(leadApiProvider)
                      .delete(widget.id, visit: widget.visit);
                  if (!mounted) return;
                  toast(
                    context,
                    res.message.isEmpty
                        ? (res.ok ? 'Deleted' : 'Failed')
                        : res.message,
                  );
                  if (res.ok) context.pop(true);
                },
              ),
          ]),
        ),
        const SizedBox(height: 0), //JJ20261111
        _summary(d, [
          if (followups is List && followups.whereType<Map>().isNotEmpty) ...[
            SectionTitle(
              'Follow-up timeline',
              Icons.timeline_rounded,
              trailing: TextButton(
                onPressed: () => context.push(
                  '/followup-history',
                  extra: {
                    'refNo': widget.id,
                    'type': widget.visit ? 2 : 1,
                    'name': name,
                  },
                ),
                // child: const Text('History'.tr), //JJ20261111
                child: Text('View all'.tr), //JJ20261111
              ),
            ),
            FollowupTimeline(followups.whereType<Map>().toList()),
          ],
          const SizedBox(height: 12),
        ]),
        if (widget.visit) _selfies(),
        const SizedBox(height: 4), //JJ20261111
        SoftCard(
          child: DetailFields(
            widget.closed ? _closedFields(d) : d,
            collapsible: true,
            skipKeys: _summaryKeys,
          ),
        ),
        if (!widget.visit && _visits != null) ...[
          const SizedBox(height: 18),
          Text(
            'Site visits'.tr,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Brand.ink,
            ),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _visits,
            builder: (context, snap) {
              final rows = snap.data ?? [];
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (rows.isEmpty) return Text('No site visits yet'.tr);
              return Column(
                children: [
                  for (final v in rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: SoftCard(
                        onTap: () => context.push(
                          '/lead-detail',
                          extra: {'id': _s(v['visit_id']), 'visit': true},
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.place_rounded, color: Brand.violet),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _s(v['project_name']).isEmpty
                                        ? 'Site visit'
                                        : _s(v['project_name']),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(_dt(v['visit_date'])),
                                ],
                              ),
                            ),
                            if (_s(v['inquiry_status_name']).isNotEmpty)
                              StatusChip(
                                _s(v['inquiry_status_name']),
                                bg: parseHex(v['colorcode']),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 0), //JJ20261111 (24 to 0)
      ],
    );
  }
}
