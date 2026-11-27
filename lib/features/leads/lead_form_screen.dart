import '../../core/crop_image.dart';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../ui/selfie_viewer.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../../ui/sheet_kit.dart';
import '../../ui/theme.dart';
import '../associates/choice_picker.dart';
import '../common/modules_repository.dart';
import '../../core/app_log.dart';
import '../../core/validators.dart';
import 'lead_api.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

Choice _ch(LeadChoice c) => Choice(c.id, c.name, c.extra);

const _codes = ['+91', '+1', '+44', '+971', '+61', '+65'];

/// Add / edit a lead or a site visit in three steps (details, requirement, customer),
/// saved together in one call like the RN single-save.
class LeadFormScreen extends ConsumerStatefulWidget {
  const LeadFormScreen({
    super.key,
    required this.visit,
    this.id,
    this.fromLead,
    this.prefillName,
    this.prefillPhone,
    this.customerId,
    this.prefillWhatsapp,
  });

  final bool visit;
  final String? id;
  final String? fromLead;
  final String? prefillName;
  final String? prefillPhone;
  final String? customerId;
  final String? prefillWhatsapp;

  @override
  ConsumerState<LeadFormScreen> createState() => _LeadFormScreenState();
}

class _LeadFormScreenState extends ConsumerState<LeadFormScreen> {
  int _step = 0;
  bool _loading = true;
  bool _saving = false;
  LeadFormLists _lists = LeadFormLists();
  List<Choice> _states = [];
  List<Choice> _cities = [];

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _description = TextEditingController();
  final _remark = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _aadhar = TextEditingController();
  final _pan = TextEditingController();

  String _countryCode = '+91';
  String _whatsappCode = '+91';
  Choice? _source;
  Choice? _assignTo;
  Choice? _budget;
  Choice? _interested;
  Choice? _status;
  Choice? _profession;
  Choice? _state;
  Choice? _city;
  final Set<String> _projectIds = {};
  DateTime _date = DateTime.now();
  DateTime? _followupAt;
  DateTime? _dob;
  DateTime? _anniversary;
  String _customerId = '0';
  String _followupId = '0';
  String _leadId = '0';
  Choice? _pickedLead;
  Choice? _broker;
  // Lead create: the first step saves the lead, later steps update it by this id.
  String? _createdId;
  XFile? _selfie;
  List<String> _oldSelfies = []; // selfies already saved on the visit (edit)

  bool get _isEdit => widget.id != null;

  /// New lead: step 1 creates it, steps 2 and 3 update the same record.
  bool get _stepSave => !widget.visit && !_isEdit;
  String get _recordId => widget.id ?? _createdId ?? '0';

  @override
  void initState() {
    super.initState();
    _phone.addListener(_mirrorPhone);
    _init();
    if (widget.visit && widget.id != null) {
      ref
          .read(leadApiProvider)
          .visitSelfies(widget.id!)
          .then((rows) {
            if (mounted) {
              setState(
                () => _oldSelfies = [
                  for (final r in rows)
                    if ('${r['file_url']}'.startsWith('http'))
                      '${r['file_url']}',
                ],
              );
            }
          })
          .catchError((_) {});
    }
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
    final api = ref.read(leadApiProvider);
    try {
      _lists = await api.formLists();
    } catch (_) {}
    try {
      _states = (await api.states()).map(_ch).toList();
    } catch (_) {}
    if (widget.fromLead != null || (widget.prefillPhone ?? '').isNotEmpty) {
      if (widget.fromLead != null) _leadId = widget.fromLead!;
      _name.text = widget.prefillName ?? '';
      _phone.text = Validators.localNumber(widget.prefillPhone ?? '');
      final wa = Validators.localNumber(widget.prefillWhatsapp ?? '');
      _whatsapp.text = wa.isNotEmpty ? wa : _phone.text;
      if ((widget.customerId ?? '').isNotEmpty)
        _customerId = widget.customerId!;
    }
    if (!_isEdit && widget.fromLead != null) {
      // Site visit from a lead: bring over source, assignee, projects and customer details.
      try {
        await _prefill(
          await api.detail(widget.fromLead!, visit: false),
          fromLead: true,
        );
      } catch (_) {}
    }
    if (_isEdit) {
      try {
        await _prefill(await api.detail(widget.id!, visit: widget.visit));
      } catch (_) {}
    }
    if (_assignTo == null) {
      final me = ref.read(sessionProvider);
      if (me != null) {
        _assignTo =
            _find(_lists.assignees, me.userId, me.userName) ??
            Choice(me.userId, me.userName);
      }
    }
    if (!_isEdit && _customerId != '0') await _prefillCustomer(_customerId);
    if (mounted) setState(() => _loading = false);
  }

