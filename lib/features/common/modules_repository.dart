import '../../core/app_log.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/api_client.dart';
import '../leads/leads_repository.dart';
import 'list_filter.dart';

/// Pulls a row list out of either `Result` (classic API) or `Respdata` (paged API).
List<Map<String, dynamic>> extractAnyRows(Map<String, dynamic> json) {
  dynamic data = json['Result'] ?? json['Respdata'];
  if (data is Map) {
    data = data['Data'] ?? data['Table'] ?? data['Details'] ?? data['List'];
  }
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  return extractRows(json);
}

class ApiResult {
  ApiResult(this.ok, this.message, [this.id = '']);
  final bool ok;
  final String message;

  /// Id of the record the server created (visit / lead), when it returns one.
  final String id;
}

String _plainMessage(Object? m) {
  final s = m?.toString() ?? '';
  // The server sometimes returns validation errors as an HTML table.
  return s
      .replaceAll(RegExp(r'</tr>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</t[hd]>', caseSensitive: false), ' | ')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .trim();
}

// ---------------------------------------------------------------- customers

class CustomerRepository {
  CustomerRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  Future<List<Map<String, dynamic>>> list({
    int start = 0,
    int pageSize = 20,
    String search = '',
    ListFilter? filter,
  }) async {
    final json = await api.post(
      'api/customer/mobile?offset=$start&pagesize=$pageSize',
      {
        'SearchText': search,
        'AssociateId': filter?.ids(F.createdBy) ?? '', // JJ20261023
        'ProfessionId': filter?.ids(F.profession) ?? '',
        'RegisterDate': filter?.from ?? '',
        'RegisterToDate': filter?.to ?? '',
      },
    );
    final r = json['Result'];
    if (r is Map) {
      // Which row actions the signed-in user has (RN: Add / Edit / Delete / AddLead).
      permission = {
        for (final k in const ['Add', 'Edit', 'Delete', 'AddLead'])
          k: r[k] == true || r[k] == 1,
      };
    }
    return extractAnyRows(json);
  }

  /// Row-action permissions from the latest list response; empty until one arrives.
  Map<String, bool> permission = {};

  Future<Map<String, dynamic>> detail(String customerId) async {
    final json = await api.get('api/customer/$customerId/$userId');
    final r = json['Result'];
    if (r is List && r.isNotEmpty && r.first is Map) {
      return Map<String, dynamic>.from(r.first as Map);
    }
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Professions come from the shared dropdown API; the key name is matched loosely.
  Future<List<({String id, String name})>> professions() async {
    final json = await api.post('api/Comman/GetDropDown', {
      'UserID': userId,
      'CompanyID': companyId,
      'DropDownType': '5|6|8',
      'PreOffset': 0,
      'NextOffset': 40,
      'SearchText': '',
      'type': '',
    }, ios: true);
    final data = json['Respdata'];
    if (data is! Map) return const [];
    final key = data.keys.cast<String>().firstWhere(
      (k) => k.toLowerCase().contains('profession'),
      orElse: () => '',
    );
    final raw = key.isEmpty ? null : data[key];
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) {
      final id = e['master_id'] ?? e['profession_id'] ?? e['id'];
      final name = e['master_name'] ?? e['profession_name'] ?? e['name'];
      return (id: '$id', name: '$name');
    }).toList();
  }

  Future<ApiResult> save({
    String id = '0',
    required String name,
    required String phone,
    String whatsapp = '',
    String fatherName = '',
    String dob = '',
    String professionId = '',
    String address = '',
    String email = '',
    String aadhar = '',
    String pan = '',
    String anniversary = '',
    String remark = '',
    String countryCode = '+91',
    String whatsappCountryCode = '+91',
    String stateCode = '',
    String cityId = '',
  }) async {
    final json = await api.post('api/user', {
      'company_id': companyId,
      'role_id': 99,
      'id': id,
      'full_name': name,
      'phone1': phone,
      'phone2': whatsapp,
      'father_name': fatherName,
      'dob': dob,
      'profession_id': professionId,
      'address': address,
      'email_id': email,
      'created_by': userId,
      'register_date': DateTime.now().toIso8601String(),
      'remark': remark,
      'aadhar': aadhar,
      'pan_no': pan,
      'anniversary': anniversary,
      'country_code': countryCode,
      'country_code_1': whatsappCountryCode,
      'state_code': stateCode,
      'city_id': cityId,
    });
    return ApiResult(
      json['StatusCode'] == 200 && json['Result'] != null,
      _plainMessage(json['Message']),
    );
  }

  Future<ApiResult> delete(String id) async {
    final json = await api.post('api/Deleteuser/$id', {});
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }
}

// --------------------------------------------------------------- associates

