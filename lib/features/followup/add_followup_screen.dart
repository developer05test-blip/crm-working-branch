import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart' show SessionExpired, networkMessage;
import '../../core/repositories.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../associates/choice_picker.dart';
import '../common/modules_repository.dart';
import '../leads/lead_module_screen.dart' show leadReloadProvider;
import '../../ui/dialogs.dart';
import '../dashboard/dashboard_screen.dart' show insightsProvider;
import 'followup_calendar.dart';
import 'followup_repository.dart';
import '../../core/l10n.dart';

class AddFollowupArgs {
  AddFollowupArgs.fromMap(Map<String, dynamic> m)
    : refNo = m['refNo'] as String,
      type = m['type'] as int,
      statusName = m['statusName'] as String?,
      project = m['project'] as String?,
      customer = m['customer'] as String?;

  final String refNo;
  final int type;
  final String? statusName;
  final String? project;
  final String? customer;
}

class AddFollowupScreen extends ConsumerStatefulWidget {
  const AddFollowupScreen({super.key, required this.args});

  final AddFollowupArgs args;

  @override
  ConsumerState<AddFollowupScreen> createState() => _AddFollowupScreenState();
}

class _AddFollowupScreenState extends ConsumerState<AddFollowupScreen> {
  final _remark = TextEditingController();
  List<InquiryStatus> _statuses = [];
  // Resolved from the status list once it loads, so the lead's current status is
  // preselected even when the list arrives after the screen opens.
  InquiryStatus? _status;
  // Empty until the user picks it: no pre-filled date.
  DateTime? _next;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadStatuses();
  }

  Future<void> _loadStatuses() async {
    try {
      final list = await ref
          .read(followupRepositoryProvider)
          .statuses(widget.args.type == 2 ? 2 : 1);
      if (!mounted) return;
      setState(() {
        _statuses = list;
        _status = list
            .where((s) => s.name == widget.args.statusName)
            .cast<InquiryStatus?>()
            .firstOrNull;
      });
    } catch (_) {
      if (mounted) _toast('Could not load inquiry statuses');
    }
  }

  bool get _closed =>
      _status?.code == 'LEAD_CLOSED' || _status?.code == 'VISIT_CLOSED';

  Future<void> _pickDate() async {
    final repo = ref.read(followupRepositoryProvider);
    ref.invalidate(insightsProvider); // never show a stale dashboard snapshot
    // Same data as the dashboard calendar (leads + visits, bookings left out).
    final counts = ref
        .read(insightsProvider.future)
        .then(
          (ins) => {
            for (final e in ins.calendar.entries)
              e.key: e.value.where((i) => !i.isBooking).length,
          },
        );
    final date = await pickFollowupDate(
      context,
      counts: counts,
      exactCount: repo.countOn,
      initial: _next,
    );
    if (date == null || !mounted) return;
    // The day-load check is only a hint: on a slow network it must never freeze the page,
    // so each lookup is capped and a failure just skips the warning.
    final cached =
        (await counts
            .timeout(const Duration(seconds: 4))
            .catchError((_) => <String, int>{}))[DateFormat(
          'yyyy-MM-dd',
        ).format(date)] ??
        0;
    final exact = await repo
        .countOn(date)
        .timeout(const Duration(seconds: 5))
        .catchError((_) => 0);
    if (!mounted) return;
    final booked = exact > cached ? exact : cached;
    if (booked >= followupDayLimit) {
      if (!mounted) return;
      final ok = await confirm(
        context,
        '$booked follow-ups are already scheduled on '
        '${DateFormat('dd MMM yyyy').format(date)}. '
        'Do you want to add a follow-up on the same date?',
      );
      if (!ok || !mounted) return;
    }
    final time = await showTimePicker(
      initialEntryMode: TimePickerEntryMode.dialOnly,
      context: context,
      initialTime: TimeOfDay.fromDateTime(_next ?? DateTime.now()),
    );
    if (time == null) return;
    setState(
      () => _next = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _save() async {
    if (_status == null) {
      _toast('Please select inquiry status');
      return;
    }
    if (!_closed && _next == null) {
      _toast('Please select next follow-up date');
      return;
    }
    if (_remark.text.trim().isEmpty) {
      _toast('Please enter remark');
      return;
    }
    if (_saving) return; // ignore double taps while a save is in flight
    // TEMP: Sentry test event - remove after verifying in Sentry dashboard.
    Sentry.captureException(
      Exception('Sentry test: follow-up add'),
      stackTrace: StackTrace.current,
    );
    setState(() => _saving = true);
    String? error;
    try {
      error = await ref
          .read(followupRepositoryProvider)
          .add(
            refNo: widget.args.refNo,
            type: widget.args.type,
            remark: _remark.text.trim(),
            statusId: _status!.id,
            next: _next ?? DateTime.now(),
            project: widget.args.project ?? '',
          )
          // Safety net: never let the loader outlive this, whatever the network does.
          .timeout(const Duration(seconds: 8));
    } on SessionExpired {
      // An unhandled throw from a button callback leaves the page in a broken state.
      error = 'Session expired. Please log in again.';
    } catch (e) {
      error = networkMessage(e);
    } finally {
      // Always stop the loader, success or failure.
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (error != null) {
      _toast(error);
    } else {
      _toast('Follow-up added');
      final router = GoRouter.of(context);
      if (router.canPop()) context.pop(true);
      // Reload the lists only after the page is gone, so a slow network is not hit by the
      // lists' refresh while this page is still closing.
      Future.microtask(() => ref.read(leadReloadProvider.notifier).state++);
    }
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    // Leaving while the save is in flight would drop its result (and the user could save
    // twice), so back is ignored until it finishes.
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Add New Followup'.tr,
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FormHero(
              icon: Icons.event_repeat_rounded,
              title: widget.args.customer ?? 'Add New Followup'.tr,
              subtitle: [
                if ((widget.args.project ?? '').isNotEmpty)
                  widget.args.project!,
                if ((widget.args.statusName ?? '').isNotEmpty)
                  widget.args.statusName!,
                '#${widget.args.refNo}',
              ].join('  •  '),
            ),
            FormSection(
              title: 'Status & schedule'.tr,
              subtitle: 'Update the stage and plan the next call',
              icon: Icons.flag_rounded,
              children: [
                ChoiceField(
                  label: 'Inquiry status'.tr,
                  icon: Icons.flag_rounded,
                  value: _status?.name,
                  items: [for (final s in _statuses) Choice(s.id, s.name)],
                  onSelected: (c) => setState(() {
                    _status = _statuses.firstWhere((s) => s.id == c.id);
                    if (_closed) _next = null;
                  }),
                ),
                const SizedBox(height: 13),
                if (!_closed) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: fieldDecoration(
                        'Next follow-up',
                        icon: Icons.schedule_rounded,
                      ),
                      child: Text(
                        _next == null
                            ? 'Select'
                            : DateFormat('dd/MM/yyyy, hh:mm a').format(_next!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                ],
              ],
            ),
            FormSection(
              title: 'Remark',
              subtitle: 'What was discussed?',
              icon: Icons.edit_note_rounded,
              accent: Brand.teal,
              children: [
                TextField(
                  controller: _remark,
                  maxLines: 4,
                  decoration: fieldDecoration(
                    'Remark',
                    icon: Icons.edit_note_rounded,
                    required: true,
                  ),
                ),
                const SizedBox(height: 13),
              ],
            ),
            const SizedBox(height: 4),
            GradientButton(
              label: 'Save follow-up'.tr,
              icon: Icons.check_rounded,
              busy: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
