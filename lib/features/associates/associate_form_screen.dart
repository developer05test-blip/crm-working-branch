import '../../core/api_client.dart' show networkMessage;
import '../../core/crop_image.dart';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/app_log.dart';
import '../../core/file_opener.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../common/modules_repository.dart';
import 'choice_picker.dart';
import '../../core/validators.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

final _emailRe = RegExp(r'^\w+([\.-]?\w+)*@\w+([\.-]?\w+)*(\.\w{2,3})+$');
final _panRe = RegExp(r'^[A-Za-z]{5}[0-9]{4}[A-Za-z]$');
final _accRe = RegExp(r'^[0-9]{9,18}$');
final _ifscRe = RegExp(r'^[A-Za-z]{4}[a-zA-Z0-9]{7}$');

/// Add / edit associate in three steps: personal, nominee, documents.
/// Steps 2 and 3 unlock once step 1 is saved, same as the RN app.
class AssociateFormScreen extends ConsumerStatefulWidget {
  const AssociateFormScreen({super.key, this.associateId});

  final String? associateId;

  @override
  ConsumerState<AssociateFormScreen> createState() =>
      _AssociateFormScreenState();
}

class _AssociateFormScreenState extends ConsumerState<AssociateFormScreen> {
  int _step = 0;
  String _id = '0';
  bool _loading = true;
  bool _busy = false;
  AssociateFormLists _lists = AssociateFormLists();
  List<Choice> _states = [];
  List<Choice> _cities = [];

  // personal
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _commission = TextEditingController();
  final _father = TextEditingController();
  final _email = TextEditingController();
  final _quali = TextEditingController();
  final _aadhar = TextEditingController();
  final _pan = TextEditingController();
  final _reraNo = TextEditingController();
  final _reraApp = TextEditingController();
  final _address = TextEditingController();
  String _countryCode = '+91';
  String _countryCode1 = '+91';
  DateTime? _dob;
  DateTime? _anniversary;
  Choice? _designation;
  Choice? _role;
  Choice? _state;
  Choice? _city;
  String _sponsorId = '';
  String _sponsorName = '';
  String _sponsorCommission = '';
  String _sponsorRole = '';
  String _photoFile = '';
  String? _photoLocalPath;
  // The associate whose own record is open can't change designation/role.
  bool _lockedProfile = false;
  String _ownMysponsorId = '';

  // nominee
  final _nomineeName = TextEditingController();
  final _nomineePhone = TextEditingController();
  final _accName = TextEditingController();
  final _accNo = TextEditingController();
  final _ifsc = TextEditingController();
  final _bankAddress = TextEditingController();
  Choice? _relation;
  Choice? _bank;

  // documents
  final _docDescription = TextEditingController();
  Choice? _docType;
  List<AssociateDocument> _docs = [];