  /// Personal and KYC details of an existing customer picked while adding a lead.
  Future<void> _prefillCustomer(String id) async {
    try {
      final d = await ref.read(customerRepositoryProvider).detail(id);
      String v(List<String> keys) {
        for (final k in keys) {
          final x = _s(d[k]);
          if (x.isNotEmpty && x != 'null') return x;
        }
        return '';
      }

      if (_email.text.isEmpty)
        _email.text = v(['customer_email_id', 'email_id']);
      if (_address.text.isEmpty)
        _address.text = v(['customer_address', 'address']);
      if (_aadhar.text.isEmpty) {
        _aadhar.text = v(['customer_Aadhar', 'aadhar']).replaceAll(' ', '');
      }
      if (_pan.text.isEmpty) _pan.text = v(['pan_no']);
      _dob ??= DateTime.tryParse(v(['customer_dob', 'dob']));
      _anniversary ??= DateTime.tryParse(v(['customer_anni', 'anniversary']));
      _profession ??= _find(
        _lists.professions,
        v(['profession_id']),
        v(['profession_name']),
      );
      final stateCode = v(['state']);
      if (stateCode.isNotEmpty && _state == null) {
        _state =
            _states.where((x) => x.id == stateCode).firstOrNull ??
            (v(['state_name']).isEmpty
                ? null
                : Choice(stateCode, v(['state_name'])));
        if (_state != null) {
          try {
            _cities = (await ref.read(leadApiProvider).cities(stateCode))
                .map(_ch)
                .toList();
          } catch (_) {}
          final cityId = v(['city']);
          if (cityId.isNotEmpty) {
            _city =
                _cities.where((c) => c.id == cityId).firstOrNull ??
                (v(['city_name']).isEmpty
                    ? null
                    : Choice(cityId, v(['city_name'])));
          }
        }
      }
    } catch (_) {}
  }

  Choice? _find(List<LeadChoice> list, Object? id, [Object? name]) {
    for (final c in list) {
      if (_s(id).isNotEmpty && c.id == _s(id)) return _ch(c);
    }
    for (final c in list) {
      if (_s(name).isNotEmpty && c.name == _s(name)) return _ch(c);
    }
    return null;
  }

  Future<void> _prefill(Map<String, dynamic> d, {bool fromLead = false}) async {
    // Keys of the record being read: a lead when creating a visit from it.
    final visitKeys = widget.visit && !fromLead;
    _name.text = _s(d['customer_name'] ?? d['full_name']);
    _phone.text = Validators.localNumber(_s(d['customer_phone']));
    final wa = Validators.localNumber(_s(d['customer_whatsapp']));
    _whatsapp.text = wa.isNotEmpty ? wa : _phone.text;
    if (_codes.contains(_s(d['country_code'])))
      _countryCode = _s(d['country_code']);
    if (_codes.contains(_s(d['country_code_1'])))
      _whatsappCode = _s(d['country_code_1']);
    _description.text = _s(
      visitKeys ? d['visit_description'] : d['lead_description'],
    );
    _remark.text = fromLead ? '' : _s(d['remark']);
    _email.text = _s(d['customer_email_id']);
    _address.text = _s(d['customer_address']);
    _aadhar.text = _s(d['customer_Aadhar']).replaceAll(' ', '');
    _pan.text = _s(d['pan_no']);
    _customerId = _s(d['Customer_Id']).isEmpty ? '0' : _s(d['Customer_Id']);
    _leadId = fromLead
        ? (widget.fromLead ?? '0')
        : widget.visit
        ? (_s(d['lead_id']).isEmpty ? '0' : _s(d['lead_id']))
        : (widget.id ?? '0');
    _source = _find(_lists.sources, d['source_id'], d['source_name']);
    String first(List<String> keys) {
      for (final k in keys) {
        final v = _s(d[k]);
        if (v.isNotEmpty && v != 'null') return v;
      }
      return '';
    }

    final assignId = first([
      'assign_to_id',
      'AssignToId',
      'lead_assign_to',
      'site_visited_by',
    ]);
    final assignName = first([
      'lead_assign_to_name',
      'lead_assign_by_name',
      'visit_assign_by_name',
      'full_name',
      'assign_to_name',
      'site_leaded_by',
    ]);
    // Name first: lead_created_by (what RN uses as the id) is the creator, not always the assignee.
    _assignTo =
        _find(_lists.assignees, null, assignName) ??
        _find(
          _lists.assignees,
          assignId.isNotEmpty ? assignId : first(['lead_created_by']),
        );
    // The dropdown list is paged; keep the stored assignee even when it is not in the first page.
    if (_assignTo == null && assignId.isNotEmpty && assignName.isNotEmpty) {
      _assignTo = Choice(assignId, assignName);
    }
    // Still unknown (name not in the paged list, no id on the record): keep the stored
    // name with the best id we have, so the field is never left empty on edit.
    if (_assignTo == null && assignName.isNotEmpty) {
      final id = assignId.isNotEmpty
          ? assignId
          : first(['lead_created_by', 'created_by', 'user_id']);
      if (id.isNotEmpty) _assignTo = Choice(id, assignName);
    }
    final brokerName = first(['broker', 'broker_name']);
    final brokerId = first(['broker_id']);
    _broker = brokerName.isEmpty && brokerId.isEmpty
        ? null
        : (_lists.brokers.where((b) => b.id == brokerId).map(_ch).firstOrNull ??
              Choice(brokerId, brokerName, {
                'broker_phone': first(['broker_phone']),
                'country_code': first(['broker_country_code']),
              }));
    _budget = _find(_lists.budgets, d['budget_to'], d['budget_to_name']);
    _interested = _find(
      _lists.interestedIn,
      d['interested_in'],
      d['interested_in_name'],
    );
    _profession = _find(
      _lists.professions,
      d['profession_id'],
      d['profession_name'],
    );
    _status = fromLead
        ? null
        : _find(
            widget.visit ? _lists.visitStatuses : _lists.leadStatuses,
            null,
            d['inquiry_status_name'],
          );
    _dob = DateTime.tryParse(_s(d['customer_dob']));
    _anniversary = DateTime.tryParse(_s(d['customer_anni']));
    _followupAt = fromLead ? null : DateTime.tryParse(_s(d['next_follow_dt']));
    final ids = d['projects_ids'];
    final projects = ids is List ? ids : _s(ids).split(',');
    for (final p in projects) {
      if (_s(p).isNotEmpty &&
          (!fromLead || _lists.projects.any((x) => x.id == _s(p)))) {
        _projectIds.add(_s(p));
      }
    }
    if (_projectIds.isEmpty &&
        _s(d['project_id']).isNotEmpty &&
        (!fromLead ||
            _lists.projects.any((x) => x.id == _s(d['project_id'])))) {
      _projectIds.add(_s(d['project_id']));
    }
    final date = DateTime.tryParse(
      _s(visitKeys ? d['visit_date'] : d['lead_date']),
    );
    if (date != null && !fromLead) _date = date;
    final fl = fromLead ? null : d['followup_list'];
    if (fl is List && fl.isNotEmpty && fl.first is Map) {
      _followupId = _s((fl.first as Map)['followup_id']).isEmpty
          ? '0'
          : _s((fl.first as Map)['followup_id']);
    }
    final stateCode = _s(d['state']);
    if (stateCode.isNotEmpty) {
      _state =
          _states.where((s) => s.id == stateCode).firstOrNull ??
          (fromLead ? null : Choice(stateCode, _s(d['state_name'])));
      if (_state != null) {
        try {
          _cities = (await ref.read(leadApiProvider).cities(stateCode))
              .map(_ch)
              .toList();
        } catch (_) {}
        final cityId = _s(d['city']);
        if (cityId.isNotEmpty) {
          _city =
              _cities.where((c) => c.id == cityId).firstOrNull ??
              (fromLead ? null : Choice(cityId, _s(d['city_name'])));
        }
      }
    }
  }

