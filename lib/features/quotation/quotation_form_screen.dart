import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../associates/choice_picker.dart';
import '../bookings/booking_form_screen.dart';
import '../common/modules_repository.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

double _n(Object? v) => double.tryParse(_s(v)) ?? 0;

String _money(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

List<Choice> _choices(Object? raw, String idKey, String nameKey) => raw is List
    ? raw
          .whereType<Map>()
          .map(
            (e) => Choice(
              _s(e[idKey]),
              _s(e[nameKey]),
              Map<String, dynamic>.from(e),
            ),
          )
          .toList()
    : [];

/// Add / edit a quotation: parties, unit, charges and totals (RN `QuotationForm`).
class QuotationFormScreen extends ConsumerStatefulWidget {
  const QuotationFormScreen({super.key, this.item});

  /// Row from the quotation list when editing.
  final Map<String, dynamic>? item;

  @override
  ConsumerState<QuotationFormScreen> createState() => _QuotationFormState();
}

class _QuotationFormState extends ConsumerState<QuotationFormScreen> {
  static const _projectKeys = {
    '1': 'availableflatProjects',
    '2': 'availableplotProjects',
    '3': 'availablerowhouseProjects',
    '4': 'availablememberProjects',
    '5': 'availablefarmlandProjects',
    '6': 'availablecommercialProjects',
  };

  bool _loading = true;
  bool _saving = false;
  Map<String, dynamic> _form = {};
  Map<String, dynamic> _dd = {};

  String _quotationId = '0';
  String _quotationNumber = '0';
  String _detailId = '0';
  DateTime _date = DateTime.now();

  Choice? _associate,
      _customer,
      _validFor,
      _unitType,
      _project,
      _building,
      _unit;
  String _associateNo = '', _customerNo = '', _customerAddress = '';
  List<Choice> _buildings = [], _units = [];
  Map<String, dynamic> _plot = {};
  bool _plotLoading = false;

  bool _inclusive = true;
  List<Map<String, dynamic>> _charges = [];
  final _chargeCtrls = <TextEditingController>[];
  final _discount = TextEditingController(text: '0');
  final _remark = TextEditingController();

  bool get _isEdit => widget.item != null;
  bool get _byBuilding => _unitType?.id == '1' || _unitType?.id == '6';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _discount.dispose();
    _remark.dispose();
    for (final c in _chargeCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    final repo = ref.read(quotationRepositoryProvider);
    final s = ref.read(sessionProvider)!;
    try {
      _form = await ref.read(bookingRepositoryProvider).formData();
    } catch (_) {}
    try {
      _dd = await repo.dropdowns(associateId: s.userId);
    } catch (_) {}
    _setCharges(_maps(_dd['charges']));
    _associate = Choice(s.userId, s.userName);
    if (_isEdit) {
      try {
        await _prefill(widget.item!);
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _maps(Object? raw) => raw is List
      ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  void _setCharges(List<Map<String, dynamic>> list, {bool keepValues = false}) {
    for (final c in _chargeCtrls) {
      c.dispose();
    }
    _charges = list;
    _chargeCtrls
      ..clear()
      ..addAll([
        for (final c in list)
          TextEditingController(
            text: keepValues && _s(c['ChargeValue']) != 'null'
                ? _s(c['ChargeValue'])
                : '',
          ),
      ]);
  }

  Future<void> _prefill(Map<String, dynamic> item) async {
    final repo = ref.read(quotationRepositoryProvider);
    final d = item['QuotationDetail'] is Map
        ? Map<String, dynamic>.from(item['QuotationDetail'] as Map)
        : <String, dynamic>{};
    _quotationId = _s(item['QuotationId']);
    _quotationNumber = _s(item['QuotationNumber']);
    _detailId = _s(d['QuotationDetailId']);
    _date = DateTime.tryParse(_s(item['QuotationDate'])) ?? DateTime.now();
    _associate = Choice(_s(item['AssociateId']), _s(item['Associate']));
    _associateNo = _s(item['AssociateNumber']);
    _customer = Choice(_s(item['CustomerId']), _s(item['Customer']));
    _customerNo = _s(item['CustomerNumber']);
    _customerAddress = _s(item['CustomerAddress']);
    _remark.text = _s(item['Remark']);
    _unitType = Choice(_s(d['ProjectTypeId']), _s(d['ProjectType']));
    _project = Choice(_s(d['ProjectId']), _s(d['Project']));
    if (_s(d['BuildingId']).isNotEmpty && _s(d['BuildingId']) != '0') {
      _building = Choice(_s(d['BuildingId']), _s(d['Building']));
    }
    final unitName = [
      d['Plot'],
      d['RowHouse'],
      d['Flat'],
    ].map(_s).firstWhere((e) => e.isNotEmpty, orElse: () => '');
    _unit = Choice(_s(d['UnitId']), unitName);
    if (_s(item['ValidFor']).isNotEmpty)
      _validFor = Choice('', _s(item['ValidFor']));

    final full = await repo.detail(_quotationId);
    _inclusive = full['CostInclusive'] != false;
    _discount.text = _s(full['Discount']).isEmpty ? '0' : _s(full['Discount']);
    _setCharges(_maps(full['ChargeList']), keepValues: true);
    try {
      final r = await ref
          .read(catalogRepositoryProvider)
          .plotDetail(
            projectId: _project!.id,
            unitId: _unit!.id,
            unitType: _unitType!.id,
          );
      final p = r['Data'];
      _plot = p is Map ? Map<String, dynamic>.from(p) : {};
    } catch (_) {}
    await _loadUnits(refresh: true);
  }

  // -------------------------------------------------------------- lookups

  Future<void> _loadUnits({bool refresh = false}) async {
    if (_project == null) return;
    final repo = ref.read(bookingRepositoryProvider);
    try {
      if (_byBuilding) {
        final b = await repo.buildings(_project!.id, _associate?.id ?? '');
        if (mounted) setState(() => _buildings = b);
        if (_building == null) return;
      }
      final u = await repo.units(
        _project!.id,
        _building?.id ?? '0',
        _byBuilding,
      );
      if (mounted) setState(() => _units = u);
    } catch (_) {}
  }

  Future<List<Choice>> _searchAssociates(String text) async {
    final dd = await ref
        .read(quotationRepositoryProvider)
        .dropdowns(search: text);
    return _choices(dd['associate'], 'Key', 'Name');
  }

  Future<List<Choice>> _searchCustomers(String text) async {
    final dd = await ref
        .read(quotationRepositoryProvider)
        .dropdowns(associateId: _associate?.id ?? '', search: text);
    return _choices(dd['Customer'], 'customer_id', 'Name');
  }

  Future<void> _pickAssociate(Choice c) async {
    setState(() {
      _associate = c;
      _associateNo = _s(c.extra['Mobile_No']);
      _customer = null;
      _customerNo = '';
      _customerAddress = '';
    });
    try {
      final dd = await ref
          .read(quotationRepositoryProvider)
          .dropdowns(associateId: c.id);
      if (mounted) setState(() => _dd = dd);
    } catch (_) {}
  }

  Future<void> _pickProject(Choice c) async {
    setState(() {
      _project = c;
      _building = null;
      _unit = null;
      _buildings = [];
      _units = [];
      _plot = {};
    });
    await _loadUnits();
  }

  Future<void> _pickUnit(Choice c) async {
    setState(() {
      _unit = c;
      _plot = {};
      _plotLoading = true;
    });
    try {
      final r = await ref
          .read(catalogRepositoryProvider)
          .plotDetail(
            projectId: _project!.id,
            unitId: c.id,
            unitType: _unitType!.id,
          );
      final p = r['Data'];
      final data = p is Map
          ? Map<String, dynamic>.from(p)
          : <String, dynamic>{};
      final amount = _n(data['total_amount']) > 0
          ? _n(data['total_amount'])
          : _n(data['price']);
      if (!mounted) return;
      if (amount <= 0) {
        toast(context, 'Unit amount is unavailable.'.tr);
        setState(() => _unit = null);
      } else {
        setState(() => _plot = data);
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not load unit details'.tr);
    } finally {
      if (mounted) setState(() => _plotLoading = false);
    }
  }

  // --------------------------------------------------------------- totals

  double get _unitAmount => _n(_plot['total_amount']) > 0
      ? _n(_plot['total_amount'])
      : _n(_plot['price']);

  double get _chargesTotal =>
      [for (final c in _chargeCtrls) _n(c.text)].fold(0.0, (a, b) => a + b);

  double get _total => _unitAmount + _chargesTotal - _n(_discount.text);

  String _plotText(List<String> keys) {
    for (final k in keys) {
      final v = _s(_plot[k]);
      if (v.isNotEmpty && v != 'null') return v;
    }
    return '';
  }

  // ----------------------------------------------------------------- save

  Future<void> _save() async {
    final missing = <String>[];
    if (_associate == null || _associate!.id.isEmpty || _associate!.id == '0') {
      missing.add('Associate');
    }
    if (_customer == null || _customer!.id.isEmpty || _customer!.id == '0') {
      missing.add('Customer');
    }
    if (_project == null) missing.add('Project');
    if (_byBuilding && _building == null) missing.add('Building');
    if (_unit == null) missing.add('Unit');
    if (missing.isNotEmpty) {
      final text = missing.join(', ');
      return toast(
        context,
        '$text ${missing.length > 1 ? 'are mandatory fields!' : 'is a mandatory field!'}',
      );
    }
    if (_n(_discount.text) > _unitAmount + _chargesTotal) {
      return toast(context, 'Discount cannot be greater than the amount!'.tr);
    }
    final s = ref.read(sessionProvider)!;
    final charges = [
      for (var i = 0; i < _charges.length; i++)
        {..._charges[i], 'ChargeValue': _chargeCtrls[i].text},
    ];
    final body = {
      'QuotationDetail': {
        'ProjectType': _unitType?.name ?? '',
        'Project': _project!.name,
        'Building': _building?.name ?? '',
        'Floor': _plot['floor_name'] ?? '',
        'Flat': _plot['flat_name'] ?? '',
        'FlatType': _plot['flat_type_name'] ?? '',
        'Plot': _unit!.name,
        'RowHouse': _unit!.name,
        'IsDeleted': false,
        'FlatStatus': _plot['FlatStatus_Name'] ?? '',
        'PlotStatus': _plot['PlotStatus_Name'] ?? '',
        'RowHouseStatus': _plot['RowhouseStatus_Name'] ?? '',
        'QuotationDetailId': _detailId,
        'QuotationId': _quotationId,
        'ProjectTypeId': _unitType?.id ?? '',
        'ProjectId': _project!.id,
        'BuildingId': _building?.id ?? '0',
        'FloorId': _plot['floor_id'] ?? '',
        'UnitId': _unit!.id,
        'DimensionX': _plotText([
          'plot_width',
          'rowhouse_width',
          'farmland_width',
        ]),
        'DimensionY': _plotText([
          'plot_depth',
          'rowhouse_depth',
          'farmland_depth',
        ]),
        'Size_SqFt': _plotText([
          'plot_size',
          'rowhouse_size',
          'farmland_size',
          'flat_size',
        ]),
        'Facing': _plot['facing_name'],
        'Rate': _plot['price_per_sft'] ?? _plot['plc'],
        'PLCChargePercent': _s(_plot['plc_charge']),
        'Amount': _plot['total_amount'] ?? _plot['price'],
        'GuidelineValue': _plot['taxable'] ?? _plot['price'],
        'StatusId': _plot['facing_id'],
        'Description': _plotText([
          'plot_description',
          'rowhouse_description',
          'farmland_description',
          'flat_description',
        ]),
      },
      'QuotationCharge': charges,
      'ChargeList': charges,
      'Associate': _associate!.name,
      'AssociateNumber': _associateNo,
      'Customer': _customer!.name,
      'CustomerNumber': _customerNo,
      'CustomerWhatsAppNumber': '',
      'CustomerAddress': _customerAddress,
      'QuotationId': _quotationId,
      'QuotationNumber': _quotationNumber,
      'QuotationDate': DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(_date),
      'AssociateId': _associate!.id,
      'CustomerId': _customer!.id,
      'ValidFor': _validFor?.name ?? '',
      'CostInclusive': _inclusive,
      'Discount': _discount.text.isEmpty ? '0' : _discount.text,
      'TotalAmount': _total,
      'Remark': _remark.text.trim(),
      'CreatedBy': s.userId,
      'ModifiedBy': s.userId,
    };
    setState(() => _saving = true);
    try {
      final res = await ref.read(quotationRepositoryProvider).save(body);
      if (!mounted) return;
      if (res.ok) {
        toast(
          context,
          _isEdit
              ? 'Quotation edit successfully!'
              : 'Quotation save successfully!',
        );
        context.pop(true);
      } else {
        toast(
          context,
          res.message.isEmpty ? 'Could not save quotation' : res.message,
        );
      }
    } catch (_) {
      if (mounted) toast(context, 'Could not save quotation'.tr);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---------------------------------------------------------------- widgets

  Widget _readonly(String label, String value, IconData icon) => value.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 13),
          child: InputDecorator(
            decoration: fieldDecoration(label, icon: icon),
            child: Text(value),
          ),
        );

  Widget _unitInfo() {
    if (_plotLoading) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 13),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_plot.isEmpty) return const SizedBox.shrink();
    final apartment = _byBuilding;
    final rows = <(String, String)>[
      if (apartment) ('Build area', _plotText(['buildup_area'])),
      (
        'Size',
        _plotText(['plot_size', 'rowhouse_size', 'farmland_size', 'flat_size']),
      ),
      ('Facing', _plotText(['facing_name'])),
      ('Rate', _plotText(apartment ? ['plc'] : ['price_per_sft'])),
      ('PLC charges', _plotText(['plc_charge'])),
      ('Amount', _plotText(apartment ? ['price'] : ['total_amount'])),
      ('Guideline value', _plotText(['taxable'])),
      (
        'Status',
        _plotText([
          'PlotStatus_Name',
          'RowhouseStatus_Name',
          'FlatStatus_Name',
        ]),
      ),
    ].where((e) => e.$2.isNotEmpty).toList();
    final desc = _plotText([
      'plot_description',
      'rowhouse_description',
      'farmland_description',
      'flat_description',
    ]);
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Brand.violet.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            runSpacing: 6,
            children: [
              for (final r in rows)
                SizedBox(
                  width: (MediaQuery.of(context).size.width - 32 - 24 - 32) / 2,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${r.$1}: ',
                          style: TextStyle(
                            color: Brand.ink.withValues(alpha: 0.55),
                          ),
                        ),
                        TextSpan(
                          text: r.$2,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Brand.ink,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
          ),
          if (desc.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Description: $desc',
                style: TextStyle(
                  fontSize: 12,
                  color: Brand.ink.withValues(alpha: 0.7),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final projects = _choices(
      _form[_projectKeys[_unitType?.id] ?? ''],
      'project_id',
      'project_name',
    );
    final unitTypes = _choices(
      _form['Unit_Type'],
      'project_type_id',
      'project_type_name',
    );
    final validFor = _choices(_dd['GetValidFor'], 'id', 'validFor');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? 'Edit Quotation' : 'Quotation Form',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      bottomNavigationBar: _loading
          ? null
          : FormActionBar(
              primaryLabel: 'Submit',
              primaryIcon: Icons.check_rounded,
              busy: _saving,
              onPrimary: _save,
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              children: [
                FormSection(
                  title: 'Parties'.tr,
                  subtitle: 'Associate and customer'.tr,
                  icon: Icons.people_alt_rounded,
                  children: [
                    ChoiceField(
                      label: 'Associate'.tr,
                      icon: Icons.handshake_rounded,
                      required: true,
                      value: _associate?.name,
                      items: _choices(_dd['associate'], 'Key', 'Name'),
                      onSearch: _searchAssociates,
                      onSelected: _pickAssociate,
                    ),
                    _readonly(
                      'Associate mobile',
                      _associateNo,
                      Icons.phone_rounded,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ChoiceField(
                            label: 'Customer'.tr,
                            icon: Icons.person_rounded,
                            required: true,
                            value: _customer?.name,
                            items: _choices(
                              _dd['Customer'],
                              'customer_id',
                              'Name',
                            ),
                            onSearch: _searchCustomers,
                            onSelected: (c) => setState(() {
                              _customer = c;
                              _customerNo = _s(c.extra['Mobile_No']);
                              _customerAddress = _s(c.extra['address']);
                            }),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 6, top: 4),
                          child: IconButton.filledTonal(
                            tooltip: 'Add new customer'.tr,
                            icon: const Icon(Icons.person_add_alt_1_rounded),
                            onPressed: () async {
                              await context.push<bool>('/customers/form');
                              try {
                                final dd = await ref
                                    .read(quotationRepositoryProvider)
                                    .dropdowns(
                                      associateId: _associate?.id ?? '',
                                    );
                                if (mounted) setState(() => _dd = dd);
                              } catch (_) {}
                            },
                          ),
                        ),
                      ],
                    ),
                    _readonly(
                      'Customer mobile',
                      _customerNo,
                      Icons.phone_rounded,
                    ),
                  ],
                ),
                FormSection(
                  title: 'Unit'.tr,
                  subtitle: 'Project and unit being quoted'.tr,
                  icon: Icons.home_work_rounded,
                  accent: Brand.teal,
                  children: [
                    ChoiceField(
                      label: 'Project type'.tr,
                      icon: Icons.category_rounded,
                      required: true,
                      value: _unitType?.name,
                      items: unitTypes,
                      onSelected: (c) => setState(() {
                        _unitType = c;
                        _project = null;
                        _building = null;
                        _unit = null;
                        _buildings = [];
                        _units = [];
                        _plot = {};
                      }),
                    ),
                    ChoiceField(
                      label: 'Project'.tr,
                      icon: Icons.apartment_rounded,
                      required: true,
                      value: _project?.name,
                      items: projects,
                      enabled: _unitType != null,
                      onSelected: _pickProject,
                    ),
                    if (_byBuilding)
                      ChoiceField(
                        label: 'Building'.tr,
                        icon: Icons.domain_rounded,
                        required: true,
                        value: _building?.name,
                        items: _buildings,
                        enabled: _project != null,
                        onSelected: (c) async {
                          setState(() {
                            _building = c;
                            _unit = null;
                            _units = [];
                            _plot = {};
                          });
                          await _loadUnits();
                        },
                      ),
                    ChoiceField(
                      label: 'Unit'.tr,
                      icon: Icons.pin_drop_rounded,
                      required: true,
                      value: _unit?.name,
                      items: _units,
                      enabled:
                          _project != null &&
                          (!_byBuilding || _building != null),
                      onSelected: _pickUnit,
                    ),
                    _unitInfo(),
                  ],
                ),
                FormSection(
                  title: 'Pricing'.tr,
                  subtitle: 'Charges, discount and total'.tr,
                  icon: Icons.request_quote_rounded,
                  accent: Brand.amber,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final d = await showDatePicker(
                          initialEntryMode: DatePickerEntryMode.calendarOnly,
                          context: context,
                          fieldHintText: "dd/mm/yyyy",
                          fieldLabelText: "Enter date (dd/mm/yyyy)",
                          initialDate: _date,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (d != null) setState(() => _date = d);
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 13),
                        child: InputDecorator(
                          decoration: fieldDecoration(
                            'Quotation date',
                            icon: Icons.event_rounded,
                          ),
                          child: Text(DateFormat('dd/MM/yyyy').format(_date)),
                        ),
                      ),
                    ),
                    ChoiceField(
                      label: 'Valid upto'.tr,
                      icon: Icons.hourglass_bottom_rounded,
                      value: _validFor?.name,
                      items: validFor,
                      onSelected: (c) => setState(() => _validFor = c),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: Brand.teal,
                        title: Text(
                          'Cost included'.tr,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        value: _inclusive,
                        onChanged: (v) => setState(() => _inclusive = v),
                      ),
                    ),
                    if (!_inclusive)
                      for (var i = 0; i < _charges.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 13),
                          child: TextField(
                            controller: _chargeCtrls[i],
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: fieldDecoration(
                              _s(_charges[i]['ChargeName']),
                              icon: Icons.add_card_rounded,
                            ),
                          ),
                        ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 13),
                      child: TextField(
                        controller: _discount,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: fieldDecoration(
                          'Discount',
                          icon: Icons.discount_rounded,
                        ),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(bottom: 13),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: Brand.heroGradient,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Total amount'.tr,
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '₹ ${_money(_unit == null ? 0 : _total)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 13),
                      child: TextField(
                        controller: _remark,
                        maxLines: 3,
                        decoration: fieldDecoration(
                          'Remark',
                          icon: Icons.notes_rounded,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
