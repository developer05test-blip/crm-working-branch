import '../../core/api_client.dart' show networkMessage;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/repositories.dart';
import '../../core/validators.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../associates/choice_picker.dart';
import '../common/modules_repository.dart';
import '../../core/l10n.dart';

/// Add / edit customer. Edit pre-fills from `api/customer/{id}/{userId}`.
class CustomerFormScreen extends ConsumerStatefulWidget {
  const CustomerFormScreen({super.key, this.id});

  final String? id;

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _father = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();
  final _aadhar = TextEditingController();
  final _pan = TextEditingController();
  final _remark = TextEditingController();
  String _countryCode = '+91';
  String _whatsappCode = '+91';
  String _stateCode = '';
  String _cityId = '';
  DateTime? _dob;
  DateTime? _anniversary;
  List<({String id, String name})> _professions = [];
  String? _professionId;
  bool _saving = false;
  bool _loading = false;

  bool get _isEdit => widget.id != null;

  @override
  void initState() {
    super.initState();
    _phone.addListener(_mirrorPhone);
    _init();
  }

  String _lastPhone = '';

  /// The mobile number is copied to WhatsApp until the user edits WhatsApp themselves.
  void _mirrorPhone() {
    final p = _phone.text;
    if (_whatsapp.text.isEmpty || _whatsapp.text == _lastPhone) {
      _whatsapp.text = p;
    }
    _lastPhone = p;
  }