  // ------------------------------------------------------------------- save

  bool get _statusClosed {
    final code = _s(_status?.extra['inquiry_status_code']);
    return code == 'LEAD_CLOSED' || code == 'VISIT_CLOSED';
  }

  /// Mandatory-field message for the given step (0 details, 1 requirement), or null.
  String? _validateStep(int step) {
    final missing = <String>[];
    if (step == 0) {
      if (_name.text.trim().isEmpty) missing.add('name');
      if (_phone.text.trim().isEmpty) missing.add('phone no.');
      if (_source == null) missing.add('source');
      if (_assignTo == null) missing.add('assignee');
    } else if (step == 1) {
      if (widget.visit && _status == null) missing.add('inquiry status');
      if (_status != null && _followupAt == null && !_statusClosed) {
        missing.add('followup date');
      }
      if (_status != null && _remark.text.trim().isEmpty) missing.add('remark');
    }
    if (missing.isNotEmpty) {
      final text = missing.join(', ');
      final msg = missing.length > 1
          ? '$text are mandatory fields!'
          : '$text is a mandatory field!';
      return msg[0].toUpperCase() + msg.substring(1);
    }
    return null;
  }

  String? _validate() {
    final missing = <String>[];
    if (_name.text.trim().isEmpty) missing.add('name');
    if (_phone.text.trim().isEmpty) missing.add('phone no.');
    if (_source == null) missing.add('source');
    if (_assignTo == null) missing.add('assignee');
    if (widget.visit && _status == null) missing.add('inquiry status');
    if (_status != null && _followupAt == null && !_statusClosed) {
      missing.add('followup date');
    }
    if (_status != null && _remark.text.trim().isEmpty) missing.add('remark');
    if (missing.isNotEmpty) {
      final text = missing.join(', ');
      final msg = missing.length > 1
          ? '$text are mandatory fields!'
          : '$text is a mandatory field!';
      return msg[0].toUpperCase() + msg.substring(1);
    }
    return Validators.mobile(
          _phone.text,
          code: _countryCode,
          label: 'Phone no.'.tr,
        ) ??
        Validators.mobile(
          _whatsapp.text,
          code: _whatsappCode,
          label: 'WhatsApp number'.tr,
        ) ??
        Validators.email(_email.text) ??
        Validators.aadhar(_aadhar.text) ??
        Validators.pan(_pan.text);
  }

