import '../../core/api_client.dart' show networkMessage;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/detail_kit.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../associates/choice_picker.dart';
import '../common/modules_repository.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _date(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy').format(d);
}

class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({super.key, required this.id, required this.name});

  final String id;
  final String name;

  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  late Future<Map<String, dynamic>> _future = _fetch();

  Future<Map<String, dynamic>> _fetch() =>
      ref.read(bookingRepositoryProvider).detail(widget.id).then((d) {
        if (mounted) setState(() {}); // the Edit button depends on the response
        return d;
      });

  Future<void> _addPayment() async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AddPaymentSheet(bookingId: widget.id),
    );
    if (added == true && mounted) {
      setState(() => _future = _fetch());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.name,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (ref.read(bookingRepositoryProvider).detailCanEdit)
            IconButton(
              tooltip: 'Edit'.tr,
              icon: const Icon(Icons.edit_rounded),
              onPressed: () async {
                final saved = await context.push<bool>(
                  '/bookings/form',
                  extra: {'bookingId': widget.id},
                );
                if (saved == true && mounted) {
                  setState(() => _future = _fetch());
                }
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Brand.violet,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_card_rounded),
        label: Text('Add payment'.tr),
        onPressed: _addPayment,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data ?? {};
          if (snap.hasError || d.isEmpty) {
            return Center(child: Text('Could not load booking'.tr));
          }
          final activities = d['payment_Activities'];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              DetailHero(
                name: _s(d['customer_name']).isEmpty
                    ? widget.name
                    : _s(d['customer_name']),
                lines: [
                  [
                    '#${widget.id}',
                    _s(d['project_name']),
                    _date(d['booking_date']),
                  ].where((e) => e.isNotEmpty && e != '#').join('  ·  '),
                ],
                chips: [
                  if (_s(d['booking_status_name']).isNotEmpty)
                    metaChip(
                      _s(d['booking_status_name']),
                      icon: Icons.verified_rounded,
                    ),
                  if (_s(d['unit_detail']).isNotEmpty)
                    metaChip(
                      _s(d['unit_detail']),
                      icon: Icons.pin_drop_rounded,
                    ),
                ],
              ),
              PhoneBar(_s(d['customer_phone'])),
              const SizedBox(height: 14),
              InfoSection('Booking details', Icons.receipt_long_rounded, [
                ('Booking ID', widget.id),
                ('Booking date', _date(d['booking_date'])),
                ('Project', _s(d['project_name'])),
                ('Unit', _s(d['unit_detail'])),
                ('Payment plan', _s(d['payment_plan'])),
              ]),
              InfoSection('Associate', Icons.badge_rounded, [
                ('Name', _s(d['associate_name'])),
                ('Created by', _s(d['created_by_name'])),
              ]),
              SoftCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        _Stat('Final amount', d['final_amount'], Brand.blue),
                        _Stat(
                          'Received',
                          d['total_received_amount'],
                          Brand.teal,
                        ),
                        _Stat('Due', d['due_amount'], Brand.amber),
                      ],
                    ),
                    const Divider(height: 24),
                    DetailFields(d, collapsible: true),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Payment activities'.tr,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Brand.ink,
                ),
              ),
              const SizedBox(height: 8),
              if (activities is! List || activities.isEmpty)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No payments yet'.tr)),
                )
              else
                for (final a in activities.whereType<Map>())
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: SoftCard(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Brand.teal.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.payments_rounded,
                              color: Brand.teal,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '₹ ${_s(a['recieved_amount'])}',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Brand.ink,
                                  ),
                                ),
                                Text(_date(a['transaction_date'])),
                                if (_s(a['due_amount']).isNotEmpty)
                                  Text(
                                    'Due: ${_s(a['due_amount'])}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Brand.ink.withValues(alpha: 0.55),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_s(a['reciept_url']).isNotEmpty)
                            IconButton(
                              tooltip: 'Open receipt'.tr,
                              icon: Icon(
                                Icons.receipt_long_rounded,
                                color: Brand.violet,
                              ),
                              onPressed: () => launchUrl(
                                Uri.parse(_s(a['reciept_url'])),
                                mode: LaunchMode.externalApplication,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);

  final String label;
  final Object? value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          _s(value).isEmpty ? '-' : _s(value),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: Brand.ink.withValues(alpha: 0.55),
          ),
        ),
      ],
    ),
  );
}