class AssociateRepository {
  AssociateRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  /// [status]: 1 = active, 0 = inactive.
  Future<List<Map<String, dynamic>>> list({
    int start = 1,
    int pageSize = 20,
    String search = '',
    int status = 1,
    ListFilter? filter, // JJ20261023
  }) async {
    final fs = filter?.status ?? '';
    final statusValue = fs.isNotEmpty ? (fs == '2' ? '' : fs) : '$status';
    // The iOS endpoint rejects (400) numeric fields sent as strings, and takes the
    // row range (1-20, 21-40, ...) rather than offset + page size, like the RN app.
    final json = await api.post('api/Comman/GetAssociate', {
      'Self': 1,
      'CompanyID': int.tryParse(companyId) ?? companyId,
      'UserID': int.tryParse(userId) ?? userId,
      'PreOffset': start,
      'NextOffset': start + pageSize - 1,
      'SearchText': search,
      'Status': int.tryParse(statusValue) ?? statusValue,
      'Associateid': filter?.ids(F.associate) ?? '',
      'Desination': filter?.ids(F.designation) ?? '',
      'FMDate': filter?.from ?? '',
      'TODate': filter?.to ?? '',
      'Role': filter?.ids(F.role) ?? '',
    }, ios: true);
    return extractAnyRows(json);
  }

  Future<Map<String, dynamic>> detail(String associateId) async {
    final json = await api.get('api/user/$associateId/mobile');
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  Future<ApiResult> setActive(String associateId, bool active) async {
    final json = await api.post('api/ActiveUser', {
      'CompanyId': companyId,
      'ActiveStatus': active ? '1' : '0',
      'AssociateId': associateId,
      'UserId': userId,
    });
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }

  Future<ApiResult> delete(String associateId) async {
    final json = await api.post('api/Deleteuser/$associateId', {});
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }
}

// ------------------------------------------------- associate add/edit form

class Choice {
  Choice(this.id, this.name, [this.extra = const {}]);
  final String id;
  final String name;
  final Map<String, dynamic> extra;
}

class AssociateFormLists {
  AssociateFormLists({
    this.designations = const [],
    this.roles = const [],
    this.relations = const [],
    this.banks = const [],
    this.sponsors = const [],
    this.documentTypes = const [],
  });
  final List<Choice> designations;
  final List<Choice> roles;
  final List<Choice> relations;
  final List<Choice> banks;
  final List<Choice> sponsors;
  final List<Choice> documentTypes;
}

class AssociateDocument {
  AssociateDocument(this.id, this.title, this.description, [this.url = '']);
  final String id;
  final String title;
  final String description;