  String _formatAadhar(String a) => a.length == 12
      ? '${a.substring(0, 4)} ${a.substring(4, 8)} ${a.substring(8)}'
      : a;

  /// Reads the saved record back so later updates reuse its customer and follow-up ids
  /// (otherwise each update would create a second customer / follow-up).
  Future<void> _syncIds() async {
    try {
      final d = await ref
          .read(leadApiProvider)
          .detail(_recordId, visit: widget.visit);
      final cid = _s(d['Customer_Id']);
      if (cid.isNotEmpty && cid != 'null') _customerId = cid;
      final fl = d['followup_list'];
      if (fl is List && fl.isNotEmpty && fl.first is Map) {
        final f = _s((fl.first as Map)['followup_id']);
        if (f.isNotEmpty && f != 'null') _followupId = f;
      }
    } catch (_) {}
  }

  /// Next / stepper: a new lead is saved at the end of every step.
  Future<void> _next() async {
    final stepError = _validateStep(_step);
    if (stepError != null) return toast(context, stepError);
    if (_stepSave && _step < 2) {
      final ok = await _persist(finish: false);
      if (!ok || !mounted) return;
    }
    if (mounted) setState(() => _step += 1);
  }

  Future<void> _save() => _persist(finish: true);

  /// Saves the form. [finish] false keeps the screen open (step save); true closes it.
  Future<bool> _persist({required bool finish}) async {
    // Show a missing-field message on the tab it belongs to, not on the last one.
    for (var step = 0; step < 2; step++) {
      final stepError = _validateStep(step);
      if (stepError != null) {
        setState(() => _step = step);
        toast(context, stepError);
        return false;
      }
    }
    final error = _validate();
    if (error != null) {
      toast(context, error);
      return false;
    }
    setState(() => _saving = true);
    // A lead created by step 1 is completed through the per-step endpoints; the
    // main save only stores name / phone / source / assignee.
    if (_stepSave && _createdId != null && _step >= 1) {
      try {
        final api = ref.read(leadApiProvider);
        final res = _step == 1
            ? await api.saveRequirement(
                visit: widget.visit,
                id: _createdId!,
                budgetId: _budget?.id ?? '',
                projectIds: _projectIds.join(','),
                interestedInId: _interested?.id ?? '',
                statusId: _status?.id ?? '0',
                followupAt: _statusClosed ? null : _followupAt,
                remark: _remark.text.trim(),
                followupId: _followupId,
              )
            : await api.saveCustomerDetail(
                customerId: _customerId,
                dob: _dob,
                email: _email.text.trim(),
                address: _address.text.trim(),
                professionId: _profession?.id ?? '',
                countryCode: _countryCode,
                aadhar: _formatAadhar(_aadhar.text.trim()),
                pan: _pan.text.trim().toUpperCase(),
                anniversary: _anniversary,
                stateCode: _state?.id ?? '',
                cityId: _city?.id ?? '',
                whatsappCode: _whatsappCode,
                broker: _broker?.name ?? '',
                brokerPhone: _s(_broker?.extra['broker_phone']),
                brokerId: _broker?.id ?? '',
              );
        if (!mounted) return false;
        toast(
          context,
          res.message.isEmpty ? (res.ok ? 'Saved' : 'Could not save') : res.message,
        );
        if (!res.ok) return false;
        if (finish) {
          context.pop(true);
        } else {
          await _syncIds();
        }
        return true;
      } catch (e) {
        if (mounted) toast(context, 'Could not save: $e');
        return false;
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
    try {
      final res = await ref
          .read(leadApiProvider)
          .save(
            visit: widget.visit,
            id: _recordId,
            leadId: _leadId,
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            whatsapp: _whatsapp.text.trim(),
            sourceId: _source!.id,
            assignToId: _assignTo!.id,
            budgetId: _budget?.id ?? '',
            projectIds: _projectIds.join(','),
            interestedInId: _interested?.id ?? '',
            statusId: _status?.id ?? '0',
            followupAt: _statusClosed ? null : _followupAt,
            remark: _remark.text.trim(),
            description: _description.text.trim(),
            followupId: _followupId,
            dob: _dob,
            email: _email.text.trim(),
            address: _address.text.trim(),
            professionId: _profession?.id ?? '',
            customerId: _customerId,
            aadhar: _formatAadhar(_aadhar.text.trim()),
            pan: _pan.text.trim().toUpperCase(),
            anniversary: _anniversary,
            stateCode: _state?.id ?? '',
            cityId: _city?.id ?? '',
            countryCode: _countryCode,
            whatsappCode: _whatsappCode,
            date: _date,
            broker: _broker?.name ?? '',
            brokerPhone: _s(_broker?.extra['broker_phone']),
            brokerId: _broker?.id ?? '',
          );
      if (!mounted) return false;
      if (res.ok) {
        if (_stepSave && _createdId == null) {
          _createdId = res.id.isEmpty ? null : res.id;
        }
        var note = res.message.isEmpty ? 'Saved' : res.message;
        if (!finish) {
          if (_stepSave && _createdId == null) {
            // No id came back, so later steps could not update this lead.
            toast(context, note);
            context.pop(true);
            return false;
          }
          await _syncIds();
          if (mounted) toast(context, note);
          return true;
        }
        final visitId = widget.visit ? (_isEdit ? widget.id! : res.id) : '';
        if (_selfie != null && visitId.isNotEmpty) {
          final up = await ref
              .read(leadApiProvider)
              .addVisitSelfie(visitId, _selfie!.path)
              .catchError((_) => false);
          if (!up) note = '$note (selfie upload failed)';
        }
        if (!mounted) return true;
        toast(context, note);
        context.pop(true);
        return true;
      } else {
        toast(context, res.message.isEmpty ? 'Could not save' : res.message);
        return false;
      }
    } on DioException catch (e) {
      final data = e.response?.data;
      final status = e.response?.statusCode;
      AppLog.add(
        'Save failed: $status ${e.type.name} ${data is String && data.length > 300 ? data.substring(0, 300) : data}',
      );
      final reason = data is Map && data['Message'] != null
          ? '${data['Message']}'
          : status != null
          ? 'server error ($status)'
          : e.type == DioExceptionType.connectionError ||
                e.type == DioExceptionType.connectionTimeout
          ? 'no connection to the server'
          : e.type.name;
      if (mounted) toast(context, 'Could not save: $reason');
    } catch (e) {
      if (mounted) toast(context, 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    return false;
  }

  // ----------------------------------------------------------------- widgets

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? type,
    int lines = 1,
    bool required = false,
    IconData? icon,
    List<TextInputFormatter>? formatters,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextField(
      controller: c,
      keyboardType: type,
      maxLines: lines,
      inputFormatters: formatters,
      textCapitalization: type == null && lines == 1
          ? TextCapitalization.words
          : TextCapitalization.sentences,
      decoration: fieldDecoration(label, icon: icon, required: required),
    ),
  );

  Widget _phoneField(
    TextEditingController c,
    String label,
    String code,
    ValueChanged<String> onCode, {
    bool required = false,
  }) => Padding(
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
              required: required,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime> set, {
    DateTime? first,
    DateTime? last,
    bool time = false,
    IconData? icon,
  }) => Padding(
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
          firstDate: first ?? DateTime(1900),
          lastDate: last ?? DateTime.now().add(const Duration(days: 365 * 3)),
        );
        if (d == null || !mounted) return;
        if (!time) return set(d);
        final t = await showTimePicker(
          initialEntryMode: TimePickerEntryMode.dialOnly,
          context: context,
          initialTime: TimeOfDay.fromDateTime(value ?? DateTime.now()),
        );
        if (t != null) set(DateTime(d.year, d.month, d.day, t.hour, t.minute));
      },
      child: InputDecorator(
        decoration: fieldDecoration(label, icon: icon ?? Icons.event_rounded),
        child: Text(
          value == null
              ? 'Select'
              : DateFormat(
                  time ? 'dd/MM/yyyy, hh:mm a' : 'dd/MM/yyyy',
                ).format(value),
        ),
      ),
    ),
  );