class _AddPaymentSheet extends ConsumerStatefulWidget {
  const _AddPaymentSheet({required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<_AddPaymentSheet> createState() => _AddPaymentSheetState();
}

class _AddPaymentSheetState extends ConsumerState<_AddPaymentSheet> {
  final _amount = TextEditingController();
  final _refNo = TextEditingController();
  final _remark = TextEditingController();
  DateTime _date = DateTime.now();
  List<PaymentOption> _modes = [], _types = [], _receipts = [];
  PaymentOption? _mode, _type, _receipt;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    try {
      final r = await ref
          .read(bookingRepositoryProvider)
          .receipt(widget.bookingId);
      _modes = BookingRepository.options(
        r['PaymentMode'],
        'master_id',
        'master_name',
      );
      _types = BookingRepository.options(
        r['PaymentType'],
        'PaymentTypeId',
        'PaymentType',
      );
      _receipts = BookingRepository.options(
        r['ReceiptType'],
        'receiptid',
        'receiptname',
      );
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_amount.text.trim().isEmpty) {
      toast(context, 'Please enter amount'.tr);
      return;
    }
    if (_mode == null) return toast(context, 'Please select payment mode!'.tr);
    if (_type == null) return toast(context, 'Please select payment type!'.tr);
    if (_receipt == null)
      return toast(context, 'Please select Received type!'.tr);
    if (_saving) return;
    setState(() => _saving = true);
    final ApiResult res;
    try {
      res = await ref
        .read(bookingRepositoryProvider)
        .addPayment(
          bookingId: widget.bookingId,
          refNo: _refNo.text.trim(),
          date: _date,
          modeId: _mode!.id,
          typeId: _type!.id,
          receiptTypeId: _receipt!.id,
          amount: _amount.text.trim(),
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
      res.message.isEmpty ? (res.ok ? 'Payment added' : 'Failed') : res.message,
    );
    if (res.ok) Navigator.pop(context, true);
  }

  Widget _drop(
    String label,
    List<PaymentOption> items,
    PaymentOption? value,
    ValueChanged<PaymentOption?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ChoiceField(
      label: label,
      value: value?.name,
      items: [for (final o in items) Choice(o.id, o.name)],
      onSelected: (c) => onChanged(items.firstWhere((o) => o.id == c.id)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: _loading
          ? const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Add payment'.tr,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: 'Amount'.tr),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                        initialEntryMode: DatePickerEntryMode.calendarOnly,
                        context: context,
                        fieldHintText: "dd/mm/yyyy",
                        fieldLabelText: "Enter date (dd/mm/yyyy)",
                        initialDate: _date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: 'On date'.tr),
                      child: Text(DateFormat('dd MMM yyyy').format(_date)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _drop(
                    'Payment mode',
                    _modes,
                    _mode,
                    (v) => setState(() => _mode = v),
                  ),
                  _drop(
                    'Payment type',
                    _types,
                    _type,
                    (v) => setState(() => _type = v),
                  ),
                  _drop(
                    'Received type',
                    _receipts,
                    _receipt,
                    (v) => setState(() => _receipt = v),
                  ),
                  TextField(
                    controller: _refNo,
                    decoration: InputDecoration(
                      labelText: 'Reference number'.tr,
                    ),
                  ),
                  const SizedBox(height: 12),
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
                        : Text('Save payment'.tr),
                  ),
                ],
              ),
            ),
    );
  }
}
