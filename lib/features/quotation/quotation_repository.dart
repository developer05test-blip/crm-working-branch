import 'package:dio/dio.dart';

import '../../core/api_client.dart';
import '../../core/app_log.dart';
import '../common/modules_repository.dart';

String _s(Object? v) => v?.toString() ?? '';

List<Map<String, dynamic>> _maps(Object? raw) => raw is List
    ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

/// One page of quotations plus what the signed-in user may do with them.
class QuotationPage {
  QuotationPage(this.rows, this.permission);
  final List<Map<String, dynamic>> rows;
  final Map<String, dynamic> permission;
}

/// Quotation endpoints, mirroring the RN QuotationSaga.
class QuotationRepository {
  QuotationRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  /// [page] is zero-based, [pageSize] 10 in RN. [team]: 0 = mine, 1 = team.
  Future<QuotationPage> list({
    int page = 0,
    int pageSize = 10,
    String search = '',
    int team = 0,
  }) async {
    final json = await api.post('api/QuotationMobile/GetAll', {
      'teamwise': team,
      'PageNo': '$page',
      'PageSize': '$pageSize',
      'SearchText': search,
      'AssociateId': '',
      'CustomerId': '',
      'ProjectTypeId': '',
      'ProjectId': '',
      'StatusId': '',
      'FromDate': '',
      'ToDate': '',
      'FlatId': '',
      'FloorId': '',
      'RowHouseId': '',
      'PlotId': '',
      'BuildingId': '',
    });
    final r = json['Result'];
    final data = r is Map ? (r['data'] ?? r['Data'] ?? r) : r;
    final rows = _maps(data is Map ? data['Data'] : data);
    final perm = r is Map && r['permission'] is Map
        ? Map<String, dynamic>.from(r['permission'] as Map)
        : <String, dynamic>{};
    return QuotationPage(rows, perm);
  }

  /// Associates, customers (of [associateId]), default charges and "valid for" options.
  Future<Map<String, dynamic>> dropdowns({
    String associateId = '',
    String search = '',
    String quotationId = '',
  }) async {
    final json = await api.post('api/v1/getDDllistForIOSQuotationId', {
      'DropDownType': '1|2|3|4',
      'UserID': userId,
      'PreOffset': 1,
      'NextOffset': 20,
      'CompanyID': companyId,
      'quotationId': quotationId,
      'Associateid': associateId.isEmpty ? userId : associateId,
      'SearchText': search,
    });
    final r = json['Result'];
    final d = r is Map ? r['Data'] : null;
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final json = await api.get('api/QuotationMobile/GetById?id=$id');
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  Future<ApiResult> save(Map<String, dynamic> body) async {
    try {
      final json = await api.post('api/QuotationMobile/Save', body);
      final m = _s(json['Message']);
      AppLog.add('Quotation save -> ${json['StatusCode']} $m');
      return ApiResult(_s(json['StatusCode']) == '200', m);
    } on DioException catch (e) {
      // The server can answer with an error status after it already stored the record.
      final d = e.response?.data;
      AppLog.add('Quotation save failed: ${e.response?.statusCode} $d');
      if (d is Map) {
        return ApiResult(_s(d['StatusCode']) == '200', _s(d['Message']));
      }
      rethrow;
    }
  }

  Future<ApiResult> delete(String id) async {
    final json = await api.post('api/QuotationMobile/Delete?id=$id', {});
    return ApiResult(json['StatusCode'] == 200, _s(json['Message']));
  }
}