  /// A visit made from a lead shows that lead's customer details read-only.
  /// Also read-only when editing a saved lead / visit: customer details are not editable.
  bool get _customerLocked =>
      _isEdit ||
      (widget.visit && (_pickedLead != null || widget.fromLead != null));

  Widget _lock(Widget child) => _customerLocked
      ? AbsorbPointer(child: Opacity(opacity: 0.6, child: child))
      : child;

  bool get _pickLead => widget.visit && !_isEdit && widget.fromLead == null;

  Future<void> _chooseLead() async {
    final api = ref.read(leadApiProvider);
    final picked = await showModalBottomSheet<LeadChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _LeadSearchSheet(api: api),
    );
    if (picked == null || !mounted) return;
    setState(() => _loading = true);
    try {
      _projectIds.clear();
      await _prefill(await api.detail(picked.id, visit: false), fromLead: true);
      _leadId = picked.id;
      _pickedLead = Choice(picked.id, picked.name);
      final cid = _customerId;
      if (cid != '0') await _prefillCustomer(cid);
    } catch (_) {
      if (mounted) toast(context, 'Could not load the lead'.tr);
    }
    if (mounted) setState(() => _loading = false);
  }

  Widget _leadPicker() => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _chooseLead,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Select lead'.tr,
          prefixIcon: Icon(Icons.person_search_rounded, size: 21),
          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
        ),
        child: Text(_pickedLead?.name ?? 'Search and pick a lead (optional)'),
      ),
    ),
  );

  Future<void> _pickSelfie() async {
    final source = await showImageSourceSheet(context);
    if (source == null) return;
    try {
      final f = await ImagePicker().pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 600,
        maxHeight: 600,
      );
      if (f == null || !mounted) return;
      final cropped = await cropPickedImage(
        f.path,
        square: true,
        title: 'Crop selfie'.tr,
      );
      if (cropped != null && mounted) setState(() => _selfie = XFile(cropped));
    } catch (_) {
      if (mounted) toast(context, 'Could not open the camera'.tr);
    }
  }

  /// Selfies already on the visit: tap one to open it full screen (rotate, circle / square).
  Widget _savedSelfies() => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final url in _oldSelfies)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () => showSelfieViewer(context, url),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    url,
                    width: 72,
                    height: 96,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 72,
                      color: Brand.fill,
                      child: const Icon(Icons.broken_image_rounded),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _selfieField() => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _pickSelfie,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Selfie'.tr,
          prefixIcon: Icon(Icons.add_a_photo_rounded, size: 21),
        ),
        child: Row(
          children: [
            if (_selfie != null)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: GestureDetector(
                  onTap: () => showSelfieViewerImage(
                    context,
                    FileImage(File(_selfie!.path)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.file(
                      File(_selfie!.path),
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Text(
                _selfie == null
                    ? 'Add your selfie here'
                    : 'Selfie added (tap to change)',
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _projects() => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final picked = await showMultiChoiceSheet(
          context,
          title: 'Projects'.tr,
          items: [for (final p in _lists.projects) Choice(p.id, p.name)],
          selected: _projectIds,
        );
        if (picked != null) {
          setState(
            () => _projectIds
              ..clear()
              ..addAll(picked),
          );
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Projects'.tr,
          prefixIcon: Icon(Icons.apartment_rounded, size: 21),
          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
        ),
        child: Text(
          _projectIds.isEmpty
              ? 'Select projects'
              : _lists.projects
                    .where((p) => _projectIds.contains(p.id))
                    .map((p) => p.name)
                    .join(', '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );

  Widget _brokerField() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ChoiceField(
          label: 'Broker'.tr,
          icon: Icons.handshake_rounded,
          value: _broker?.name,
          items: _lists.brokers.map(_ch).toList(),
          onSelected: (c) => setState(() => _broker = c),
        ),
      ),
      const SizedBox(width: 8),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: IconButton.filled(
          tooltip: 'Add broker'.tr,
          icon: const Icon(Icons.add_rounded),
          onPressed: _addBroker,
        ),
      ),
    ],
  );

  Future<void> _addBroker() async {
    final res = await showModalBottomSheet<Choice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _BrokerSheet(api: ref.read(leadApiProvider)),
    );
    if (res == null || !mounted) return;
    setState(() {
      _lists = LeadFormLists(
        sources: _lists.sources,
        assignees: _lists.assignees,
        projects: _lists.projects,
        professions: _lists.professions,
        budgets: _lists.budgets,
        interestedIn: _lists.interestedIn,
        leadStatuses: _lists.leadStatuses,
        visitStatuses: _lists.visitStatuses,
        brokers: [LeadChoice(res.id, res.name, res.extra), ..._lists.brokers],
      );
      _broker = res;
    });
  }

  Widget _stepHeader() => FormStepper(
    titles: const ['Details', 'Requirement', 'Customer'],
    current: _step,
    onTap: (i) async {
      for (var s = 0; s < i && s < 2; s++) {
        final error = _validateStep(s);
        if (error != null) {
          setState(() => _step = s);
          return toast(context, error);
        }
      }
      // New lead: leaving a step through the header saves it too.
      if (_stepSave && i > _step && !_saving) {
        if (!await _persist(finish: false) || !mounted) return;
      }
      setState(() => _step = i);
    },
  );

  Widget _stepDetails() => ListView(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
    children: [
      if (_pickLead) _leadPicker(),
      _lock(
        FormSection(
          title: 'Contact'.tr,
          subtitle: 'Who is enquiring?'.tr,
          icon: Icons.person_rounded,
          children: [
            _field(
              _name,
              'Customer name',
              required: true,
              icon: Icons.badge_rounded,
            ),
            _phoneField(
              _phone,
              'Mobile number',
              _countryCode,
              (v) => setState(() => _countryCode = v),
              required: true,
            ),
            _phoneField(
              _whatsapp,
              'WhatsApp number',
              _whatsappCode,
              (v) => setState(() => _whatsappCode = v),
            ),
          ],
        ),
      ),
      FormSection(
        title: widget.visit ? 'Visit info' : 'Lead info',
        subtitle: 'Source, owner and interest'.tr,
        icon: Icons.trending_up_rounded,
        accent: Brand.teal,
        children: [
          ChoiceField(
            label: 'Source'.tr,
            icon: Icons.campaign_rounded,
            required: true,
            value: _source?.name,
            items: _lists.sources.map(_ch).toList(),
            onSelected: (c) => setState(() => _source = c),
          ),
          ChoiceField(
            label: widget.visit ? 'Visit assigned to' : 'Assign to',
            icon: Icons.support_agent_rounded,
            required: true,
            value: _assignTo?.name,
            items: _lists.assignees.map(_ch).toList(),
            onSelected: (c) => setState(() => _assignTo = c),
          ),
          ChoiceField(
            label: 'Budget up to'.tr,
            icon: Icons.currency_rupee_rounded,
            value: _budget?.name,
            items: _lists.budgets.map(_ch).toList(),
            onSelected: (c) => setState(() => _budget = c),
          ),
          _projects(),
          _brokerField(),
          _dateField(
            widget.visit ? 'Visit date' : 'Lead date',
            _date,
            (d) => setState(() => _date = d),
            first: DateTime(2000),
            last: DateTime.now().add(const Duration(days: 30)),
          ),
        ],
      ),
    ],
  );

  Widget _stepRequirement() => ListView(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
    children: [
      FormSection(
        title: 'Requirement'.tr,
        subtitle: 'What are they looking for?'.tr,
        icon: Icons.home_work_rounded,
        children: [
          ChoiceField(
            label: 'Interested in'.tr,
            icon: Icons.favorite_rounded,
            value: _interested?.name,
            items: _lists.interestedIn.map(_ch).toList(),
            onSelected: (c) => setState(() => _interested = c),
          ),
          _field(
            _description,
            widget.visit ? 'Visit description' : 'Lead description',
            lines: 3,
            icon: Icons.notes_rounded,
          ),
          if (widget.visit) _selfieField(),
          if (widget.visit && _oldSelfies.isNotEmpty) _savedSelfies(),
        ],
      ),
      FormSection(
        title: 'Follow-up'.tr,
        subtitle: 'Status and next action'.tr,
        icon: Icons.alarm_on_rounded,
        accent: Brand.amber,
        children: [
          ChoiceField(
            label: 'Inquiry status'.tr,
            icon: Icons.flag_rounded,
            value: _status?.name,
            items: (widget.visit ? _lists.visitStatuses : _lists.leadStatuses)
                .map(_ch)
                .toList(),
            onSelected: (c) => setState(() {
              _status = c;
              if (_statusClosed) _followupAt = null;
            }),
          ),
          if (!_statusClosed)
            _dateField(
              'Next follow-up',
              _followupAt,
              (d) => setState(() => _followupAt = d),
              first: DateTime.now(),
              time: true,
              icon: Icons.schedule_rounded,
            ),
          _field(
            _remark,
            'Follow-up remark',
            lines: 2,
            icon: Icons.edit_note_rounded,
          ),
        ],
      ),
    ],
  );

  Widget _stepCustomer() => ListView(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
    children: [
      _lock(
        FormSection(
          title: 'Personal'.tr,
          subtitle: 'Optional customer details'.tr,
          icon: Icons.cake_rounded,
          accent: Brand.rose,
          children: [
            _dateField(
              'Date of birth',
              _dob,
              (d) => setState(() {
                _dob = d;
                if (_anniversary != null && _anniversary!.isBefore(d)) {
                  _anniversary = null;
                }
              }),
              first: DateTime(1900),
              last: DateTime.now(),
              icon: Icons.cake_rounded,
            ),
            _dateField(
              'Anniversary',
              _anniversary,
              (d) => setState(() => _anniversary = d),
              first: _dob ?? DateTime(1900),
              last: DateTime.now(),
              icon: Icons.favorite_rounded,
            ),
            _field(
              _email,
              'Email',
              type: TextInputType.emailAddress,
              icon: Icons.mail_rounded,
            ),
            ChoiceField(
              label: 'Profession'.tr,
              icon: Icons.work_rounded,
              value: _profession?.name,
              items: _lists.professions.map(_ch).toList(),
              onSelected: (c) => setState(() => _profession = c),
            ),
          ],
        ),
      ),
      _lock(
        FormSection(
          title: 'Address & KYC'.tr,
          icon: Icons.location_on_rounded,
          accent: Brand.blue,
          children: [
            _field(_address, 'Address', lines: 2, icon: Icons.home_rounded),
            ChoiceField(
              label: 'State'.tr,
              icon: Icons.map_rounded,
              value: _state?.name,
              items: _states,
              onSelected: (c) async {
                setState(() {
                  _state = c;
                  _city = null;
                  _cities = [];
                });
                try {
                  final cities = await ref.read(leadApiProvider).cities(c.id);
                  if (mounted)
                    setState(() => _cities = cities.map(_ch).toList());
                } catch (_) {}
              },
            ),
            ChoiceField(
              label: 'City'.tr,
              icon: Icons.location_city_rounded,
              value: _city?.name,
              items: _cities,
              enabled: _state != null,
              onSelected: (c) => setState(() => _city = c),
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
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final title = widget.visit
        ? (_isEdit ? 'Edit Site Visit' : 'Create Site Visit')
        : (_isEdit ? 'Edit Lead' : 'Create Lead');
    final last = _step == 2;
    return PopScope(
      // Once a new lead was saved by step 1, leaving must refresh the list.
      canPop: _createdId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(true);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        bottomNavigationBar: _loading
            ? null
            : FormActionBar(
                primaryLabel: last ? 'Save' : 'Next',
                primaryIcon: last
                    ? Icons.check_rounded
                    : Icons.arrow_forward_rounded,
                busy: _saving,
                onBack: _step == 0 ? null : () => setState(() => _step -= 1),
                onPrimary: last ? _save : _next,
                // Second form can be saved on its own; the customer step is optional.
                onSecondary: _step == 1 ? _save : null,
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _stepHeader(),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: KeyedSubtree(
                        key: ValueKey(_step),
                        child: switch (_step) {
                          0 => _stepDetails(),
                          1 => _stepRequirement(),
                          _ => _stepCustomer(),
                        },
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Searchable list of leads for a new site visit (`api/getDDlist/lead`).
class _LeadSearchSheet extends StatefulWidget {
  const _LeadSearchSheet({required this.api});
  final LeadApi api;

  @override
  State<_LeadSearchSheet> createState() => _LeadSearchSheetState();
}

class _LeadSearchSheetState extends State<_LeadSearchSheet> {
  final _q = TextEditingController();
  List<LeadChoice> _rows = [];
  bool _busy = false;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search(String text) async {
    final gen = ++_gen;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (gen != _gen) return;
    try {
      var rows = await widget.api.leadDropdown(text.trim());
      // The server ignores `search` and returns every lead, so filter here too.
      final q = text.trim().toLowerCase();
      if (q.isNotEmpty) {
        rows = rows.where((r) => r.name.toLowerCase().contains(q)).toList();
      }
      if (mounted && gen == _gen) setState(() => _rows = rows);
    } catch (_) {
      if (mounted && gen == _gen) setState(() => _rows = []);
    }
    if (mounted && gen == _gen) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _q,
                autofocus: true,
                onChanged: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: _search,
                decoration: InputDecoration(
                  hintText: 'Search lead by name or phone'.tr,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.search_rounded),
                    onPressed: () => _search(_q.text),
                  ),
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _rows.isEmpty && !_busy
                  ? Center(child: Text('No lead found'.tr))
                  : ListView.builder(
                      itemCount: _rows.length,
                      itemBuilder: (_, i) => ListTile(
                        title: Text(_rows[i].name),
                        onTap: () => Navigator.pop(context, _rows[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Add-broker form (name, two phones, company), as the RN Add Broker sheet.
class _BrokerSheet extends StatefulWidget {
  const _BrokerSheet({required this.api});

  final LeadApi api;

  @override
  State<_BrokerSheet> createState() => _BrokerSheetState();
}

class _BrokerSheetState extends State<_BrokerSheet> {
  final _name = TextEditingController();
  final _phone1 = TextEditingController();
  final _phone2 = TextEditingController();
  final _company = TextEditingController();
  String _code1 = '+91';
  String _code2 = '+91';
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone1.dispose();
    _phone2.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final p1 = _phone1.text.trim();
    if (name.isEmpty || p1.isEmpty) {
      return toast(context, 'Please fill all the mandatory field!'.tr);
    }
    final bad =
        Validators.mobile(p1, code: _code1, label: 'Phone no.'.tr) ??
        (_phone2.text.trim().isEmpty
            ? null
            : Validators.mobile(
                _phone2.text.trim(),
                code: _code2,
                label: 'Phone no. 2'.tr,
              ));
    if (bad != null) return toast(context, bad);
    setState(() => _busy = true);
    try {
      final r = await widget.api.addBroker(
        fullName: name,
        phone1: p1,
        countryCode1: _code1,
        phone2: _phone2.text.trim(),
        countryCode2: _code2,
        company: _company.text.trim().characters.take(20).toString(),
      );
      if (!mounted) return;
      if (!r.ok) {
        setState(() => _busy = false);
        return toast(
          context,
          r.message.isEmpty ? 'Could not add broker' : r.message,
        );
      }
      Navigator.pop(
        context,
        Choice(r.id, name, {'broker_phone': p1, 'country_code': _code1}),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'Could not add broker'.tr);
      }
    }
  }

  Widget _phone(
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
            decoration: fieldDecoration(label, icon: Icons.phone_rounded),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        18,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                gradient: Brand.heroGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.handshake_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Broker'.tr,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const Text(
                          'Name, phone and company',
                          style: TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: fieldDecoration(
                  'Full name',
                  icon: Icons.badge_rounded,
                  required: true,
                ),
              ),
            ),
            _phone(
              _phone1,
              'Phone number',
              _code1,
              (v) => setState(() => _code1 = v),
            ),
            _phone(
              _phone2,
              'Alternate phone',
              _code2,
              (v) => setState(() => _code2 = v),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: TextField(
                controller: _company,
                textCapitalization: TextCapitalization.words,
                // The server stores at most 20 characters (RN limits it the same way).
                inputFormatters: [LengthLimitingTextInputFormatter(20)],
                decoration: fieldDecoration(
                  'Company name',
                  icon: Icons.business_rounded,
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('Submit'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