  Future<void> _init() async {
    final repo = ref.read(customerRepositoryProvider);
    setState(() => _loading = _isEdit);
    try {
      _professions = await repo.professions();
    } catch (_) {}
    if (_isEdit) {
      try {
        final d = await repo.detail(widget.id!);
        // RN reads these keys from `api/customer/{id}/{userId}`; the older names are fallbacks.
        String s(List<String> keys) {
          for (final k in keys) {
            final v = d[k]?.toString() ?? '';
            if (v.isNotEmpty && v != 'null') return v;
          }
          return '';
        }

        _name.text = s(['customer_name', 'full_name']);
        _phone.text = Validators.digits(s(['customer_phone', 'phone1']));
        _whatsapp.text = Validators.digits(s(['customer_whatsapp', 'phone2']));
        if (s(['country_code']).isNotEmpty) _countryCode = s(['country_code']);
        if (s(['country_code_1']).isNotEmpty)
          _whatsappCode = s(['country_code_1']);
        _father.text = s(['customer_father_name', 'father_name']);
        _address.text = s(['customer_address', 'address']);
        _email.text = s(['customer_email_id', 'email_id']);
        _aadhar.text = Validators.digits(s(['customer_Aadhar', 'aadhar']));
        _pan.text = s(['pan_no']);
        _remark.text = s(['remark']);
        _lastPhone = _phone.text;
        _dob = DateTime.tryParse(s(['customer_dob', 'dob']));
        _anniversary = DateTime.tryParse(s(['customer_anni', 'anniversary']));
        _stateCode = s(['state']);
        _cityId = s(['city']);
        final pid = s(['profession_id']);
        if (_professions.any((p) => p.id == pid)) _professionId = pid;
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Please enter customer name'.tr);
      return;
    }
    if (_phone.text.trim().isEmpty) {
      toast(context, 'Please enter mobile number'.tr);
      return;
    }
    final invalid =
        Validators.mobile(_phone.text, code: _countryCode) ??
        Validators.mobile(
          _whatsapp.text,
          code: _whatsappCode,
          label: 'WhatsApp number'.tr,
        ) ??
        Validators.email(_email.text) ??
        Validators.aadhar(_aadhar.text) ??
        Validators.pan(_pan.text);
    if (invalid != null) {
      toast(context, invalid);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    final fmt = DateFormat('MM-dd-yyyy');
    final ApiResult res;
    try {
      res = await ref
        .read(customerRepositoryProvider)
        .save(
          id: widget.id ?? '0',
          name: _name.text.trim(),
          phone: _phone.text.replaceAll(RegExp(r'[^0-9]'), ''),
          whatsapp: _whatsapp.text.replaceAll(RegExp(r'[^0-9]'), ''),
          fatherName: _father.text.trim(),
          dob: _dob == null ? '' : fmt.format(_dob!),
          professionId: _professionId ?? '',
          address: _address.text.trim(),
          email: _email.text.trim(),
          aadhar: Validators.digits(_aadhar.text),
          pan: _pan.text.trim().toUpperCase(),
          anniversary: _anniversary == null ? '' : fmt.format(_anniversary!),
          remark: _remark.text.trim(),
          countryCode: _countryCode,
          whatsappCountryCode: _whatsappCode,
          stateCode: _stateCode,
          cityId: _cityId,
        )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      if (mounted) toast(context, networkMessage(e));
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (res.ok) {
      toast(context, res.message.isEmpty ? 'Saved' : res.message);
      context.pop(true);
    } else {
      toast(context, res.message.isEmpty ? 'Could not save' : res.message);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? type,
    int lines = 1,
    IconData? icon,
    List<TextInputFormatter>? formatters,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextField(
      controller: c,
      keyboardType: type,
      maxLines: lines,
      inputFormatters: formatters,
      decoration: fieldDecoration(label, icon: icon),
    ),
  );

  Widget _phoneField(
    TextEditingController c,
    String label,
    String code,
    ValueChanged<String> onCode,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Row(
      children: [
        SizedBox(
          width: 104,
          child: CodeField(value: code, onChanged: onCode),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: c,
            keyboardType: TextInputType.phone,
            inputFormatters: Validators.phoneFormat(code),
            decoration: fieldDecoration(
              label,
              icon: label.startsWith('WhatsApp')
                  ? Icons.chat_rounded
                  : Icons.phone_rounded,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> set, {
    DateTime? first,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: _DateInput(
      // A new key when the bounds or value change from outside re-seeds the text.
      key: ValueKey('$label-${value?.millisecondsSinceEpoch}'),
      label: label,
      value: value,
      first: first ?? DateTime(1900),
      last: DateTime.now(),
      onChanged: set,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? 'Edit Customer' : 'Add New Customer',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
              children: [
                FormHero(
                  icon: Icons.person_add_alt_1_rounded,
                  title: _isEdit ? 'Update customer' : 'New customer',
                  subtitle: 'Fields marked * are required'.tr,
                ),
                FormSection(
                  title: 'Contact'.tr,
                  icon: Icons.person_rounded,
                  children: [
                    _field(_name, 'Customer name *', icon: Icons.badge_rounded),
                    _phoneField(
                      _phone,
                      'Mobile number *',
                      _countryCode,
                      (v) => setState(() => _countryCode = v),
                    ),
                    _phoneField(
                      _whatsapp,
                      'WhatsApp number',
                      _whatsappCode,
                      (v) => setState(() => _whatsappCode = v),
                    ),
                    _field(
                      _email,
                      'Email',
                      type: TextInputType.emailAddress,
                      icon: Icons.mail_rounded,
                    ),
                  ],
                ),
                FormSection(
                  title: 'Personal'.tr,
                  icon: Icons.cake_rounded,
                  accent: Brand.rose,
                  children: [
                    _field(
                      _father,
                      'Father name',
                      icon: Icons.family_restroom_rounded,
                    ),
                    _dateField(
                      'Date of birth',
                      _dob,
                      (d) => setState(() {
                        _dob = d;
                        if (d != null &&
                            _anniversary != null &&
                            !_anniversary!.isAfter(d)) {
                          _anniversary = null;
                        }
                      }),
                    ),
                    _dateField(
                      'Anniversary',
                      _anniversary,
                      (d) => setState(() => _anniversary = d),
                      first: _dob?.add(const Duration(days: 1)),
                    ),
                    if (_professions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 13),
                        child: ChoiceField(
                          label: 'Profession'.tr,
                          icon: Icons.work_rounded,
                          value: _professions
                              .where((p) => p.id == _professionId)
                              .map((p) => p.name)
                              .firstOrNull,
                          items: [
                            for (final p in _professions) Choice(p.id, p.name),
                          ],
                          onSelected: (c) =>
                              setState(() => _professionId = c.id),
                        ),
                      ),
                  ],
                ),
                FormSection(
                  title: 'Address & KYC'.tr,
                  icon: Icons.location_on_rounded,
                  accent: Brand.blue,
                  children: [
                    _field(
                      _address,
                      'Address',
                      lines: 2,
                      icon: Icons.home_rounded,
                    ),
                    _field(
                      _aadhar,
                      'Aadhar number',
                      type: TextInputType.number,
                      icon: Icons.fingerprint_rounded,
                      formatters: Validators.aadharFormat(),
                    ),
                    _field(
                      _pan,
                      'PAN number',
                      icon: Icons.credit_card_rounded,
                      formatters: Validators.panFormat(),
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
                  label: 'Save customer'.tr,
                  icon: Icons.check_rounded,
                  busy: _saving,
                  onPressed: _save,
                ),
              ],
            ),
    );
  }
}

/// Date field you can type into (dd/mm/yyyy, slashes added as you type) or pick from a calendar.
class _DateInput extends StatefulWidget {
  const _DateInput({
    super.key,
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
  });

  final String label;
  final DateTime? value;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime?> onChanged;

  @override
  State<_DateInput> createState() => _DateInputState();
}

class _DateInputState extends State<_DateInput> {
  static final _fmt = DateFormat('dd/MM/yyyy');
  late final _c = TextEditingController(
    text: widget.value == null ? '' : _fmt.format(widget.value!),
  );
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _typed(String t) {
    if (t.length < 10) {
      setState(() => _error = null);
      if (widget.value != null) widget.onChanged(null);
      return;
    }
    DateTime? d;
    try {
      d = DateFormat('dd/MM/yyyy').parseStrict(t);
    } catch (_) {}
    if (d == null || d.isBefore(widget.first) || d.isAfter(widget.last)) {
      setState(() => _error = 'Enter a valid date');
      return;
    }
    setState(() => _error = null);
    widget.onChanged(d);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      context: context,
      fieldHintText: "dd/mm/yyyy",
      fieldLabelText: "Enter date (dd/mm/yyyy)",
      initialDate:
          widget.value ??
          (widget.first.isAfter(DateTime(2000))
              ? widget.first
              : DateTime(2000)),
      firstDate: widget.first,
      lastDate: widget.last,
    );
    if (d != null) {
      _c.text = _fmt.format(d);
      setState(() => _error = null);
      widget.onChanged(d);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      keyboardType: TextInputType.number,
      inputFormatters: [_SlashDateFormatter()],
      onChanged: _typed,
      decoration: fieldDecoration(widget.label, icon: Icons.event_rounded)
          .copyWith(
            hintText: 'dd/mm/yyyy',
            errorText: _error,
            suffixIcon: IconButton(
              icon: const Icon(Icons.calendar_month_rounded),
              onPressed: _pickDate,
            ),
          ),
    );
  }
}

/// Keeps only digits and inserts the slashes of dd/mm/yyyy.
class _SlashDateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final d = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final t = d.length > 8 ? d.substring(0, 8) : d;
    final out = StringBuffer();
    for (var i = 0; i < t.length; i++) {
      if (i == 2 || i == 4) out.write('/');
      out.write(t[i]);
    }
    final text = out.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
