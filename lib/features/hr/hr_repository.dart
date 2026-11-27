import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../common/modules_repository.dart';

class HrOption {
  HrOption(this.id, this.name);
  final String id;
  final String name;
}

class ExpenseFormLists {
  ExpenseFormLists({
    this.modes = const [],
    this.debitTo = const [],
    this.projects = const [],
  });
  final List<HrOption> modes;
  final List<HrOption> debitTo;
  final List<HrOption> projects;
}

class ExpensePage {
  ExpensePage(this.rows, this.total, this.canAdd, this.canPrint);
  final List<Map<String, dynamic>> rows;
  final String total;
  final bool canAdd;
  final bool canPrint;
}

/// Attendance and expense calls, mirroring the RN sagas.
class HrRepository {
  HrRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  // -------------------------------------------------------------- attendance

  /// Today's punch record for [forUserId]: `in_time`, `out_time`, `attendance_id`.
  Future<Map<String, dynamic>> today(String forUserId) async {
    final date = DateFormat('MM-dd-yyyy').format(DateTime.now());
    final json = await api.get(
      'api/GetAttendancefordate?date=$date&userid=$forUserId',
    );
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Rows already loaded = [offset]; the API pages 40 at a time.
  Future<List<Map<String, dynamic>>> attendance({
    int offset = 0,
    int pageSize = 40,
    String fromDate = '',
    String toDate = '',
    String statusId = '',
    String projectId = '',
  }) async {
    final json = await api
        .post('api/v1/userAttendance?offset=$offset&pagesize=$pageSize', {
          'uid': userId,
          'from_date': fromDate,
          'to_date': toDate,
          'attendance_status_id': statusId,
          'associate_id': userId,
          'IsTeamWise': 0,
          'attendance_type': '',
          'project_id': projectId,
        });
    return extractAnyRows(json);
  }

  Future<List<HrOption>> projects() async {
    final json = await api.post('api/Comman/GetDropDown', {
      'UserID': userId,
      'CompanyID': companyId,
      'DropDownType': '5|6|2|7|13',
      'PreOffset': 0,
      'NextOffset': 40,
      'SearchText': '',
      'type': '',
    }, ios: true);
    return _opts(
      (json['Respdata'] is Map) ? json['Respdata']['projects'] : null,
      'project_id',
      'project_name',
    );
  }

  Future<ApiResult> punchIn({
    required String forUserId,
    required String projectId,
    required double latitude,
    required double longitude,
  }) async {
    final now = DateTime.now();
    final json = await api.post('api/Attendance', {
      'out_time': null,
      'out_address': '',
      'attendance_id': '0',
      'entry_source': 'Mobile',
      'attendance_remark': '',
      'company_id': companyId,
      'latitude': latitude,
      'attendance_date': DateFormat('yyyy-MM-dd').format(now),
      'created_by': forUserId,
      'out_projectid': null,
      'in_time': DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(now),
      'in_address': '',
      'project_id': projectId,
      'attendance_for_userid': forUserId,
      'created_date': now.toIso8601String(),
      'attendance_status': '1',
      'longitude': longitude,
    });
    return ApiResult(json['StatusCode'] == 200, _msg(json['Message']));
  }

  Future<ApiResult> punchOut({
    required String forUserId,
    required String attendanceId,
    required String inTime,
    required String projectId,
    required double latitude,
    required double longitude,
  }) async {
    final now = DateTime.now();
    final json = await api.post('api/Attendance/OutTime', {
      'out_time': DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(now),
      'out_address': '',
      'attendance_id': attendanceId,
      'entry_source': 'Mobile',
      'attendance_remark': '',
      'company_id': companyId,
      'latitude': latitude,
      'attendance_date': DateFormat('yyyy-MM-dd').format(now),
      'created_by': forUserId,
      'out_projectid': projectId,
      'in_time': inTime,
      'in_address': '',
      'project_id': projectId,
      'attendance_for_userid': forUserId,
      'created_date': now.toIso8601String(),
      'attendance_status': '1',
      'longitude': longitude,
    });
    return ApiResult(json['StatusCode'] == 200, _msg(json['Message']));
  }

  // ----------------------------------------------------------------- expense

  Future<ExpensePage> expenses({
    int offset = 0,
    int pageSize = 20,
    String search = '',
    String fromDate = '',
    String toDate = '',
    String debitTo = '',
    String projectId = '',
  }) async {
    final json = await api
        .post('api/v1/expense_list_mobile?offset=$offset&pagesize=$pageSize', {
          'SearchText': search,
          'debit_to': debitTo,
          'project_id': projectId,
          'FromDate': fromDate,
          'ToDate': toDate,
        });
    final r = json['Result'];
    final map = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
    final data = map['data'];
    final rows = data is List
        ? data
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[];
    final perm = map['permission'];
    bool flag(Object? v) =>
        v == true || v == 1 || '$v' == '1' || '$v'.toLowerCase() == 'true';
    return ExpensePage(
      rows,
      '${map['TotalAmount'] ?? ''}',
      perm is Map && flag(perm['is_add']),
      perm is Map && flag(perm['isPrint']),
    );
  }

  Future<Map<String, dynamic>> expenseDetail(String id) async {
    final json = await api.get('api/v1/expense_detail_mobile/$id');
    final r = json['Result'];
    final data = r is Map ? r['data'] : null;
    if (data is List && data.isNotEmpty && data.first is Map) {
      return Map<String, dynamic>.from(data.first as Map);
    }
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  Future<ExpenseFormLists> expenseLists() async {
    final json = await api.post('api/v1/ExpenseDDllistForMobile', {
      'SearchText': '',
      'CompanyID': 1,
      'UserID': 1,
      'PreOffset': 0,
      'NextOffset': 30,
      'DropDownType': '1|2|3',
    });
    final r = json['Result'];
    final d = r is Map ? r['Data'] : null;
    var projects = const <HrOption>[];
    try {
      projects = await this.projects();
    } catch (_) {}
    if (d is! Map) return ExpenseFormLists(projects: projects);
    return ExpenseFormLists(
      modes: _opts(d['payment_mode'], 'master_id', 'master_name'),
      debitTo: _opts(d['debite_to'], 'expense_id', 'expense_name'),
      projects: projects,
    );
  }

  /// Expense balance for the logged-in user: `View` (show it) and `Bal_Amt`.
  Future<Map<String, dynamic>> balance() async {
    final json = await api.post('api/v1/GetBalance_expense/$userId', {});
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  Future<ApiResult> saveExpense({
    String id = '0',
    required DateTime date,
    required String payTo,
    required String amount,
    required String modeId,
    required String debitToId,
    String projectId = '',
    String billNo = '',
    DateTime? billDate,
    String remark = '',
  }) async {
    final f = DateFormat('yyyy-MM-dd');
    final json = await api.post('api/v1/Expense_Entry_Mobile', {
      'expense_id': id,
      'expense_date': f.format(date),
      'payto': payTo,
      'amount': amount,
      'expense_mode': modeId,
      'debit_to': debitToId,
      'project_id': projectId,
      'bill_no': billNo,
      'bill_date': billDate == null ? '' : f.format(billDate),
      'remark': remark,
    });
    return ApiResult(json['StatusCode'] == 200, _msg(json['Message']));
  }

  Future<ApiResult> deleteExpense(String id) async {
    final json = await api.post('api/v1/DeleteExpense_mobile/$id', {'id': id});
    return ApiResult(json['StatusCode'] == 200, _msg(json['Message']));
  }

  // ----------------------------------------------------------------- helpers

  List<HrOption> _opts(Object? raw, String id, String name) => raw is List
      ? raw
            .whereType<Map>()
            .map((e) => HrOption('${e[id]}', '${e[name]}'))
            .toList()
      : const [];

  String _msg(Object? m) =>
      (m?.toString() ?? '').replaceAll(RegExp(r'<[^>]+>'), '').trim();
}
