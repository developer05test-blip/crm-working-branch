import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../associates/choice_picker.dart';
import '../common/modules_repository.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _day(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy').format(d);
}

String _time(Object? v) {
  final raw = _s(v);
  final d = DateTime.tryParse(raw);
  return d == null ? raw : DateFormat('hh:mm a').format(d);
}

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  int _reload = 0;
  String _status = ''; // '' all, '1' present, '2' absent
  DateTimeRange? _range;
  late Future<Map<String, dynamic>> _today = _fetchToday();

  Future<Map<String, dynamic>> _fetchToday([String? forUser]) => ref
      .read(hrRepositoryProvider)
      .today(forUser ?? ref.read(sessionProvider)!.userId);

  void _refresh() => setState(() {
    _reload++;
    _today = _fetchToday();
  });

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: _range,
    );
    if (r != null) {
      setState(() {
        _range = r;
        _reload++;
      });
    }
  }

  Future<void> _punch({String? forUserId, String? forName}) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PunchSheet(forUserId: forUserId, forName: forName),
    );
    if (done == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(hrRepositoryProvider);
    final f = DateFormat('yyyy-MM-dd');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Attendance'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: PagedList(
        reloadKey: '$_reload-$_status',
        pageSize: 40,
        searchHint: 'Search',
        header: Column(
          children: [
            FutureBuilder<Map<String, dynamic>>(
              future: _today,
              builder: (context, snap) {
                final d = snap.data ?? {};
                final hasIn = _s(d['in_time']).isNotEmpty;
                final hasOut = _s(d['out_time']).isNotEmpty;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: Brand.heroGradient,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat(
                                  'EEEE, dd MMM',
                                ).format(DateTime.now()),
                                style: const TextStyle(color: Colors.white70),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                hasOut
                                    ? 'Done for today'
                                    : hasIn
                                    ? 'Punched in ${_time(d['in_time'])}'
                                    : 'Not punched in',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (hasOut)
                                Text(
                                  'Out ${_time(d['out_time'])}',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                            ],
                          ),
                        ),
                        if (!hasOut)
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Brand.violet,
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed:
                                snap.connectionState == ConnectionState.done
                                ? _punch
                                : null,
                            child: Text(hasIn ? 'Punch out' : 'Punch in'),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  for (final s in const [
                    ('', 'All'),
                    ('1', 'Present'),
                    ('2', 'Absent'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(s.$2),
                        selected: _status == s.$1,
                        showCheckmark: false,
                        selectedColor: Brand.violet,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _status == s.$1 ? Colors.white : Brand.ink,
                        ),
                        onSelected: (_) => setState(() => _status = s.$1),
                      ),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.date_range_rounded, size: 18),
                    label: Text(
                      _range == null
                          ? 'Date range'
                          : '${DateFormat('dd MMM').format(_range!.start)} - ${DateFormat('dd MMM').format(_range!.end)}',
                    ),
                    onPressed: _pickRange,
                  ),
                  if (_range != null)
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _range = null;
                        _reload++;
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
          ],
        ),
        loader: (start, search) => repo.attendance(
          offset: start - 1,
          statusId: _status,
          fromDate: _range == null ? '' : f.format(_range!.start),
          toDate: _range == null ? '' : f.format(_range!.end),
        ),
        itemBuilder: (context, r, reload) {
          final absent = _s(r['attendance_status']) == 'Absent';
          final color = absent ? Brand.rose : Brand.teal;
          return SoftCard(
            // An absent team member can be punched in from here, as in the RN list.
            onTap: absent && _s(r['attendance_for_userid']).isNotEmpty
                ? () => _punch(
                    forUserId: _s(r['attendance_for_userid']),
                    forName: _s(r['PersonName']),
                  )
                : null,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    absent ? 'A' : 'P',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _s(r['PersonName']).isEmpty
                            ? _day(r['attendance_date'])
                            : _s(r['PersonName']),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Brand.ink,
                        ),
                      ),
                      Text(
                        _day(r['attendance_date']),
                        style: TextStyle(
                          fontSize: 11,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                      if (_s(r['project_name']).isNotEmpty)
                        Text(
                          _s(r['project_name']),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      if (_s(r['in_time']).isNotEmpty ||
                          _s(r['out_time']).isNotEmpty)
                        Text(
                          'IN ${_s(r['in_time'])}   OUT ${_s(r['out_time'])}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (_s(r['in_address']).isNotEmpty)
                        Text(
                          _s(r['in_address']),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Brand.ink.withValues(alpha: 0.5),
                          ),
                        ),
                    ],
                  ),
                ),
                if (absent)
                  StatusChip(
                    'Tap to punch',
                    bg: Brand.rose.withValues(alpha: 0.12),
                    fg: Brand.rose,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Punch in / out for yourself or, when opened from an absent row, for [forUserId].
class PunchSheet extends ConsumerStatefulWidget {
  const PunchSheet({super.key, this.forUserId, this.forName});

  final String? forUserId;
  final String? forName;

  @override
  ConsumerState<PunchSheet> createState() => _PunchSheetState();
}

class _PunchSheetState extends ConsumerState<PunchSheet> {
  List<Choice> _projects = [];
  Choice? _project;
  Map<String, dynamic> _today = {};
  bool _loading = true;
  bool _saving = false;

  String get _target => widget.forUserId ?? ref.read(sessionProvider)!.userId;
  bool get _isOut =>
      _s(_today['in_time']).isNotEmpty && _s(_today['out_time']).isEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(hrRepositoryProvider);
    try {
      _projects = (await repo.projects())
          .map((o) => Choice(o.id, o.name))
          .toList();
    } catch (_) {}
    try {
      _today = await repo.today(_target);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  /// Messages go in a dialog: a snackbar would be drawn under this bottom sheet and never seen.
  Future<void> _say(String msg) {
    if (msg.isEmpty || !mounted) return Future.value();
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('OK'.tr)),
        ],
      ),
    );
  }

  Future<Position?> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) {
        await _say('Turn on your location settings in SellXpert'.tr);
        await Geolocator.openLocationSettings();
      }
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied)
      perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      if (mounted) {
        _say('Location permission is required to punch attendance'.tr);
        if (perm == LocationPermission.deniedForever)
          await Geolocator.openAppSettings();
      }
      return null;
    }
    return Geolocator.getCurrentPosition();
  }

  Future<void> _save() async {
    if (_project == null) return _say('Please select project'.tr);
    setState(() => _saving = true);
    try {
      final pos = await _position();
      if (pos == null) return;
      final repo = ref.read(hrRepositoryProvider);
      final ApiResult res = _isOut
          ? await repo.punchOut(
              forUserId: _target,
              attendanceId: _s(_today['attendance_id']),
              inTime: _s(_today['in_time']),
              projectId: _project!.id,
              latitude: pos.latitude,
              longitude: pos.longitude,
            )
          : await repo.punchIn(
              forUserId: _target,
              projectId: _project!.id,
              latitude: pos.latitude,
              longitude: pos.longitude,
            );
      if (!mounted) return;
      await _say(
        res.message.isEmpty
            ? (res.ok ? 'Attendance saved' : 'Failed')
            : res.message,
      );
      if (res.ok) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _say('Could not save attendance'.tr);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      MediaQuery.of(context).viewInsets.bottom + 20,
    ),
    child: _loading
        ? const SizedBox(
            height: 180,
            child: Center(child: CircularProgressIndicator()),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isOut ? 'Punch out attendance' : 'Punch in attendance',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Brand.ink,
                ),
              ),
              if (widget.forName != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('For ${widget.forName}'),
                ),
              const SizedBox(height: 16),
              ChoiceField(
                label: 'Project'.tr,
                required: true,
                value: _project?.name,
                items: _projects,
                onSelected: (c) => setState(() => _project = c),
              ),
              Text(
                'Your current location is recorded with the punch.'.tr,
                style: TextStyle(fontSize: 12.5),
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
                    : Text(_isOut ? 'Punch out' : 'Punch in'),
              ),
            ],
          ),
  );
}
