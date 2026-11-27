import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/app_log.dart';
import '../common/list_filter.dart';
import '../common/modules_repository.dart';
import 'leads_repository.dart';

class LeadChoice {
  LeadChoice(this.id, this.name, [this.extra = const {}]);
  final String id;
  final String name;
  final Map<String, dynamic> extra;
}

class LeadFormLists {
  LeadFormLists({
    this.sources = const [],
    this.assignees = const [],
    this.projects = const [],
    this.professions = const [],
    this.budgets = const [],
    this.interestedIn = const [],
    this.leadStatuses = const [],
    this.visitStatuses = const [],
    this.brokers = const [],
  });

  final List<LeadChoice> sources;
  final List<LeadChoice> assignees;
  final List<LeadChoice> projects;
  final List<LeadChoice> professions;
  final List<LeadChoice> budgets;
  final List<LeadChoice> interestedIn;
  final List<LeadChoice> leadStatuses;
  final List<LeadChoice> visitStatuses;
  final List<LeadChoice> brokers;
}

/// Everything the Lead and Site Visit screens call, mirroring the RN sagas.
/// Lists use `LeadsVisit`: 0 = leads, 1 = visits.
class LeadApi {
  LeadApi(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  /// `Is_AllvisitView` of the last visit list: whether the user may open the "All visit" tab.
  bool allVisitView = false;

  // Kept static so the permission survives the provider being rebuilt.
  static final Map<bool, bool> _canDelete = {};

  /// Whether the user may delete leads ([visit] false) or visits; allowed until the
  /// server says otherwise.
  bool canDelete({required bool visit}) => _canDelete[visit] ?? true;

  static final _dateTime = DateFormat('MM-dd-yyyy,hh:mm a');
  static final _time = DateFormat('hh:mm a');
  static final _date = DateFormat('MM-dd-yyyy');
  static final _isoDate = DateFormat('yyyy-MM-dd');

  // ------------------------------------------------------------------ lists

  /// [leadType]: 0 all, 1 today's visit, 2 pending visit (lead tabs only).
  Future<List<Map<String, dynamic>>> list({
    required bool visit,
    int leadType = 0,
    int start = 1,
    int pageSize = 20,
    String search = '',
    String inquiryStatus = '',
    bool allVisits = false,
    String leadId = '',
    String visitId = '',
    String fromDate = '',
    String toDate = '',
    ListFilter? filter, // JJ20261023
    bool downline = false,
  }) async {
    // JJ20261023: RN's status filter -> API: leads 99 = assigned (lead type 4), 999 = all.
    // A lookup of one lead's visits (or one visit) must not be narrowed to open statuses.
    var status = leadId.isNotEmpty || visitId.isNotEmpty ? '' : '1';
    var type = leadType;
    final fs = filter?.status ?? '';
    if (fs.isNotEmpty) {
      if (fs == '99') {
        type = 4;
        status = '';
      } else if (fs == '999' || fs == 'all') {
        status = '';
      } else {
        status = fs;
      }
    }
    final json = await api.post('api/Lead/GetLeads', {
      'Self': downline ? 1 : 0,
      'CompanyID': companyId,
      'PreOffset': pageSize,
      'NextOffset': start,
      'UserID': allVisits ? '1' : userId,
      'LeadsVisit': visit ? 1 : 0,
      'LeadType': type,
      'LeadID': leadId,
      'VisitID': visitId,
      'SearchText': search,
      'InquiryStatus': inquiryStatus,
      'Project': filter?.ids(F.project) ?? '',
      'Source': filter?.ids(F.source) ?? '',
      'Status': status,
      'InterestedIn': filter?.ids(F.interested) ?? '',
      'LeadDate': (filter?.from ?? '').isNotEmpty ? filter!.from : fromDate,
      'LeadToDate': (filter?.to ?? '').isNotEmpty ? filter!.to : toDate,
      'LeadCreatedBy': filter?.ids(F.createdBy) ?? '',
      'LeadAssignBy': filter?.ids(F.assignTo) ?? '',
      'BudgetTo': filter?.ids(F.budget) ?? '',
      'NextFollowupDate': filter?.next ?? '',
      'VisitDate': '',
      'MultLeadId': '',
      'stage': '0',
    }, ios: true);
    // A lookup of one lead / visit (detail, a lead's visits) comes back with permission
    // flags of its own, so only real list loads may update the stored permissions.
    final isLookup = leadId.isNotEmpty || visitId.isNotEmpty;
    if (visit && !isLookup) {
      // RN reads it from Respdata (the paged payload), not the top level.
      final data = json['Respdata'];
      final p =
          (data is Map ? data['Is_AllvisitView'] : null) ??
          json['Is_AllvisitView'];
      if (p != null) allVisitView = p == true || '$p' == '1';
    }
    // The list response carries the user's delete permission (RN: Is_Delete).
    final pd = json['Respdata'];
    AppLog.add(
      'LIST ${visit ? 'visit' : 'lead'} meta: ${pd is Map ? {for (final e in pd.entries) if (e.value is! List && e.value is! Map) e.key: e.value} : pd.runtimeType}',
    );
    final del = pd is Map ? pd['Is_Delete'] : null;
    if (del != null && !isLookup) {
      _canDelete[visit] = del == true || '$del' == '1' || '$del'.toLowerCase() == 'true';
    }
    final rows = extractRows(json);
    if (rows.isNotEmpty) {
      AppLog.add(
        'LIST ${visit ? 'visit' : 'lead'} row0 keys: ${rows.first.entries.map((e) => '${e.key}=${'${e.value}'.length > 40 ? '${e.value}'.substring(0, 40) : e.value}').join(' | ')}',
      );
      // Helps to confirm which field carries the source count (shown beside the source name).
      final r0 = rows.first;
      AppLog.add(
        'ROW source fields: ${{for (final e in r0.entries)
          if (RegExp(r'source|count|times|history|total', caseSensitive: false).hasMatch(e.key)) e.key: e.value}}',
      );
    }
    AppLog.add(
      '${visit ? 'Visit' : 'Lead'} list Self=${downline ? 1 : 0} -> ${rows.length} rows',
    );
    return rows;
  }

  /// Fresh lead = no follow-up taken yet, i.e. the lead has no inquiry status.
  static bool isFreshLeadRow(Map<String, dynamic> r) {
    bool blank(String k) {
      final v = r[k];
      if (v == null) return true;
      final t = '$v'.trim();
      return t.isEmpty || t == '0' || t.toLowerCase() == 'null';
    }

    return blank('inquiry_status_name') &&
        blank('inquiry_status_id') &&
        blank('inquiry_status_code');
  }

  /// Number of rows behind a tab for the count badge on the tab pills.
  Future<int> count({
    required bool visit,
    int leadType = 0,
    bool allVisits = false,
    bool downline = false,
    bool closed = false,
  }) async {
    const page =
        500; // rows per request; keep asking until a short page = exact total
    final fresh = !visit && !closed && leadType == 3;
    var total = 0;
    var start = 1;
    for (var i = 0; i < 40; i++) {
      final rows = closed
          ? await closedLeads(offset: start - 1, pageSize: page)
          : await list(
              visit: visit,
              leadType: leadType,
              start: start,
              pageSize: page,
              allVisits: allVisits,
              downline: downline,
            );
      total += fresh ? rows.where(isFreshLeadRow).length : rows.length;
      start += rows.length;
      if (rows.length < page) break;
    }
    return total;
  }

  Future<List<Map<String, dynamic>>> closedLeads({
    int offset = 0,
    int pageSize = 20,
    String search = '',
    ListFilter? filter,
  }) async {
    final json = await api.post(
      'api/lead/mobile?type=closed_lead&offset=$offset&pagesize=$pageSize',
      {
        'LeadStatus': ['3'],
        'BudgetFrom': null,
        'BudgetTo': filter?.ids(F.budget) ?? '',
        'InquiryStatus': '',
        'SearchText': search,
        'toggle_id': 0,
        'Source': filter?.ids(F.source) ?? '',
        'InterestedIn': filter?.ids(F.interested) ?? '',
        'Project': filter?.ids(F.project) ?? '',
        'LeadCreatedBy': filter?.ids(F.createdBy) ?? '',
        'LeadAssignBy': filter?.ids(F.assignTo) ?? '',
        'LeadDate': filter?.from ?? '',
        'LeadToDate': filter?.to ?? '',
        'PlanForVisit': null,
      },
    );
    return extractAnyRows(json);
  }

  // ----------------------------------------------------------------- detail

  Future<Map<String, dynamic>> detail(String id, {required bool visit}) async {
    var d = <String, dynamic>{};
    try {
      final json = await api.get(visit ? 'api/visit/$id' : 'api/lead/$id');
      final r = json['Result'];
      if (r is List && r.isNotEmpty && r.first is Map) {
        d = Map<String, dynamic>.from(r.first as Map);
      } else if (r is Map) {
        d = Map<String, dynamic>.from(r);
      }
    } catch (_) {
      // Another associate's visit can be refused here; the list row below still has it.
    }
    // The detail record lacks list-only fields (lead age, creator, visited by...), and
    // visits of other associates are only reachable through the list, so merge that row in.
    if (d.isEmpty || d['lead_age'] == null || '${d['lead_age']}'.isEmpty) {
      try {
        final rows = await list(
          visit: visit,
          leadId: visit ? '' : id,
          visitId: visit ? id : '',
          pageSize: 1,
          allVisits: visit,
        );
        final row = rows.firstWhere(
          (r) => '${visit ? r['visit_id'] : r['lead_id']}' == id,
          orElse: () => <String, dynamic>{},
        );
        d = {...row, ...d};
      } catch (_) {}
    }
    return d;
  }

  /// Leads matching [search] for the "Select lead" picker of a new site visit.
  Future<List<LeadChoice>> leadDropdown(String search) async {
    final json = await api.post(
      'api/getDDlist/lead/1/0?search=${Uri.encodeQueryComponent(search)}',
      {},
    );
    return _c(json['Result'], 'id', 'name');
  }

  /// Selfies attached to a visit.
  Future<List<Map<String, dynamic>>> visitSelfies(String visitId) async {
    final json = await api.post('api/visit/selfie', {'VisitId': visitId});
    AppLog.add('Selfies visit $visitId -> ${json['StatusCode']} ${json['Result']}');
    final r = json['Result'];
    if (r is List) {
      return r.whereType<Map>().map((e) {
        final m = Map<String, dynamic>.from(e);
        // The picture URL key varies; normalise it to file_url.
        final url =
            [
                  m['file_url'],
                  m['FileUrl'],
                  m['url'],
                  m['document_url'],
                  m['document_path'],
                  m['doc_path'],
                ]
                .map((v) => '$v')
                .firstWhere(
                  (v) => v.startsWith('http'),
                  orElse: () => '${m['file_url'] ?? ''}',
                );
        m['file_url'] = url;
        return m;
      }).toList();
    }
    return const [];
  }

  /// Uploads a selfie file and attaches it to the visit (document type 2, as RN does).
  Future<bool> addVisitSelfie(
    String visitId,
    String filePath, {
    String latitude = '',
    String longitude = '',
  }) async {
    final up = await api.upload('api/visit/upload', filePath);
    final name = up['Result'] is Map ? up['Result']['FileName'] : null;
    if (name == null) return false;
    final json = await api.post('api/visit/document', {
      'visit_id': visitId,
      'document_path': name,
      'latitude': latitude,
      'longitude': longitude,
      'address': '',
      'document_type': '2',
    });
    return json['StatusCode'] == 200;
  }

  /// Follow-up history: [type] 1 = lead, 2 = visit, 3 = booking.
  Future<List<Map<String, dynamic>>> followupHistory(
    String refNo,
    int type,
  ) async {
    final json = await api.get('api/v1/followup/$refNo/$type?');
    final r = json['Result'];
    if (r is List) {
      return r
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return const [];
  }

  // ------------------------------------------------------------ form lists

  List<LeadChoice> _c(Object? raw, String id, String name) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map(
          (e) => LeadChoice(
            '${e[id]}',
            '${e[name]}',
            Map<String, dynamic>.from(e),
          ),
        )
        .toList();
  }

  Future<LeadFormLists> formLists({String search = ''}) async {
    final json = await api.post('api/Comman/GetDropDown', {
      'UserID': userId,
      'CompanyID': companyId,
      'DropDownType': '1|2|3|4|5|6|7|8|11|12|13|14|15|21|22|23|24|29',
      'PreOffset': 0,
      'NextOffset': 40,
      'SearchText': search,
      'type': '',
    }, ios: true);
    final d = json['Respdata'];
    if (d is! Map) return LeadFormLists();
    List<LeadChoice> statuses(String key) => _c(
      d[key],
      'inquiry_status_id',
      'inquiry_status_name',
    ).where((s) => s.extra['inquiry_status_code'] != 'ALL').toList();
    return LeadFormLists(
      sources: _c(d['source'], 'source_id', 'source_name'),
      assignees: _c(d['AssignAssociate'], 'id', 'associate_name'),
      projects: _c(d['projects'], 'project_id', 'project_name'),
      professions: _c(d['professions'], 'professionsid', 'professionsname'),
      budgets: _c(d['estimate_budget'], 'master_id', 'master_name'),
      interestedIn: _c(
        d['interested_in'],
        'interested_in_id',
        'interested_in_name',
      ),
      leadStatuses: statuses('inquiry_status_Lead'),
      visitStatuses: statuses('inquiry_status_Visit'),
      brokers: _c(d['Broker'], 'id', 'broker_name'),
    );
  }

  Future<List<LeadChoice>> states() async {
    final json = await api.getUrl(
      'https://sellxperts.com/api/states?country=India',
    );
    // JJ20261023: the states are nested under data.states (data itself is a map).
    final data = json['data'];
    return _c(data is Map ? data['states'] : data, 'state_code', 'name');
  }

  Future<List<LeadChoice>> cities(String stateCode) async {
    final json = await api.get('api/getCitiesforState/$stateCode');
    return _c(json['Result'], 'id', 'name');
  }

  // ------------------------------------------------------------------ save

  /// Creates or updates a lead ([visit] false, `api/V1/lead`) or a site visit
  /// ([visit] true, `api/v1/visitdetail`) in one call, as the RN single-save does.
  Future<ApiResult> save({
    required bool visit,
    String id = '0',
    String leadId = '0',
    required String name,
    required String phone,
    String whatsapp = '',
    required String sourceId,
    required String assignToId,
    String budgetId = '',
    String projectIds = '',
    String interestedInId = '',
    String statusId = '0',
    DateTime? followupAt,
    String remark = '',
    String description = '',
    String followupId = '0',
    DateTime? dob,
    String email = '',
    String address = '',
    String professionId = '',
    String customerId = '0',
    String aadhar = '',
    String pan = '',
    DateTime? anniversary,
    String stateCode = '',
    String cityId = '',
    String countryCode = '+91',
    String whatsappCode = '+91',
    DateTime? date,
    String broker = '',
    String brokerPhone = '',
    String brokerId = '',
  }) async {
    final common = <String, dynamic>{
      'MobileNo': phone,
      'WhatsappNo': whatsapp,
      'SourceId': sourceId,
      'AssignToId': assignToId,
      'LeadId': leadId,
      'CustomerName': name,
      'AssignMobileNo': '',
      'FollowupTime': followupAt == null ? '' : _time.format(followupAt),
      'Remarks': remark,
      'InterestedInId': interestedInId,
      'FollowupDate': followupAt == null ? '' : _dateTime.format(followupAt),
      'followupId': followupId,
      'InqueryStatusId': statusId,
      'DateOfBirth': dob == null ? '' : _date.format(dob),
      'EmailId': email,
      'Address': address,
      'ProfessionId': professionId,
      'CustomerId': customerId,
      'BudgetUptoId': budgetId,
      'projects_ids': projectIds,
      'aadhar': aadhar,
      'pan_no': pan,
      'anniversary': anniversary == null ? '' : _date.format(anniversary),
      'state_code': stateCode,
      'city_id': cityId,
      'country_code': countryCode,
      'country_code_1': whatsappCode,
      'broker': broker,
      'broker_phone': brokerPhone,
      'broker_id': brokerId,
    };
    final day = _isoDate.format(date ?? DateTime.now());
    final Map<String, dynamic> json;
    if (visit) {
      json = await api.post('api/v1/visitdetail', {
        ...common,
        'visitId': id,
        'visit_description': description,
        'document_path': '',
        'latitude': '',
        'longitude': '',
        'document_type': '',
        'visit_date': day,
        'companyId': companyId,
      });
    } else {
      json = await api.post('api/V1/lead', {
        ...common,
        'LeadId': id,
        'lead_description': description,
        'lead_date': day,
      });
    }
    final res = json['Result'];
    return ApiResult(
      json['StatusCode'] == 200,
      _message(json['Message']),
      res is Map
          ? '${res['VisitId'] ?? res['LeadId'] ?? res['lead_id'] ?? res['visit_id'] ?? ''}'
          : '',
    );
  }

  /// Step 2 of a new lead/visit: status + follow-up (`api/V1/lead|visit/requirement`).
  Future<ApiResult> saveRequirement({
    required bool visit,
    required String id,
    String budgetId = '',
    String projectIds = '',
    String interestedInId = '',
    String statusId = '0',
    DateTime? followupAt,
    String remark = '',
    String followupId = '0',
  }) async {
    final json = await api.post(
      visit ? 'api/V1/visit/requirement' : 'api/V1/lead/requirement',
      {
        if (visit) 'visitId': id else 'LeadId': id,
        'BudgetUptoId': budgetId,
        'InterestedInId': interestedInId,
        'ProjectId': projectIds,
        'projectId': projectIds,
        'projects_ids': projectIds,
        'Remarks': remark,
        'InqueryStatusId': statusId,
        'FollowupDate': followupAt == null ? '' : _dateTime.format(followupAt),
        'FollowupTime': followupAt == null ? '' : _time.format(followupAt),
        'followupId': followupId,
      },
    );
    AppLog.add('Requirement save: ${json['StatusCode']} ${json['Message']}');
    return ApiResult(json['StatusCode'] == 200, _message(json['Message']));
  }

  /// Step 3: customer details (`api/V1/customer/detail`).
  Future<ApiResult> saveCustomerDetail({
    required String customerId,
    DateTime? dob,
    String email = '',
    String address = '',
    String professionId = '',
    String countryCode = '+91',
    String aadhar = '',
    String pan = '',
    DateTime? anniversary,
    String stateCode = '',
    String cityId = '',
    String whatsappCode = '+91',
    String broker = '',
    String brokerPhone = '',
    String brokerId = '',
  }) async {
    final d = dob == null ? '' : _date.format(dob);
    final json = await api.post('api/V1/customer/detail', {
      'CustomerId': customerId,
      'dateofbirth': d,
      'DateOfBirth': d,
      'emailid': email,
      'EmailId': email,
      'Address': address,
      'ProfessionId': professionId,
      'country_code': countryCode,
      'country_code_1': whatsappCode,
      'aadhar': aadhar,
      'pan_no': pan,
      'anniversary': anniversary == null ? '' : _date.format(anniversary),
      'state_code': stateCode,
      'city_id': cityId,
      'broker': broker,
      'broker_phone': brokerPhone,
      'broker_id': brokerId,
    });
    AppLog.add('Customer detail save: ${json['StatusCode']} ${json['Message']}');
    return ApiResult(json['StatusCode'] == 200, _message(json['Message']));
  }

  /// Adds a broker (`api/v1/Broker/Save`); [ApiResult.id] is the new broker id.
  Future<ApiResult> addBroker({
    required String fullName,
    required String phone1,
    String countryCode1 = '+91',
    String phone2 = '',
    String countryCode2 = '+91',
    String company = '',
  }) async {
    final json = await api.post('api/v1/Broker/Save', {
      'full_name': fullName,
      'phone1': phone1,
      'country_code1': countryCode1,
      'phone2': phone2,
      'country_code2': countryCode2,
      'company_name': company,
    });
    final res = json['Result'];
    return ApiResult(
      json['StatusCode'] == 200,
      _message(json['Message']),
      res is Map ? '${res['broker_id'] ?? res['id'] ?? ''}' : '',
    );
  }

  Future<ApiResult> delete(String id, {required bool visit}) async {
    final json = await api.post(
      visit ? 'api/Deletevisit/$id' : 'api/Deletelead/$id',
      {},
    );
    return ApiResult(json['StatusCode'] == 200, _message(json['Message']));
  }

  /// Assigns leads/visits ([ids] comma separated) to an associate.
  Future<ApiResult> assign({
    required bool visit,
    required String ids,
    required String assignToId,
    required String remark,
  }) async {
    final json = await api
        .post(visit ? 'api/visit_assign' : 'api/lead_assign', {
          'assign_description': ids,
          'assign_remark': remark,
          'assign_to': assignToId,
          'assign_id': 0,
        });
    return ApiResult(json['StatusCode'] == 200, _message(json['Message']));
  }

  /// Re-opens a closed lead with a new status and follow-up date.
  Future<ApiResult> reopen({
    required String leadId,
    required String statusId,
    required String remark,
    String project = '',
    String budget = '',
  }) async {
    final now = DateTime.now();
    final json = await api.post('api/lead_backto_interested', {
      'leads_id': leadId,
      'inquiry_status_id': statusId,
      'LeadCloseDate': DateFormat('MM-dd-yyyy,hh:mm a').format(now),
      'Remark': remark,
      'project_name': project,
      'budget_to': budget,
    });
    return ApiResult(json['StatusCode'] == 200, _message(json['Message']));
  }

  String _message(Object? m) => (m?.toString() ?? '')
      .replaceAll(RegExp(r'</tr>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</t[hd]>', caseSensitive: false), ' | ')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .trim();
}