  /// Link to the uploaded file (`file_url` in the API response).
  final String url;
}

extension AssociateFormApi on AssociateRepository {
  List<Choice> _choices(Object? raw, String idKey, String nameKey) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (e) => Choice(
            '${e[idKey]}',
            '${e[nameKey]}',
            Map<String, dynamic>.from(e),
          ),
        )
        .toList();
  }

  /// Dropdown lists for the form; [search] narrows the sponsor list.
  Future<AssociateFormLists> formLists({String search = ''}) async {
    final json = await api.post('api/Comman/GetDropDown', {
      'UserID': userId,
      'CompanyID': companyId,
      'DropDownType': '15|16|17|18|19|20|21|22|24',
      'PreOffset': 0,
      'NextOffset': 40,
      'SearchText': search,
      'type': '',
    }, ios: true);
    final d = json['Respdata'];
    if (d is! Map) return AssociateFormLists();
    return AssociateFormLists(
      designations: _choices(
        d['Designation'],
        'DesignationId',
        'DesignationName',
      ),
      roles: _choices(d['Role'], 'RoleId', 'RoleName'),
      relations: _choices(d['Relation'], 'RelationId', 'RelationName'),
      banks: _choices(d['Bank'], 'BankId', 'BankName'),
      sponsors: _choices(d['SponserActive'], 'MySponsorId', 'SponserByName'),
      documentTypes: _choices(
        d['DocumentType'],
        'document_type_id',
        'document_type_name',
      ).where((c) => c.name != 'All').toList(),
    );
  }

  Future<List<Choice>> states() async {
    final json = await api.getUrl(
      'https://sellxperts.com/api/states?country=India',
    );
    // JJ20261023: the states are nested under data.states (data itself is a map).
    final data = json['data'];
    return _choices(data is Map ? data['states'] : data, 'state_code', 'name');
  }

  Future<List<Choice>> cities(String stateCode) async {
    final json = await api.get('api/getCitiesforState/$stateCode');
    return _choices(json['Result'], 'id', 'name');
  }

  /// Step 1. Returns the saved associate (`id`, `user_status`) or throws the server message.
  Future<Map<String, dynamic>> savePersonal(Map<String, dynamic> body) async {
    final json = await api.post('api/V1/associate/personal', body);
    // Don't log the full response: it includes the new user's generated password.
    debugPrint('associate/personal: ${json['StatusCode']} ${json['Message']}');
    final r = json['Result'];
    if (json['StatusCode'] == 200 && r is Map) {
      return Map<String, dynamic>.from(r);
    }
    var message = _plainMessage(json['Message']);
    if (message.isEmpty) {
      // The server sometimes sends no Message, so show what it did send.
      final raw = jsonEncode(json);
      message = raw.length > 220 ? '${raw.substring(0, 220)}...' : raw;
    }
    throw ApiResult(false, message);
  }

  Future<ApiResult> saveNominee({
    required String associateId,
    required String nomineeName,
    required String relation,
    required String nomineePhone,
    required String bankId,
    required String accountNo,
    required String accountName,
    required String ifsc,
    required String bankAddress,
    required String bankName,
  }) async {
    final json = await api.post('api/V1/associate/nominee', {
      'associate_bank_details': {
        'id': associateId,
        'associate_id': associateId,
        'account_no': accountNo,
        'account_name': accountName,
        'ifsc_code': ifsc,
        'branch': bankName,
        'bank_address': bankAddress,
        'bank_id': bankId,
      },
      'AssociateId': associateId,
      'NomineeName': nomineeName,
      'NomineeRelationId': '',
      'NomineeRelation': relation,
      'NomineeMobileNo': nomineePhone,
    });
    // RN only checks StatusCode: the server may send no Result when bank / nominee are left empty.
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }

  Future<List<AssociateDocument>> documents(String associateId) async {
    final json = await api.get('api/user_document/$associateId');
    final r = json['Result'];
    if (r is! List) return const [];
    return r
        .whereType<Map>()
        .map(
          (e) => AssociateDocument(
            '${e['doc_id']}',
            '${e['doc_title'] ?? ''}',
            '${e['doc_description'] ?? ''}',
            '${e['file_url'] ?? ''}',
          ),
        )
        .toList();
  }

  /// Uploads the picked file, then registers it as a document of the associate.
  Future<ApiResult> addDocument({
    required String associateId,
    required String docTypeId,
    required String description,
    required String filePath,
  }) async {
    final up = await api.upload('api/V1/associate/upload', filePath);
    final name = up['Result'] is Map ? up['Result']['FileName'] : null;
    if (name == null) {
      return ApiResult(false, _plainMessage(up['Message'] ?? 'Upload failed'));
    }
    final json = await api.post('api/user_documents', {
      'doc_id': '0',
      'user_id': associateId,
      'doc_type': docTypeId,
      'doc_description': description,
      'doc_path': name,
      'upload_date': DateTime.now().toIso8601String(),
    });
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }

  Future<ApiResult> deleteDocument(String docId) async {
    final json = await api.post('api/Deleteuser_document/$docId', {});
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }
}

// ----------------------------------------------------------------- bookings

class PaymentOption {
  PaymentOption(this.id, this.name);
  final String id;
  final String name;
}

class BookingRepository {
  BookingRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  Future<List<Map<String, dynamic>>> list({
    int start = 0,
    int pageSize = 20,
    String search = '',
    ListFilter? filter,
  }) async {
    List<String>? many(String key) {
      final v = filter?.picks[key]?.keys.toList();
      return (v == null || v.isEmpty) ? null : v;
    }

    // Without a Status the server returns only approved bookings, so a new booking
    // (waiting for approval) never showed up. Status "0" returns every booking.
    // The default list then keeps only Pending and Booked ones; Rejected, Hold,
    // Registry and Cancelled show up only when a status filter is chosen.
    final chosen = (filter?.status ?? '');
    final defaultView = chosen.isEmpty;
    final status = defaultView ? '0' : chosen;
    Map<String, dynamic> body() => {
      'uid': userId,
      'is_team_wise': 1,
      'SearchText': search,
      'Status': [status],
      // JJ20261023: filters, in the shapes the RN booking list sends.
      if (many(F.project) != null) 'ProjectId': many(F.project),
      if (many(F.associate) != null) 'AssociateId': many(F.associate),
      if ((filter?.from ?? '').isNotEmpty) 'FromDate': filter!.from,
      if ((filter?.to ?? '').isNotEmpty) 'ToDate': filter!.to,
      if ((filter?.next ?? '').isNotEmpty) 'Nextschduledate': filter!.next,
    };
    bool keep(Map<String, dynamic> r) {
      if (!defaultView) return true;
      final approval = '${r['status'] ?? ''}';
      if (approval == 'Pending') return true;
      if (approval == 'Reject') return false;
      return '${r['booking_status_name'] ?? ''}'.trim().toLowerCase() ==
          'booked';
    }

    // Rows dropped from the default view are skipped on the server side too, so the
    // next page continues from the server offset, not from the number of rows shown.
    if (start == 0) _serverOffset = 0;
    final out = <Map<String, dynamic>>[];
    while (out.length < pageSize) {
      final json = await api.post(
        'api/v1/booking_list_mobile?offset=$_serverOffset&pagesize=$pageSize',
        body(),
      );
      final r = json['Result'];
      final perm = r is Map ? r['Permission'] : null;
      if (perm is List && perm.isNotEmpty && perm.first is Map) {
        permission = Map<String, dynamic>.from(perm.first as Map);
      }
      final raw = extractAnyRows(json);
      _serverOffset += raw.length;
      out.addAll(raw.where(keep));
      // Logged for support (long-press the app version).
      AppLog.add(
        'BOOKING LIST offset=${_serverOffset - raw.length} -> ${raw.length} rows, kept ${out.length}, ids ${raw.map((r) => r['booking_id']).take(5).join(',')}, status ${raw.map((r) => r['status']).toSet().join('/')}',
      );
      // A short page means the server has no more rows: PagedList stops on it.
      if (raw.length < pageSize) break;
    }
    return out;
  }

