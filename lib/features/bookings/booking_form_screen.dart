import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/app_log.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../associates/choice_picker.dart';
import '../../core/validators.dart';
import '../common/modules_repository.dart';
import '../../core/l10n.dart';

/// Add-booking calls, mirroring the RN booking sagas (api/v1/booking and its dropdowns).
extension BookingForm on BookingRepository {
  /// Dropdown data for the form: `available_Visit`, `Unit_Type`, `associateactive`,
  /// `available<flat|plot|rowhouse|farmland|commercial>Projects`.
  Future<Map<String, dynamic>> formData({String search = ''}) async {
    final json = await api.post('api/v1/getDDllistForIOS', {
      'CompanyID': companyId,
      'UserID': userId,
      'PreOffset': 0,
      'NextOffset': 20,
      'SearchText': search,
      'DropDownType': '1|2|3|4|5|6|7|8|9|10|11|12|13|14|15|16|17||18|19|20',
    });
    final r = json['Result'];
    final d = r is Map ? r['Data'] : null;
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  /// Payment plans and banks.
  Future<Map<String, dynamic>> paymentData() async {
    final json = await api.post('api/Comman/GetDropDown', {
      'UserID': userId,
      'CompanyID': companyId,
      'DropDownType': '2|5|6|7|11|13',
      'PreOffset': 0,
      'NextOffset': 40,
      'SearchText': '',
      'type': '',
    }, ios: true);
    final d = json['Respdata'];
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<List<Choice>> buildings(String projectId, String associateId) async {
    final json = await api.post(
      'api/InventoryAssign/GetBuildings_ForProject?ProjectId=$projectId&AssociateId=$associateId',
      {},
    );
    return _choices(json['Result'], 'Value', 'Text');
  }

  /// Available units. RN loads them from the same endpoint for every unit type
  /// (building id 0 when the type has no buildings).
  Future<List<Choice>> units(
    String projectId,
    String buildingId,
    bool byBuilding,
  ) async {
    final json = await api.post(
      'api/v1/ProjectDDllistForUnit/$projectId/${byBuilding ? buildingId : '0'}',
      {},
    );
    return _choices(json['Result'], 'id', 'name');
  }

  Future<List<Map<String, dynamic>>> charges(
    String unitTypeId,
    String projectId,
    String unitId,
  ) async {
    final json = await api.get(
      'api/v1/chargesByType/main/$unitTypeId/$projectId/$unitId',
    );
    final r = json['Result'];
    return r is List
        ? r.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];
  }

  /// Existing booking for the edit form: `{booking, applicant[], booking_charges[]}`.
  Future<Map<String, dynamic>> editData(String bookingId) async {
    final json = await api.get('api/v1/booking/$bookingId');
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  Future<ApiResult> saveBooking(Map<String, dynamic> body) async {
    final json = await api.post('api/v1/booking', body);
    // Logged for support (long-press the app version): no tokens or personal data.
    final b = body['booking'] as Map;
    AppLog.add(
      'BOOKING SAVE -> ${json['StatusCode']} ${json['Message']} | unit ${b['unit_id']} project ${b['project_id']} type ${b['unit_type']} assoc ${b['associated_id']} | result ${json['Result']}',
    );
    final m = json['Message'];
    return ApiResult(json['StatusCode'] == 200, m is String ? m : '');
  }
}

List<Choice> _choices(Object? raw, String idKey, String nameKey) => raw is List
    ? raw
          .whereType<Map>()
          .map(
            (e) => Choice(
              '${e[idKey]}',
              '${e[nameKey]}',
              Map<String, dynamic>.from(e),
            ),
          )
          .toList()
    : [];

String _s(Object? v) => v?.toString() ?? '';

double _n(Object? v) => double.tryParse(_s(v)) ?? 0;

/// Ids go out as numbers, like the RN app sends them ("2" -> 2).
Object _id(String v) => int.tryParse(v) ?? v;

/// Whole amounts go out without ".0" (RN sends 900000, not 900000.0).
Object _amt(double v) => v == v.truncateToDouble() ? v.toInt() : v;

/// Add Booking: booking detail -> applicant detail -> charges, then submit.
class BookingFormScreen extends ConsumerStatefulWidget {
  const BookingFormScreen({super.key, this.visitId, this.bookingId});

  /// Existing booking to edit (RN: Add/Edit form with type "Edit").
  final String? bookingId;

  /// Site visit to book from: its customer and associate are filled in.
  final String? visitId;

  @override
  ConsumerState<BookingFormScreen> createState() => _BookingFormState();
}

class _BookingFormState extends ConsumerState<BookingFormScreen> {
  static const _flatProjects = {
    '1': 'availableflatProjects',
    '2': 'availableplotProjects',
    '3': 'availablerowhouseProjects',
    '4': 'availablememberProjects',
    '5': 'availablefarmlandProjects',
    '6': 'availablecommercialProjects',
  };

  var _step = 0;
  var _loading = true;
  var _busy = false;
  Map<String, dynamic> _data = {};
  Map<String, dynamic> _pay = {};
  List<({String id, String name})> _professions = [];

  // Step 1
  DateTime _date = DateTime.now();
  Choice? _visit, _associate, _unitType, _project, _building, _unit;
  List<Choice> _buildings = [], _units = [];

  // Step 2
  final _name = TextEditingController();
  final _father = TextEditingController();
  final _phone = TextEditingController();
  final _alt = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  // RN starts the first applicant's relation as "Self"; the server ignores a booking
  // whose relation is empty (answers "Request sent successfully" but creates nothing).
  final _relation = TextEditingController(text: 'Self');
  String? _profession;
  final _name2 = TextEditingController();
  final _phone2 = TextEditingController();
  var _second = false;

  // Step 3
  Map<String, dynamic> _plot = {};
  List<Map<String, dynamic>> _charges = [];
  final _chargeCtrls = <TextEditingController>[];
  final _ratePerSize = TextEditingController();
  final _companyDisc = TextEditingController();
  final _otherDisc = TextEditingController();
  final _remark = TextEditingController();
  Choice? _plan, _bank;

  // Edit mode
  bool get _editing => (widget.bookingId ?? '').isNotEmpty;
  double?
  _editRate; // rate saved with the booking, used while the unit is unchanged
  double _paid = 0; // already received, taken off the due amount
  String _origUnitKey = '';
  final _appIds = <Map<String, Object?>>[{}, {}];

  String get _unitKey => '${_unitType?.id}-${_project?.id}-${_unit?.id}';

  bool get _byBuilding => _unitType?.id == '1' || _unitType?.id == '6';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _father,
      _phone,
      _alt,
      _email,
      _address,
      _relation,
      _name2,
      _phone2,
      _ratePerSize,
      _companyDisc,
      _otherDisc,
      _remark,
      ..._chargeCtrls,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    final repo = ref.read(bookingRepositoryProvider);
    try {
      _data = await repo.formData();
      _pay = await repo.paymentData();
      _professions = await ref.read(customerRepositoryProvider).professions();
      final s = ref.read(sessionProvider)!;
      _associate = Choice(s.userId, s.userName);
    } catch (_) {}
    if (_editing) {
      await _loadEdit();
      if (mounted) setState(() => _loading = false);
      return;
    }
    final vid = widget.visitId ?? '';
    if (vid.isNotEmpty && vid != '0') {
      final known = _list(
        _data['available_Visit'],
        'VisitId',
        'customer_name',
      ).where((v) => v.id == vid).firstOrNull;
      _visit = known ?? Choice(vid, '');
      await _applyVisit(vid);
    }
    if (mounted) setState(() => _loading = false);
  }

  String _numText(Object? v) {
    final n = double.tryParse(_s(v));
    if (n == null || n == 0) return '';
    return n == n.truncateToDouble() ? n.toInt().toString() : n.toString();
  }

  /// Fills every step from the saved booking (RN: api/v1/booking/{id}).
  Future<void> _loadEdit() async {
    try {
      final r = await ref
          .read(bookingRepositoryProvider)
          .editData(widget.bookingId!);
      final b = r['booking'] is Map
          ? Map<String, dynamic>.from(r['booking'] as Map)
          : <String, dynamic>{};
      if (b.isEmpty) {
        _msg('Could not load booking');
        return;
      }
      _date = DateTime.tryParse(_s(b['booking_date'])) ?? _date;
      _associate = Choice(_s(b['associated_id']), _s(b['associated_name']));
      _unitType = Choice(_s(b['unit_type']), _s(b['project_type_name']));
      _project = Choice(_s(b['project_id']), _s(b['project_name']));
      final bid = _s(b['building_id']);
      if (bid.isNotEmpty && bid != '0' && bid != 'null') {
        _building = Choice(bid, _s(b['building_name']));
      }
      final unitName =
          ['flat_name', 'rowhouse_name', 'farmland_name', 'plot_name']
              .map((k) => _s(b[k]))
              .firstWhere((e) => e.isNotEmpty && e != 'null', orElse: () => '');
      _unit = Choice(_s(b['unit_id']), unitName);
      _origUnitKey = _unitKey;
      final vid = _s(b['visit_id']);
      if (vid.isNotEmpty && vid != '0' && vid != 'null')
        _visit = Choice(vid, '');

      final apps = r['applicant'] is List
          ? [
              for (final a in r['applicant'] as List)
                if (a is Map) Map<String, dynamic>.from(a),
            ]
          : <Map<String, dynamic>>[];
      if (apps.isNotEmpty) {
        final a = apps[0];
        _name.text = _s(a['applicant_name']);
        _father.text = _s(a['father_name']);
        _phone.text = Validators.localNumber(_s(a['contact_no']));
        _alt.text = Validators.localNumber(_s(a['alternate_no']));
        _email.text = _s(a['applicant_email']);
        _address.text = _s(a['applicant_address']);
        final rel = _s(a['applicant_relation']);
        _relation.text = rel.isEmpty ? 'Self' : rel;
        final pid = _s(a['profession_id']);
        if (_professions.any((p) => p.id == pid)) _profession = pid;
        _appIds[0] = {
          'applicant_id': a['applicant_id'] ?? 0,
          'Customer_Id': a['Customer_Id'] ?? 0,
        };
        if (_visit != null && _visit!.name.isEmpty) {
          _visit = Choice(_visit!.id, _name.text);
        }
      }
      if (apps.length > 1 && _s(apps[1]['applicant_name']).isNotEmpty) {
        final a = apps[1];
        _second = true;
        _name2.text = _s(a['applicant_name']);
        _phone2.text = Validators.localNumber(_s(a['contact_no']));
        _appIds[1] = {
          'applicant_id': a['applicant_id'] ?? 0,
          'Customer_Id': a['Customer_Id'] ?? 0,
        };
      }

      _editRate = _n(b['rate']) > 0 ? _n(b['rate']) : null;
      _paid = _n(b['total_received']);
      _ratePerSize.text = _numText(b['rate_size']);
      _companyDisc.text = _numText(b['company_discount_amount']);
      _otherDisc.text = _numText(b['discount_amount']);
      _remark.text = _s(b['booking_remark']);
      if (_s(b['payment_plan']).isNotEmpty) {
        _plan = Choice('', _s(b['payment_plan']));
      }
      final bank = _s(b['bank_id']);
      if (bank.isNotEmpty && bank != '0' && bank != 'null') {
        _bank = Choice(bank, _s(b['bank_name']));
      }
      _charges = r['booking_charges'] is List
          ? [
              for (final c in r['booking_charges'] as List)
                if (c is Map) Map<String, dynamic>.from(c),
            ]
          : [];
      _chargeCtrls.addAll([
        for (final c in _charges)
          TextEditingController(text: _numText(c['charge_amount'])),
      ]);

      // Lists behind the pickers, and the unit's own figures for step 3.
      final repo = ref.read(bookingRepositoryProvider);
      try {
        if (_byBuilding) {
          _buildings = await repo.buildings(_project!.id, _associate!.id);
        }
        await _loadUnits();
        final pd = await ref
            .read(catalogRepositoryProvider)
            .plotDetail(
              projectId: _project!.id,
              unitId: _unit!.id,
              unitType: _unitType!.id,
            );
        final d = pd['Data'];
        _plot = d is Map ? Map<String, dynamic>.from(d) : {};
      } catch (_) {}
    } catch (_) {
      _msg('Could not load booking');
    }
  }

  /// Fills date, associate and the applicant from the chosen site visit.
  Future<void> _applyVisit(String id) async {
    try {
      final d = await ref.read(leadApiProvider).detail(id, visit: true);
      if (d.isEmpty) return;
      String v(List<String> keys) {
        for (final k in keys) {
          final x = _s(d[k]);
          if (x.isNotEmpty && x != 'null') return x;
        }
        return '';
      }

      final by = v(['site_visited_by']);
      final byName = v(['full_name', 'site_visited_by_name']);
      if (by.isNotEmpty) _associate = Choice(by, byName);
      final date = DateTime.tryParse(v(['visit_date']));
      if (date != null && !date.isAfter(DateTime.now())) _date = date;
      if (_visit != null && _visit!.name.isEmpty) {
        _visit = Choice(_visit!.id, v(['customer_name']));
      }
      _name.text = v(['customer_name']);
      _father.text = v(['customer_father_name', 'father_name']);
      _phone.text = Validators.localNumber(v(['customer_phone']));
      final wa = Validators.localNumber(v(['customer_whatsapp']));
      _alt.text = wa.isNotEmpty ? wa : _phone.text;
      _email.text = v(['customer_email_id', 'email_id']);
      _address.text = v(['customer_address', 'address']);
      final pid = v(['profession_id']);
      if (_professions.any((p) => p.id == pid)) _profession = pid;
    } catch (_) {}
  }

  List<Choice> _list(Object? raw, String id, String name) =>
      _choices(raw, id, name);

  List<Choice> get _projects => _list(
    _data[_flatProjects[_unitType?.id] ?? ''],
    'project_id',
    'project_name',
  );

  Future<void> _loadUnits() async {
    if (_project == null || (_byBuilding && _building == null)) return;
    final repo = ref.read(bookingRepositoryProvider);
    try {
      final u = await repo.units(
        _project!.id,
        _building?.id ?? '0',
        _byBuilding,
      );
      if (mounted) setState(() => _units = u);
    } catch (_) {
      if (mounted) _msg('Could not load unit numbers');
    }
  }

  Future<void> _pickProject(Choice c) async {
    setState(() {
      _project = c;
      _building = null;
      _unit = null;
      _buildings = [];
      _units = [];
    });
    final repo = ref.read(bookingRepositoryProvider);
    if (_byBuilding) {
      try {
        final b = await repo.buildings(c.id, _associate?.id ?? '');
        if (mounted) setState(() => _buildings = b);
      } catch (_) {
        if (mounted) _msg('Could not load buildings');
      }
    } else {
      _loadUnits();
    }
  }

  void _msg(String m) => toast(context, m);

  Future<void> _next1() async {
    if (_associate == null) return _msg('Please select associate!');
    if (_unitType == null) return _msg('Please select unit type!');
    if (_project == null) return _msg('Please select project!');
    if (_unit == null) return _msg('Please select unit number!');
    setState(() => _busy = true);
    try {
      final repo = ref.read(catalogRepositoryProvider);
      final r = await repo.plotDetail(
        projectId: _project!.id,
        unitId: _unit!.id,
        unitType: _unitType!.id,
      );
      final d = r['Data'];
      _plot = d is Map ? Map<String, dynamic>.from(d) : {};
      final sameUnit = _editing && _unitKey == _origUnitKey;
      if (!sameUnit) _editRate = null;
      if (_size.isEmpty) {
        _msg('Unit size not available.');
      } else if (sameUnit) {
        setState(() => _step = 1);
      } else {
        final c = await ref
            .read(bookingRepositoryProvider)
            .charges(_unitType!.id, _project!.id, _unit!.id);
        for (final t in _chargeCtrls) {
          t.dispose();
        }
        _charges = c;
        _chargeCtrls
          ..clear()
          ..addAll([
            for (final e in c)
              TextEditingController(
                text: _s(e['charge_amount']) == 'null'
                    ? ''
                    : _s(e['charge_amount']),
              ),
          ]);
        setState(() => _step = 1);
      }
    } catch (_) {
      _msg('Could not load unit details');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next2() {
    if (_name.text.trim().length < 3) return _msg('Please enter full name!');
    if (_phone.text.trim().isEmpty) return _msg('Please enter mobile number!');
    final phoneErr =
        Validators.mobile(_phone.text, label: 'Mobile number'.tr) ??
        Validators.mobile(_alt.text, label: 'WhatsApp / Alternate number'.tr) ??
        Validators.email(_email.text);
    if (phoneErr != null) return _msg(phoneErr);
    if (_second && _name2.text.trim().length < 3) {
      return _msg('Please enter next applicant name');
    }
    if (_second && _phone2.text.trim().isEmpty) {
      return _msg('Please enter next applicant mobile number');
    }
    if (_second) {
      final e2 = Validators.mobile(
        _phone2.text,
        label: 'Next applicant mobile number'.tr,
      );
      if (e2 != null) return _msg(e2);
    }
    setState(() => _step = 2);
  }

  String get _size {
    for (final k in [
      'plot_size',
      'rowhouse_size',
      'flat_size',
      'farmland_size',
    ]) {
      if (_s(_plot[k]).isNotEmpty && _s(_plot[k]) != 'null')
        return _s(_plot[k]);
    }
    return '';
  }

  bool get _ratePerSizeOn =>
      _plot['Rate_Per_Size'] == true &&
      (!_byBuilding || _plot['Flat_Rate_Per_Size'] == true);

  double get _cost {
    final byRate = _n(_ratePerSize.text) * _n(_size);
    if (_ratePerSizeOn && byRate > 0) return byRate;
    if (_editRate != null) return _editRate!;
    final t = _n(_plot['total_amount']);
    return t > 0 ? t : _n(_plot['price']);
  }

  double get _total =>
      _cost +
      [for (final c in _chargeCtrls) _n(c.text)].fold(0.0, (a, b) => a + b);

  double get _net => _total - _n(_companyDisc.text) - _n(_otherDisc.text);

  double get _due => _net - _paid;

  Future<void> _submit() async {
    final charges = [
      for (var i = 0; i < _charges.length; i++)
        // RN leaves charge_amount as the API's null until the user types; an empty
        // text "" makes the server accept the request but never create the booking.
        {
          ..._charges[i],
          'charge_amount': _chargeCtrls[i].text.trim().isEmpty
              ? null
              : _chargeCtrls[i].text.trim(),
        },
    ];
    Map<String, dynamic> applicant(
      String name,
      String father,
      String phone,
      String alt,
      String email,
      String address,
      String relation,
      int idx,
    ) => {
      'booking_id': _editing ? _id(widget.bookingId!) : '0',
      'Customer_Id': _appIds[idx]['Customer_Id'] ?? 0,
      'applicant_id': _appIds[idx]['applicant_id'] ?? 0,
      'applicant_name': name,
      'father_name': father,
      'country_code': '+91',
      'contact_no': phone,
      'country_code_1': '+91',
      'alternate_no': alt,
      'dob': '',
      'applicant_relation': relation,
      'applicant_address': address,
      'applicant_email': email,
      'profession_id': _profession == null ? '' : _id(_profession!),
    };
    final body = {
      'booking': {
        'booking_id': _editing ? _id(widget.bookingId!) : '0',
        'visit_id': _visit?.id ?? '',
        'booking_date': DateFormat('yyyy-MM-dd').format(_date),
        'associated_id': _id(_associate!.id),
        'unit_type': _id(_unitType!.id),
        'project_id': _id(_project!.id),
        'building_id': _id(_building?.id ?? '0'),
        'unit_id': _id(_unit!.id),
        // RN sends the size as a number (100), not text ("100.0"); a text size makes
        // the server accept the request for a PLOT but never create the booking.
        'unit_size': double.tryParse(_size) == null
            ? _size
            : _amt(double.parse(_size)),
        'booking_type': 0,
        'rate': _amt(_cost),
        'total_amount': _amt(_total),
        'discount_amount': _amt(_n(_otherDisc.text)),
        'final_amount': _amt(_net),
        'company_discount_amount': _amt(_n(_companyDisc.text)),
        'payment_plan': _plan?.name ?? '',
        'bank_id': _bank == null ? '' : _id(_bank!.id),
        'banker_no': '',
        'booking_remark': _remark.text.trim(),
        'due_amount': _amt(_due),
        'rate_size': _ratePerSize.text,
      },
      'applicant': [
        applicant(
          _name.text.trim(),
          _father.text.trim(),
          _phone.text.trim(),
          _alt.text.trim(),
          _email.text.trim(),
          _address.text.trim(),
          _relation.text.trim().isEmpty ? 'Self' : _relation.text.trim(),
          0,
        ),
        applicant(
          _second ? _name2.text.trim() : '',
          '',
          _second ? _phone2.text.trim() : '',
          '',
          '',
          '',
          '',
          1,
        ),
      ],
      'booking_charges': charges,
    };
    setState(() => _busy = true);
    try {
      final res = await ref.read(bookingRepositoryProvider).saveBooking(body);
      if (!mounted) return;
      _msg(
        res.ok
            ? _editing
                  ? 'Booking edit successfully!'
                  : 'Booking create successfully!'
            : (res.message.isEmpty ? 'Failed' : res.message),
      );
      if (res.ok) context.pop(true);
    } catch (_) {
      if (mounted) _msg('Could not save booking');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _text(
    TextEditingController c,
    String label, {
    TextInputType? type,
    int lines = 1,
    bool enabled = true,
    ValueChanged<String>? onChanged,
    List<TextInputFormatter>? formatters,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextField(
      controller: c,
      keyboardType: type,
      maxLines: lines,
      enabled: enabled,
      inputFormatters: formatters,
      onChanged: onChanged,
      decoration: InputDecoration(labelText: label),
    ),
  );

  Widget _ro(String label, Object? v) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: Text(_s(v).isEmpty ? '0' : _s(v)),
    ),
  );

  Widget _step1() {
    final visits = _list(_data['available_Visit'], 'VisitId', 'customer_name');
    return Column(
      children: [
        InkWell(
          onTap: () async {
            final d = await showDatePicker(
              initialEntryMode: DatePickerEntryMode.calendarOnly,
              context: context,
              fieldHintText: "dd/mm/yyyy",
              fieldLabelText: "Enter date (dd/mm/yyyy)",
              initialDate: _date,
              firstDate: DateTime(2000),
              lastDate: DateTime.now(),
            );
            if (d != null) setState(() => _date = d);
          },
          child: Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: InputDecorator(
              decoration: InputDecoration(labelText: 'Date'.tr),
              child: Text(DateFormat('dd/MM/yyyy').format(_date)),
            ),
          ),
        ),
        ChoiceField(
          label: 'Visit'.tr,
          value: _visit?.name,
          items: visits,
          onSelected: (c) async {
            setState(() => _visit = c);
            await _applyVisit(c.id);
            if (mounted) setState(() {});
          },
        ),
        ChoiceField(
          label: 'Associate Name'.tr,
          required: true,
          value: _associate?.name,
          items: _list(_data['associateactive'], 'Key', 'Name'),
          onSearch: (t) async => _list(
            (await ref
                .read(bookingRepositoryProvider)
                .formData(search: t))['associateactive'],
            'Key',
            'Name',
          ),
          onSelected: (c) => setState(() {
            _associate = c;
            _building = null;
            _unit = null;
          }),
        ),
        ChoiceField(
          label: 'Unit Type'.tr,
          required: true,
          value: _unitType?.name,
          items: _list(
            _data['Unit_Type'],
            'project_type_id',
            'project_type_name',
          ),
          onSelected: (c) => setState(() {
            _unitType = c;
            _project = null;
            _building = null;
            _unit = null;
            _buildings = [];
            _units = [];
          }),
        ),
        ChoiceField(
          label: 'Project'.tr,
          required: true,
          enabled: _unitType != null,
          value: _project?.name,
          items: _projects,
          onSelected: _pickProject,
        ),
        if (_byBuilding)
          ChoiceField(
            label: 'Building'.tr,
            required: true,
            enabled: _project != null,
            value: _building?.name,
            items: _buildings,
            onSelected: (c) {
              setState(() {
                _building = c;
                _unit = null;
                _units = [];
              });
              _loadUnits();
            },
          ),
        ChoiceField(
          label: 'Unit Number'.tr,
          required: true,
          enabled: _project != null,
          value: _unit?.name,
          items: _units,
          onSelected: (c) => setState(() => _unit = c),
        ),
      ],
    );
  }

  Widget _step2() => Column(
    children: [
      _text(_name, 'Full Name *'),
      _text(_father, 'Father Name'),
      _text(
        _phone,
        'Mobile Number *',
        type: TextInputType.phone,
        formatters: Validators.phoneFormat(),
      ),
      _text(
        _alt,
        'Whatsapp / Alternate Number',
        type: TextInputType.phone,
        formatters: Validators.phoneFormat(),
      ),
      _text(_email, 'Email Id', type: TextInputType.emailAddress),
      _text(_relation, 'Relation'),
      _text(_address, 'Address', lines: 2),
      ChoiceField(
        label: 'Profession'.tr,
        value: _professions
            .where((p) => p.id == _profession)
            .map((p) => p.name)
            .firstOrNull,
        items: [for (final p in _professions) Choice(p.id, p.name)],
        onSelected: (c) => setState(() => _profession = c.id),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('Add next applicant'.tr),
        value: _second,
        onChanged: (v) => setState(() => _second = v),
      ),
      if (_second) ...[
        _text(_name2, 'Next applicant name *'),
        _text(
          _phone2,
          'Next applicant mobile *',
          type: TextInputType.phone,
          formatters: Validators.phoneFormat(),
        ),
      ],
    ],
  );

  Widget _step3() {
    final f = NumberFormat('#,##0.##');
    return Column(
      children: [
        _ro('Guideline Value', _plot['guidline_amt']),
        _ro('Unit Size', _size),
        if (_ratePerSizeOn)
          _text(
            _ratePerSize,
            'Rate (per Size)',
            type: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
        _ro('Cost Amount', f.format(_cost)),
        for (var i = 0; i < _charges.length; i++)
          _text(
            _chargeCtrls[i],
            _s(_charges[i]['charge_name']),
            type: TextInputType.number,
            onChanged: (_) => setState(() {}),
          ),
        _ro('Total Amount', f.format(_total)),
        _text(
          _companyDisc,
          'Company Discount',
          type: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        _text(
          _otherDisc,
          'Other Discount',
          type: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        _ro('Net Total', f.format(_net)),
        _ro('Due Amount', f.format(_due)),
        ChoiceField(
          label: 'Payment Plan'.tr,
          value: _plan?.name,
          items: _list(_pay['PaymentPlan'], 'paymentid', 'paymentname'),
          onSelected: (c) => setState(() => _plan = c),
        ),
        ChoiceField(
          label: 'Bank Name'.tr,
          value: _bank?.name,
          items: _list(_pay['bank'], 'Bank_id', 'bank_name'),
          onSelected: (c) => setState(() => _bank = c),
        ),
        _text(_remark, 'Remark', lines: 2),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          (_editing ? 'Edit Booking' : 'Add Booking').tr,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      bottomNavigationBar: _loading
          ? null
          : FormActionBar(
              primaryLabel: _step == 2 ? 'Submit' : 'Next',
              primaryIcon: _step == 2
                  ? Icons.check_rounded
                  : Icons.arrow_forward_rounded,
              busy: _busy,
              onBack: _step > 0 ? () => setState(() => _step--) : null,
              onPrimary: [_next1, _next2, _submit][_step],
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                FormStepper(
                  titles: const ['Booking', 'Applicant', 'Charges'],
                  current: _step,
                  onTap: (i) {
                    if (i < _step) setState(() => _step = i);
                  },
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      [_step1, _step2, _step3][_step](),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
