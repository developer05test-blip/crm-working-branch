import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

/// Approve / reject a pending booking, as the RN swipe actions do
/// (`getBooking_Approval_Detail` then `Booking/Decision`). Returns true when saved.
Future<bool> showBookingApproval(
  BuildContext context, {
  required String bookingId,
  required bool approve,
}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Brand.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _ApprovalSheet(bookingId: bookingId, approve: approve),
  );
  return done == true;
}

class _ApprovalSheet extends ConsumerStatefulWidget {
  const _ApprovalSheet({required this.bookingId, required this.approve});

  final String bookingId;
  final bool approve;

  @override
  ConsumerState<_ApprovalSheet> createState() => _ApprovalSheetState();
}

class _ApprovalSheetState extends ConsumerState<_ApprovalSheet> {
  final _percent = TextEditingController();
  final _days = TextEditingController();
  final _remark = TextEditingController();
  Map<String, dynamic>? _detail;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref
        .read(bookingRepositoryProvider)
        .approvalDetail(widget.bookingId)
        .then((d) {
          if (!mounted) return;
          setState(() {
            _detail = d;
            _failed = d.isEmpty;
            _percent.text = _s(d['Amount_Received_Percentage']);
            _days.text = _s(d['Amount_Received_within_Days']);
          });
        })
        .catchError((_) {
          if (mounted) setState(() => _failed = true);
        });
  }

  Future<void> _submit() async {
    final d = _detail!;
    if (!widget.approve && _remark.text.trim().isEmpty) {
      return toast(context, 'Please enter remark!'.tr);
    }
    if (widget.approve) {
      if (_s(d['Amount_Received_Percentage']).isNotEmpty &&
          _percent.text.trim().isEmpty) {
        return toast(context, 'Please enter Amount persentage!'.tr);
      }
      if (_s(d['Amount_Received_within_Days']).isNotEmpty &&
          _days.text.trim().isEmpty) {
        return toast(context, 'Please enter days!'.tr);
      }
    }
    final date = DateTime.tryParse(_s(d['booking_date'])) ?? DateTime.now();
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(bookingRepositoryProvider)
          .decide(
            bookingId: _s(d['booking_id']).isEmpty
                ? widget.bookingId
                : _s(d['booking_id']),
            approve: widget.approve,
            date: DateFormat('yyyy-MM-dd').format(date),
            percentage: _percent.text.trim(),
            days: _days.text.trim(),
            remark: _remark.text.trim(),
          );
      if (!mounted) return;
      toast(
        context,
        res.ok
            ? (widget.approve
                  ? 'Booking approved successfully!'
                  : 'Booking rejected successfully!')
            : (res.message.isEmpty ? 'Could not save' : res.message),
      );
      if (res.ok) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) toast(context, 'Could not save. Check your connection.'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    final color = widget.approve ? Brand.teal : Brand.rose;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Brand.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.approve ? 'Approve booking' : 'Reject booking',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          if (d != null && _s(d['customer_name']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                _s(d['customer_name']).toUpperCase(),
                style: TextStyle(color: Brand.ink.withValues(alpha: 0.6)),
              ),
            ),
          const SizedBox(height: 14),
          if (_failed)
            Padding(
              padding: EdgeInsets.all(24),
              child: Text('Could not load booking details.'.tr),
            )
          else if (d == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )
          else ...[
            if (widget.approve &&
                _s(d['Amount_Received_Percentage']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _percent,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: fieldDecoration(
                    'Amount received percentage [%]',
                    icon: Icons.percent_rounded,
                  ),
                ),
              ),
            if (widget.approve &&
                _s(d['Amount_Received_within_Days']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _days,
                  keyboardType: TextInputType.number,
                  decoration: fieldDecoration(
                    'Amount received within days',
                    icon: Icons.timer_rounded,
                  ),
                ),
              ),
            TextField(
              controller: _remark,
              maxLines: 3,
              decoration: fieldDecoration(
                widget.approve ? 'Remark' : 'Remark *',
                icon: Icons.notes_rounded,
              ),
            ),
            const SizedBox(height: 16),
            GradientButton(
              label: widget.approve ? 'Approve' : 'Reject',
              icon: widget.approve ? Icons.check_rounded : Icons.close_rounded,
              busy: _busy,
              onPressed: _submit,
            ),
          ],
        ],
      ),
    );
  }
}
