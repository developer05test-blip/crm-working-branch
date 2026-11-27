import '../../core/api_client.dart';

/// Pulls the row list out of the paged `Respdata` payload. The RN app reads `Respdata.Data`.
List<Map<String, dynamic>> extractRows(Map<String, dynamic> json) {
  dynamic data = json['Respdata'];
  if (data is Map) {
    data = data['Data'] ?? data['Table'] ?? data['Details'];
    if (data is Map) data = data['Details'] ?? data['Data'];
  }
  if (data is List) {
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
  return const [];
}

class LeadsRepository {
  LeadsRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  /// [leadsVisit]: 1 = leads, 0 = visits (same flag as the RN list tabs).
  /// Paging follows the RN saga: PreOffset carries the page size, NextOffset the start row.
  Future<List<Map<String, dynamic>>> fetch({
    required int leadsVisit,
    int start = 1,
    int pageSize = 20,
    String search = '',
    int leadType = 0,
  }) async {
    final json = await api.post('api/Lead/GetLeads', {
      'Self': 0,
      'CompanyID': companyId,
      'PreOffset': pageSize,
      'NextOffset': start,
      'UserID': userId,
      'LeadsVisit': leadsVisit,
      'LeadType': leadType,
      'SearchText': search,
      'Status': 1,
    }, ios: true);
    return extractRows(json);
  }
}