  int _serverOffset = 0;

  /// Row permissions of the latest list response (`booking_add`, `aprroval_add`, ...).
  Map<String, dynamic> permission = {};

  /// Pending-booking approval form data (`BookingDetail[0]`).
  Future<Map<String, dynamic>> approvalDetail(String bookingId) async {
    final json = await api.get('api/v1/getBooking_Approval_Detail/$bookingId');
    final r = json['Result'];
    final d = r is Map ? r['BookingDetail'] : null;
    return d is List && d.isNotEmpty && d.first is Map
        ? Map<String, dynamic>.from(d.first as Map)
        : {};
  }

  /// [approve] true approves (decision 1), false rejects (decision 2).
  Future<ApiResult> decide({
    required String bookingId,
    required bool approve,
    required String date,
    String percentage = '',
    String days = '',
    String remark = '',
  }) async {
    final json = await api.post('api/Booking/Decision', {
      'booking_id': bookingId,
      'approval_date': date,
      'approved_percentage': percentage,
      'approved_days': days,
      'booking_decision_remark': remark,
      'booking_decision': approve ? 1 : 2,
    });
    return ApiResult(
      json['StatusCode'] == 200 && json['Result'] != null,
      _plainMessage(json['Message']),
    );
  }

  /// Deletes a booking. The RN app has no such call; this follows the lead/visit
  /// pattern (`api/Deletebooking/{id}`), so a server that lacks it answers with an error.
  Future<ApiResult> deleteBooking(String bookingId) async {
    final json = await api.post('api/Deletebooking/$bookingId', {});
    final ok = json['StatusCode'] == 200;
    return ApiResult(ok, _plainMessage(json['Message']));
  }

  /// Whether the latest [detail] response allows editing (its `Edit` flag; true when absent).
  bool detailCanEdit = true;

  /// `Result[0]` holds the amounts and `payment_Activities`.
  Future<Map<String, dynamic>> detail(String bookingId) async {
    final json = await api.post('api/v1/booking_detail_mobile/$bookingId', {});
    final r = json['Result'];
    if (r is Map && r['Edit'] != null) {
      detailCanEdit = r['Edit'] == true || '${r['Edit']}' == '1';
    }
    if (r is List && r.isNotEmpty && r.first is Map) {
      return Map<String, dynamic>.from(r.first as Map);
    }
    // The RN screen reads `Result.BookingDetail[0]`; the rest of `Result` is paging
    // info and permission flags, which must not be shown as booking fields.
    final rows = r is Map ? r['BookingDetail'] : null;
    if (rows is List && rows.isNotEmpty && rows.first is Map) {
      return Map<String, dynamic>.from(rows.first as Map);
    }
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Receipt data: payment modes / types / receipt types for the Add Payment form.
  Future<Map<String, dynamic>> receipt(String bookingId) async {
    final json = await api.get('api/V1/booking/receipt/$bookingId');
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  static List<PaymentOption> options(
    Object? raw,
    String idKey,
    String nameKey,
  ) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => PaymentOption('${e[idKey]}', '${e[nameKey]}'))
        .toList();
  }

  Future<ApiResult> addPayment({
    required String bookingId,
    required String refNo,
    required DateTime date,
    required String modeId,
    required String typeId,
    required String receiptTypeId,
    required String amount,
    required String remark,
  }) async {
    final d = date;
    final json = await api.post('api/V1/transaction', {
      'TransactionId': 0,
      'BookingId': bookingId,
      'RefNo': refNo,
      'TransactionDate':
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      'PaymentModeId': modeId,
      'PaymentTypeId': typeId,
      'Amount': amount,
      'Remark': remark,
      'ReceiptTypeId': receiptTypeId,
    });
    return ApiResult(json['StatusCode'] == 200, _plainMessage(json['Message']));
  }
}
