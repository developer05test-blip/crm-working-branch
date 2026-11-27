import '../../core/api_client.dart' show networkMessage;
import 'package:flutter/material.dart';
import '../../core/pdf_opener.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/paged_list.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../associates/choice_picker.dart';
import '../common/modules_repository.dart';
import 'hr_repository.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _day(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy').format(d);
}

class ExpenseScreen extends ConsumerStatefulWidget {
  const ExpenseScreen({super.key});

  @override
  ConsumerState<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends ConsumerState<ExpenseScreen> {
  int _reload = 0;
  DateTimeRange? _range;
  String _total = '';
  bool _canAdd = true;
  bool _canPrint = false;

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

  Future<void> _add() async {
    final saved = await context.push<bool>('/expense/form');
    if (saved == true) setState(() => _reload++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(hrRepositoryProvider);
    // RN sends the list filter dates as MM-DD-YYYY.
    final f = DateFormat('MM-dd-yyyy');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Expense'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [if (_canAdd) HeaderAddButton(onTap: _add)],
      ),
      body: PagedList(
        reloadKey: '$_reload',
        searchHint: 'Search expense',
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              if (_total.isNotEmpty)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: Brand.heroGradient,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Brand.royal.withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total expense',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                              Text(
                                '₹ $_total',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: 10),
              ActionChip(
                avatar: const Icon(Icons.date_range_rounded, size: 18),
                label: Text(
                  _range == null
                      ? 'Dates'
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
        loader: (start, search) async {
          final page = await repo.expenses(
            offset: start - 1,
            search: search,
            fromDate: _range == null ? '' : f.format(_range!.start),
            toDate: _range == null ? '' : f.format(_range!.end),
          );
          if (start == 1 && mounted) {
            setState(() {
              _total = page.total;
              _canAdd = page.canAdd;
              _canPrint = page.canPrint;
            });
          }
          return page.rows;
        },
        itemBuilder: (context, r, reload) {
          final title = _s(r['payto']).isEmpty
              ? 'Expense ${_s(r['expense_id'])}'
              : _s(r['payto']);
          Widget chip(IconData icon, String text) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Brand.ink.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: Brand.ink.withValues(alpha: 0.6)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Brand.ink.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ],
            ),
          );
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              color: Brand.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Brand.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () async {
                    final changed = await context.push<bool>(
                      '/expense/detail',
                      extra: {'id': _s(r['expense_id']), 'canPrint': _canPrint},
                    );
                    if (changed == true) reload();
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Brand.violet.withValues(alpha: 0.10),
                          Brand.card,
                        ],
                        stops: const [0, 0.55],
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Brand.violet,
                                Brand.violet.withValues(alpha: 0.65),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.payments_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: Brand.ink,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  chip(
                                    Icons.event_rounded,
                                    _day(r['expense_date']),
                                  ),
                                  chip(Icons.tag_rounded, _s(r['expense_id'])),
                                  if (_s(r['debit_name']).isNotEmpty)
                                    chip(
                                      Icons.account_balance_rounded,
                                      _s(r['debit_name']),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (_s(r['amount']).isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Brand.teal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '₹ ${_s(r['amount'])}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: Brand.teal,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ExpenseDetailScreen extends ConsumerStatefulWidget {
  const ExpenseDetailScreen({
    super.key,
    required this.id,
    this.canPrint = false,
  });

  final String id;

  /// Print is only offered to users with the print permission (as in RN).
  final bool canPrint;

  @override
  ConsumerState<ExpenseDetailScreen> createState() =>
      _ExpenseDetailScreenState();
}

class _ExpenseDetailScreenState extends ConsumerState<ExpenseDetailScreen> {
  late Future<Map<String, dynamic>> _future = ref
      .read(hrRepositoryProvider)
      .expenseDetail(widget.id);
  bool _changed = false;

  Future<void> _delete() async {
    if (!await confirm(context, 'Are you sure you want to delete?') || !mounted)
      return;
    final res = await ref.read(hrRepositoryProvider).deleteExpense(widget.id);
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Deleted' : 'Failed') : res.message,
    );
    if (res.ok) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Expense details'.tr,
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snap.data ?? {};
            if (snap.hasError || d.isEmpty) {
              return Center(child: Text('Could not load expense'.tr));
            }
            final print = _s(d['printUrl']);
            final rows = <(String, String)>[
              ('Expense no.', _s(d['expense_id'])),
              ('Date', _day(d['expense_date'])),
              ('Pay to', _s(d['payto'])),
              ('Amount', _s(d['amount']).isEmpty ? '' : '₹ ${_s(d['amount'])}'),
              ('Payment mode', _s(d['payment_mode'])),
              ('Debit to', _s(d['debit_name'])),
              ('Project', _s(d['project_name'])),
              ('Bill no.', _s(d['bill_no'])),
              ('Bill date', _day(d['bill_date'])),
              ('Remark', _s(d['remark'])),
            ].where((e) => e.$2.isNotEmpty).toList();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SoftCard(
                  child: Column(
                    children: [
                      for (final r in rows)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 120,
                                child: Text(
                                  r.$1,
                                  style: TextStyle(
                                    color: Brand.ink.withValues(alpha: 0.55),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  r.$2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.edit_rounded),
                      label: Text('Edit'.tr),
                      onPressed: () async {
                        final saved = await context.push<bool>(
                          '/expense/form',
                          extra: {'id': widget.id},
                        );
                        if (saved == true && mounted) {
                          setState(() {
                            _changed = true;
                            _future = ref
                                .read(hrRepositoryProvider)
                                .expenseDetail(widget.id);
                          });
                        }
                      },
                    ),
                    if (print.isNotEmpty && widget.canPrint)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.print_rounded),
                        label: Text('Print'.tr),
                        onPressed: () => openPdf(
                          context,
                          print,
                          name: 'Expense_${widget.id}',
                        ),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Brand.rose,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text('Delete'.tr),
                      onPressed: _delete,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.id});

  final String? id;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _payTo = TextEditingController();
  final _amount = TextEditingController();
  final _billNo = TextEditingController();
  final _remark = TextEditingController();
  DateTime _date = DateTime.now();
  DateTime? _billDate;
  ExpenseFormLists _lists = ExpenseFormLists();
  Choice? _mode;
  Choice? _debit;
  Choice? _project;
  Map<String, dynamic> _balance = {};
  double _editingAmount = 0;
  bool _loading = true;
  bool _saving = false;

  bool get _isEdit => widget.id != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Choice? _match(List<HrOption> list, Object? id, Object? name) {
    for (final o in list) {
      if (_s(id).isNotEmpty && o.id == _s(id)) return Choice(o.id, o.name);
    }
    for (final o in list) {
      if (_s(name).isNotEmpty && o.name == _s(name))
        return Choice(o.id, o.name);
    }
    return null;
  }

  Future<void> _init() async {
    final repo = ref.read(hrRepositoryProvider);
    try {
      _lists = await repo.expenseLists();
    } catch (_) {}
    try {
      _balance = await repo.balance();
    } catch (_) {}
    if (_isEdit) {
      try {
        final d = await repo.expenseDetail(widget.id!);
        _payTo.text = _s(d['payto']);
        _amount.text = _s(d['amount']);
        _editingAmount = double.tryParse(_s(d['amount'])) ?? 0;
        _billNo.text = _s(d['bill_no']);
        _remark.text = _s(d['remark']);
        _date = DateTime.tryParse(_s(d['expense_date'])) ?? _date;
        _billDate = DateTime.tryParse(_s(d['bill_date']));
        _mode = _match(_lists.modes, d['expense_mode'], d['payment_mode']);
        _debit = _match(_lists.debitTo, d['debit_to'], d['debit_name']);
        _project = _match(_lists.projects, d['project_id'], d['project_name']);
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim());
    final balance = double.tryParse(_s(_balance['Bal_Amt'])) ?? 0;
    final showBalance = _s(_balance['View']) == '1';
    if (_isEdit && showBalance && balance + _editingAmount < (amount ?? 0)) {
      return toast(context, 'Amount not greater than Balance'.tr);
    }
    if (!_isEdit && showBalance && balance < (amount ?? 0)) {
      return toast(context, 'Amount not greater than Balance'.tr);
    }
    if (_payTo.text.trim().isEmpty ||
        amount == null ||
        _mode == null ||
        _debit == null) {
      return toast(context, 'Please fill all the mandatory field!'.tr);
    }
    if (_saving) return;
    setState(() => _saving = true);
    final ApiResult res;
    try {
      res = await ref
        .read(hrRepositoryProvider)
        .saveExpense(
          id: widget.id ?? '0',
          date: _date,
          payTo: _payTo.text.trim(),
          amount: _amount.text.trim(),
          modeId: _mode!.id,
          debitToId: _debit!.id,
          projectId: _project?.id ?? '',
          billNo: _billNo.text.trim(),
          billDate: _billDate,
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
      res.message.isEmpty ? (res.ok ? 'Saved' : 'Could not save') : res.message,
    );
    if (res.ok) context.pop(true);
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? type,
    int lines = 1,
    bool required = false,
    IconData? icon,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextField(
      controller: c,
      keyboardType: type,
      maxLines: lines,
      decoration: fieldDecoration(label, icon: icon, required: required),
    ),
  );

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime> set,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final d = await showDatePicker(
          initialEntryMode: DatePickerEntryMode.calendarOnly,
          context: context,
          fieldHintText: "dd/mm/yyyy",
          fieldLabelText: "Enter date (dd/mm/yyyy)",
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime.now().add(const Duration(days: 365)),
        );
        if (d != null) set(d);
      },
      child: InputDecorator(
        decoration: fieldDecoration(label, icon: Icons.event_rounded),
        child: Text(
          value == null
              ? 'Select date'
              : DateFormat('dd/MM/yyyy').format(value),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final showBalance = _s(_balance['View']) == '1';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? 'Edit Expense' : 'Add Expense',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (showBalance)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 13),
                    child: StatusChip(
                      'Balance: ${_s(_balance['Bal_Amt'])}',
                      bg: Brand.teal.withValues(alpha: 0.15),
                      fg: Brand.teal,
                    ),
                  ),
                FormSection(
                  title: 'Expense'.tr,
                  subtitle: 'Who, how much and when'.tr,
                  icon: Icons.receipt_long_rounded,
                  children: [
                    _dateField(
                      'Expense date *',
                      _date,
                      (d) => setState(() => _date = d),
                    ),
                    _field(
                      _payTo,
                      'Pay to',
                      required: true,
                      icon: Icons.person_rounded,
                    ),
                    _field(
                      _amount,
                      'Amount',
                      type: TextInputType.number,
                      required: true,
                      icon: Icons.currency_rupee_rounded,
                    ),
                    ChoiceField(
                      label: 'Mode'.tr,
                      icon: Icons.account_balance_wallet_rounded,
                      required: true,
                      value: _mode?.name,
                      items: [
                        for (final o in _lists.modes) Choice(o.id, o.name),
                      ],
                      onSelected: (c) => setState(() => _mode = c),
                    ),
                    ChoiceField(
                      label: 'Debit to'.tr,
                      icon: Icons.south_west_rounded,
                      required: true,
                      value: _debit?.name,
                      items: [
                        for (final o in _lists.debitTo) Choice(o.id, o.name),
                      ],
                      onSelected: (c) => setState(() => _debit = c),
                    ),
                    ChoiceField(
                      label: 'Project'.tr,
                      icon: Icons.apartment_rounded,
                      value: _project?.name,
                      items: [
                        for (final o in _lists.projects) Choice(o.id, o.name),
                      ],
                      onSelected: (c) => setState(() => _project = c),
                    ),
                  ],
                ),
                FormSection(
                  title: 'Bill details'.tr,
                  icon: Icons.description_rounded,
                  accent: Brand.amber,
                  children: [
                    _field(_billNo, 'Bill no.', icon: Icons.tag_rounded),
                    _dateField(
                      'Bill date',
                      _billDate,
                      (d) => setState(() => _billDate = d),
                    ),
                    _field(
                      _remark,
                      'Remark',
                      lines: 3,
                      icon: Icons.notes_rounded,
                    ),
                  ],
                ),
                GradientButton(
                  label: 'Save expense'.tr,
                  icon: Icons.check_rounded,
                  busy: _saving,
                  onPressed: _save,
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