  bool get _isEdit => widget.associateId != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final repo = ref.read(associateRepositoryProvider);
    final session = ref.read(sessionProvider)!;
    try {
      _lists = await repo.formLists();
    } catch (_) {}
    try {
      _states = await repo.states();
    } catch (_) {}
    try {
      final me = await repo.detail(session.userId);
      _ownMysponsorId = _s(me['mysponsor_id']);
      if (_isEdit) {
        await _loadAssociate(widget.associateId!);
      } else {
        // New associates default to the logged-in user as sponsor.
        _sponsorName = _s(me['full_name']);
        _sponsorCommission = _s(me['comm_perc']);
        _sponsorId = _s(me['mysponsor_id']);
        _sponsorRole = _s(me['role_title']);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadAssociate(String id) async {
    final repo = ref.read(associateRepositoryProvider);
    final d = await repo.detail(id);
    if (d.isEmpty) return;
    _id = _s(d['id']).isEmpty ? id : _s(d['id']);
    _lockedProfile =
        _ownMysponsorId.isNotEmpty && _ownMysponsorId == _s(d['mysponsor_id']);
    _name.text = _s(d['full_name']);
    _phone.text = _s(d['phone1']);
    _whatsapp.text = _s(d['phone2']);
    if (_s(d['country_code']).isNotEmpty) _countryCode = _s(d['country_code']);
    if (_s(d['country_code_1']).isNotEmpty)
      _countryCode1 = _s(d['country_code_1']);
    _commission.text = _s(d['comm_perc']);
    _father.text = _s(d['father_name']);
    _email.text = _s(d['email_id']);
    _quali.text = _s(d['qualification']);
    _aadhar.text = Validators.digits(_s(d['aadhar']));
    _pan.text = _s(d['pan_no']);
    _reraNo.text = _s(d['rera_no']);
    _reraApp.text = _s(d['rera_application']);
    _address.text = _s(d['address']);
    _dob = DateTime.tryParse(_s(d['dob']));
    _anniversary = DateTime.tryParse(_s(d['anniversary']));
    if (_s(d['applicant_designation_id']).isNotEmpty) {
      _designation = Choice(
        _s(d['applicant_designation_id']),
        _s(d['applicant_designation_name']),
      );
    }
    if (_s(d['role_id']).isNotEmpty) {
      _role = Choice(_s(d['role_id']), _s(d['role_title']));
    }
    _sponsorId = _s(d['sponsor_mysponsor_id']);
    _sponsorName = _s(d['sponsor_name']);
    _sponsorCommission = _s(d['sponsor_comm_perc']);
    _sponsorRole = _s(d['sponsor_designation_name']);
    _photoFile = _s(d['id_proof']);
    if (_s(d['state_code']).isNotEmpty) {
      _state = Choice(_s(d['state_code']), _s(d['state_name']));
      try {
        _cities = await repo.cities(_state!.id);
      } catch (_) {}
    }
    if (_s(d['city_id']).isNotEmpty) {
      _city = Choice(_s(d['city_id']), _s(d['city_name']));
    }
    _nomineeName.text = _s(d['nominee_name']);
    _nomineePhone.text = _s(d['nominee_phone']);
    _accName.text = _s(d['account_name']);
    _accNo.text = _s(d['account_no']);
    _ifsc.text = _s(d['ifsc_code']);
    _bankAddress.text = _s(d['bank_address']);
    if (_s(d['nominee_relation']).isNotEmpty) {
      _relation = Choice('', _s(d['nominee_relation']));
    }
    if (_s(d['bank_id']).isNotEmpty && _s(d['bank_id']) != '0') {
      _bank = Choice(_s(d['bank_id']), _s(d['bank_name']));
    }
  }

  Future<void> _loadDocuments() async {
    try {
      final docs = await ref.read(associateRepositoryProvider).documents(_id);
      if (mounted) setState(() => _docs = docs);
    } catch (_) {}
  }

  // ------------------------------------------------------------------ step 1

  String? _validatePersonal() {
    if (_name.text.trim().isEmpty) return 'Please enter name';
    if (_phone.text.trim().length != 10) return 'Please enter phone no.';
    final commission = double.tryParse(_commission.text.trim());
    final sponsorCommission = double.tryParse(_sponsorCommission) ?? 0;
    if (commission != null && sponsorCommission < commission) {
      return 'Commission should not be greater than sponsor!';
    }
    if (commission == null || commission < 0) return 'Please enter commission';
    if (_designation == null) return 'Please select designation';
    if (_role == null) return 'Please select role';
    if (_dob == null) return 'Please select Birth Date';
    if (!_emailRe.hasMatch(_email.text.trim()))
      return 'Please enter valid email';
    if (_sponsorId.isEmpty) return 'Please enter sponser by';
    final aadharError = Validators.aadhar(_aadhar.text);
    if (aadharError != null) return aadharError;
    final pan = _pan.text.trim();
    if (pan.isNotEmpty && !_panRe.hasMatch(pan)) {
      return 'Please enter valid PAN no.';
    }
    return null;
  }

  Future<void> _savePersonal() async {
    final error = _validatePersonal();
    if (error != null) return toast(context, error);
    setState(() => _busy = true);
    final f = DateFormat('yyyy-MM-dd');
    try {
      final saved = await ref.read(associateRepositoryProvider).savePersonal({
        'profilephoto': _photoFile,
        'MobileNo': _phone.text.trim(),
        'country_code': _countryCode,
        'country_code_1': _countryCode1,
        'DesignationId': _designation!.id,
        'EmailId': _email.text.trim(),
        'WhatsappNo': _whatsapp.text.trim(),
        'Address': _address.text.trim(),
        'Commission': _commission.text.trim(),
        'AssociateId': _id,
        'RoleId': _role!.id,
        'SponsorId': _sponsorId,
        'sponsor_name': _sponsorName,
        'AssociateName': _name.text.trim(),
        'RecordSource': 1,
        'DateofBirth': f.format(_dob!),
        'FatherName': _father.text.trim(),
        'aadhar': Validators.digits(_aadhar.text),
        'rera_no': _reraNo.text.trim(),
        'rera_application': _reraApp.text.trim(),
        'pan_no': _pan.text.trim(),
        'state_code': _state?.id ?? '',
        'city_id': _city?.id ?? '',
        'anniversary': _anniversary == null ? '' : f.format(_anniversary!),
        'qualification': _quali.text.trim(),
      });
      if (!mounted) return;
      if (_s(saved['user_status']) == '0') {
        // Needs approval before the remaining steps are available.
        toast(context, 'successfully request send for approval !'.tr);
        context.pop(true);
        return;
      }
      _id = _s(saved['id']);
      // The record is already saved; reloading it only pre-fills the next steps, so a
      // failure here must not keep the user on this step.
      try {
        await _loadAssociate(_id);
      } catch (e) {
        debugPrint('associate reload failed: $e');
      }
      if (mounted) setState(() => _step = 1);
    } on ApiResult catch (e) {
      if (mounted)
        toast(context, e.message.isEmpty ? 'Could not save' : e.message);
    } catch (e) {
      if (mounted) toast(context, 'Could not save: ${_errorText(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Shows the server's own message when the request fails, instead of a generic one.
  String _errorText(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['Message'] != null) return '${data['Message']}';
      return e.response?.statusCode != null
          ? 'server error ${e.response!.statusCode}'
          : 'network error';
    }
    return '$e';
  }

  Future<void> _pickPhoto(ImageSource source) async {
    XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 600,
        maxHeight: 600,
      );
    } catch (_) {
      if (mounted) toast(context, 'Could not open the picker'.tr);
      return;
    }
    if (file == null) return;
    final photoPath = await cropPickedImage(
      file.path,
      square: true,
      title: 'Crop photo'.tr,
    );
    if (photoPath == null || !mounted) return;
    setState(() => _photoLocalPath = photoPath);
    try {
      final up = await ref
          .read(apiProvider)
          .upload('api/V1/associate/upload', photoPath);
      final name = up['Result'] is Map ? up['Result']['FileName'] : null;
      if (name != null) {
        setState(() => _photoFile = '$name');
      } else if (mounted) {
        toast(context, 'Photo upload failed'.tr);
      }
    } catch (e) {
      // Keep the form usable: the photo is optional, so save can still go ahead without it.
      if (mounted)
        toast(context, 'Photo upload failed, you can still save without it'.tr);
    }
  }

  // ------------------------------------------------------------------ step 2

  Future<void> _saveNominee() async {
    if (_nomineeName.text.trim().isNotEmpty && _relation == null) {
      return toast(context, 'Please select relation with nominee.'.tr);
    }
    final hasBank = _bank != null;
    if (hasBank && !_accRe.hasMatch(_accNo.text.trim())) {
      return toast(context, 'Please enter valid account no.'.tr);
    }
    if (hasBank && !_ifscRe.hasMatch(_ifsc.text.trim())) {
      return toast(context, 'Please enter valid IFSC Code.'.tr);
    }
    if (hasBank && _bankAddress.text.trim().isEmpty) {
      return toast(context, 'Please enter address.'.tr);
    }
    if (_busy) return;
    setState(() => _busy = true);
    final ApiResult res;
    try {
      res = await ref
        .read(associateRepositoryProvider)
        .saveNominee(
          associateId: _id,
          nomineeName: _nomineeName.text.trim(),
          relation: _relation?.name ?? '',
          nomineePhone: _nomineePhone.text.trim(),
          bankId: _bank?.id ?? '',
          accountNo: _accNo.text.trim(),
          accountName: _accName.text.trim(),
          ifsc: _ifsc.text.trim(),
          bankAddress: _bankAddress.text.trim(),
          bankName: _bank?.name ?? '',
        )
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      if (mounted) toast(context, networkMessage(e));
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    if (res.ok) {
      await _loadDocuments();
      if (mounted) setState(() => _step = 2);
    } else {
      toast(context, res.message.isEmpty ? 'Could not save' : res.message);
    }
  }

  // ------------------------------------------------------------------ step 3

  Future<void> _addDocument(ImageSource source) async {
    if (_docType == null) {
      return toast(context, 'Please select document type!'.tr);
    }
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (file == null) return;
    final docPath = await cropPickedImage(file.path, title: 'Crop document'.tr);
    if (docPath == null || !mounted) return;
    await _uploadDocument(docPath);
  }

  /// PDF from the phone's storage (no crop step).
  Future<void> _addFile() async {
    if (_docType == null) {
      return toast(context, 'Please select document type!'.tr);
    }
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null || !mounted) return;
    await _uploadDocument(path);
  }

  Future<void> _uploadDocument(String docPath) async {
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(associateRepositoryProvider)
          .addDocument(
            associateId: _id,
            docTypeId: _docType!.id,
            description: _docDescription.text.trim(),
            filePath: docPath,
          );
      if (!mounted) return;
      toast(
        context,
        res.ok
            ? 'Document added'
            : (res.message.isEmpty ? 'Failed' : res.message),
      );
      if (res.ok) {
        _docDescription.clear();
        setState(() => _docType = null);
        await _loadDocuments();
      }
    } catch (e) {
      AppLog.add('Document upload failed: $e');
      if (mounted) toast(context, 'Upload failed'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// View in the phone's own app, or download and share / save.
  void _openDocument(AssociateDocument d) {
    final base = ref.read(sessionProvider)?.baseUrl;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: Text('View'.tr),
              onTap: () {
                Navigator.pop(ctx);
                viewFile(context, d.url, baseUrl: base);
              },
            ),
            ListTile(
              leading: const Icon(Icons.download_rounded),
              title: Text('Download / Share'.tr),
              onTap: () {
                Navigator.pop(ctx);
                downloadFile(
                  context,
                  d.url,
                  baseUrl: base,
                  name: d.title.isEmpty ? 'document' : d.title,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteDocument(AssociateDocument d) async {
    if (!await confirm(
          context,
          'Are you sure you want to delete this document?',
        ) ||
        !mounted) {
      return;
    }
    final res = await ref
        .read(associateRepositoryProvider)
        .deleteDocument(d.id);
    if (!mounted) return;
    if (res.ok) {
      await _loadDocuments();
    } else {
      toast(context, res.message.isEmpty ? 'Failed' : res.message);
    }
  }

  void _finish() {
    if (_docType != null || _docDescription.text.trim().isNotEmpty) {
      return toast(context, 'Please fill all the fields'.tr);
    }
    toast(
      context,
      _isEdit
          ? 'Associate update successfully!'
          : 'Associate create successfully!',
    );
    context.pop(true);
  }

  // ---------------------------------------------------------------- widgets

  Widget _field(
    TextEditingController c,
    String label, {
    TextInputType? type,
    int lines = 1,
    bool required = false,
    bool enabled = true,
    List<TextInputFormatter>? formatters,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextField(
      controller: c,
      keyboardType: type,
      maxLines: lines,
      enabled: enabled,
      inputFormatters: formatters,
      decoration: fieldDecoration(label, required: required),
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
            maxLength: 10,
            decoration: InputDecoration(
              labelText: required ? '$label *' : label,
              counterText: '',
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
    bool required = false,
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
          initialDate: value ?? DateTime(1995),
          firstDate: DateTime(1900),
          lastDate: DateTime.now(),
        );
        if (d != null) set(d);
      },
      child: InputDecorator(
        decoration: fieldDecoration(
          label,
          icon: Icons.event_rounded,
          required: required,
        ),
        child: Text(
          value == null
              ? 'Select date'
              : DateFormat('dd/MM/yyyy').format(value),
        ),
      ),
    ),
  );

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: Brand.ink,
      ),
    ),
  );

  Widget _stepHeader() => FormStepper(
    titles: const ['Personal', 'Nominee', 'Documents'],
    current: _step,
    onTap: (i) {
      if (i == 0 || _id != '0') {
        if (i == 2) _loadDocuments();
        setState(() => _step = i);
      } else {
        toast(context, 'Please fill first form!'.tr);
      }
    },
  );

  Widget _primary(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 24),
    child: GradientButton(
      label: label,
      icon: Icons.arrow_forward_rounded,
      busy: _busy,
      onPressed: onTap,
    ),
  );

  Widget _personal() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: GestureDetector(
            onTap: () => showModalBottomSheet(
              context: context,
              builder: (_) => SafeArea(
                child: Wrap(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.photo_library_rounded),
                      title: Text('From gallery'.tr),
                      onTap: () {
                        Navigator.pop(context);
                        _pickPhoto(ImageSource.gallery);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.photo_camera_rounded),
                      title: Text('Take photo'.tr),
                      onTap: () {
                        Navigator.pop(context);
                        _pickPhoto(ImageSource.camera);
                      },
                    ),
                  ],
                ),
              ),
            ),
            child: CircleAvatar(
              radius: 44,
              backgroundColor: Brand.violet.withValues(alpha: 0.12),
              backgroundImage: _photoLocalPath == null
                  ? null
                  : FileImage(File(_photoLocalPath!)),
              child: _photoLocalPath == null
                  ? Icon(
                      Icons.add_a_photo_rounded,
                      color: Brand.violet,
                      size: 32,
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _field(_name, 'Full name', required: true),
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
          _countryCode1,
          (v) => setState(() => _countryCode1 = v),
        ),
        _field(
          _commission,
          'Commission',
          type: TextInputType.number,
          required: true,
          enabled: !_lockedProfile,
        ),
        ChoiceField(
          label: 'Designation'.tr,
          required: true,
          value: _designation?.name,
          items: _lists.designations,
          enabled: !_lockedProfile,
          onSelected: (c) => setState(() => _designation = c),
        ),
        ChoiceField(
          label: 'Role'.tr,
          required: true,
          value: _role?.name,
          items: _lists.roles,
          enabled: !_lockedProfile,
          onSelected: (c) => setState(() => _role = c),
        ),
        _field(_father, 'Father name'),
        _dateField(
          'Date of birth',
          _dob,
          (d) => setState(() => _dob = d),
          required: true,
        ),
        _dateField(
          'Anniversary',
          _anniversary,
          (d) => setState(() => _anniversary = d),
        ),
        _field(
          _email,
          'Email',
          type: TextInputType.emailAddress,
          required: true,
        ),
        _field(_quali, 'Qualification'),
        _field(
          _aadhar,
          'Aadhar number',
          type: TextInputType.number,
          formatters: Validators.aadharFormat(),
        ),
        _field(_pan, 'PAN number', formatters: Validators.panFormat()),
        _field(_reraNo, 'RERA number'),
        _field(_reraApp, 'RERA application'),
        _field(_address, 'Address', lines: 2),
        ChoiceField(
          label: 'State'.tr,
          value: _state?.name,
          items: _states,
          onSelected: (c) async {
            setState(() {
              _state = c;
              _city = null;
              _cities = [];
            });
            try {
              final cities = await ref
                  .read(associateRepositoryProvider)
                  .cities(c.id);
              if (mounted) setState(() => _cities = cities);
            } catch (_) {}
          },
        ),
        ChoiceField(
          label: 'City'.tr,
          value: _city?.name,
          items: _cities,
          enabled: _state != null,
          onSelected: (c) => setState(() => _city = c),
        ),
        _section('Sponsor details'),
        ChoiceField(
          label: 'Sponsor by'.tr,
          required: true,
          value: _sponsorName,
          items: _lists.sponsors,
          onSearch: (text) async =>
              (await ref
                      .read(associateRepositoryProvider)
                      .formLists(search: text))
                  .sponsors,
          onSelected: (c) => setState(() {
            _sponsorId = c.id;
            _sponsorName = c.name;
            _sponsorCommission = _s(c.extra['Commission']);
            _sponsorRole = _s(c.extra['role_name']);
          }),
        ),
        if (_sponsorCommission.isNotEmpty)
          Text('Sponsor commission: $_sponsorCommission'),
        if (_sponsorRole.isNotEmpty) Text('Sponsor designation: $_sponsorRole'),
        _primary('Next', _savePersonal),
      ],
    );
  }

  Widget _nominee() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section('Nominee'),
        _field(_nomineeName, 'Full name'),
        ChoiceField(
          label: 'Relation'.tr,
          value: _relation?.name,
          items: _lists.relations,
          onSelected: (c) => setState(() => _relation = c),
        ),
        _field(
          _nomineePhone,
          'Nominee mobile number',
          type: TextInputType.phone,
        ),
        _section('Bank details (optional)'),
        ChoiceField(
          label: 'Bank'.tr,
          value: _bank?.name,
          items: _lists.banks,
          onSelected: (c) => setState(() => _bank = c),
        ),
        _field(_accName, 'A/C holder name'),
        _field(_accNo, 'Account number', type: TextInputType.number),
        _field(_ifsc, 'IFSC code'),
        _field(_bankAddress, 'Bank address', lines: 2),
        _primary('Next', _saveNominee),
      ],
    );
  }

  Widget _uploadButton(IconData icon, String label, VoidCallback onTap) =>
      OutlinedButton(
        onPressed: _busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            const SizedBox(height: 4),
            Text(label.tr, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      );

  Widget _documents() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section('Upload documents'),
        ChoiceField(
          label: 'Document type'.tr,
          value: _docType?.name,
          items: _lists.documentTypes,
          onSelected: (c) => setState(() => _docType = c),
        ),
        _field(_docDescription, 'Description', lines: 2),
        Row(
          children: [
            Expanded(
              child: _uploadButton(
                Icons.photo_library_rounded,
                'Gallery',
                () => _addDocument(ImageSource.gallery),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _uploadButton(
                Icons.photo_camera_rounded,
                'Camera',
                () => _addDocument(ImageSource.camera),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _uploadButton(
                Icons.picture_as_pdf_rounded,
                'PDF',
                _addFile,
              ),
            ),
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        const SizedBox(height: 16),
        for (final d in _docs)
          Card(
            child: ListTile(
              onTap: d.url.isEmpty ? null : () => _openDocument(d),
              leading: Icon(switch (fileKindOf(d.url)) {
                FileKind.pdf => Icons.picture_as_pdf_rounded,
                FileKind.video => Icons.videocam_rounded,
                FileKind.image => Icons.image_rounded,
                FileKind.other => Icons.description_rounded,
              }, color: Brand.violet),
              title: Text(d.title.isEmpty ? 'Document' : d.title),
              subtitle: d.description.isEmpty ? null : Text(d.description),
              trailing: IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Brand.rose,
                ),
                onPressed: () => _deleteDocument(d),
              ),
            ),
          ),
        _primary('Submit', _finish),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEdit ? 'Edit Associate' : 'Create Associate',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _stepHeader(),
                Expanded(
                  child: switch (_step) {
                    0 => _personal(),
                    1 => _nominee(),
                    _ => _documents(),
                  },
                ),
              ],
            ),
    );
  }
}
