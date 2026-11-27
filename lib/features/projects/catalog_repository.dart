import '../../core/api_client.dart';
import '../leads/leads_repository.dart';

class CatalogOption {
  CatalogOption(this.id, this.name);
  final String id;
  final String name;
}

class InventoryFilters {
  InventoryFilters({this.facings = const [], this.statuses = const []});
  final List<CatalogOption> facings;
  final List<CatalogOption> statuses;
}

/// Projects, resale ("open") projects and inventory — same calls as the RN screens.
class CatalogRepository {
  CatalogRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  // ---------------------------------------------------------------- projects

  Future<List<Map<String, dynamic>>> projects({
    int start = 1,
    int pageSize = 40,
    String search = '',
  }) async {
    final json = await api.post('api/Comman/GetProject', {
      'CompanyID': companyId,
      'UserID': userId,
      // This API pages by range: rows [PreOffset, NextOffset), starting at 0.
      'PreOffset': start - 1,
      'NextOffset': start - 1 + pageSize,
      'SearchText': search,
    }, ios: true);
    return extractRows(json);
  }

  /// Documents / images of a project (`file_url`, `doc_type`).
  Future<List<Map<String, dynamic>>> projectDocuments(String projectId) async {
    final json = await api.get('api/project_documents/$projectId');
    return _list(json['Result']);
  }

  /// Full project record: amenities, facings, address, bank details, brochure, map.
  Future<Map<String, dynamic>> projectDetail(String projectId) async {
    final json = await api.get('api/projectsingle/$projectId');
    final r = json['Result'];
    if (r is List && r.isNotEmpty && r.first is Map) {
      return Map<String, dynamic>.from(r.first as Map);
    }
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Whether the "open projects" (resale) panel is switched on for the company.
  Future<bool> resaleEnabled() async {
    final json = await api.get('api/mobile/companysetting');
    bool on(Object? v) =>
        v == 1 || v == true || '$v' == '1' || '$v'.toLowerCase() == 'true';
    final r = json['Result'];
    if (r is Map) {
      return on(r['Resell_Pannel_Enable']);
    }
    if (r is List) {
      for (final e in r.whereType<Map>()) {
        final key = '${e['key'] ?? e['Key'] ?? e['setting_key'] ?? ''}';
        if (key == 'Resell_Pannel_Enable') {
          return on(e['value'] ?? e['Value'] ?? e['setting_value']);
        }
      }
    }
    return false;
  }

  /// Resale plots. With [plotId] the response also carries `Details` and `Images`.
  Future<Map<String, dynamic>> resalePlots({
    String? plotId,
    String search = '',
  }) async {
    final json = await api.post('api/resale/inventory/GetResaleplots', {
      'CompanyID': companyId,
      'SearchText': search,
      'UserID': userId,
      'PlotID': plotId,
    }, ios: true);
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  // --------------------------------------------------------------- inventory

  /// [projectType]: 1 apartment, 2 plot, 3 row house / villa, 5 farm land, 6 commercial.
  Future<List<Map<String, dynamic>>> inventoryProjects({
    String projectType = '',
    String search = '',
  }) async {
    final json = await api.post('api/Inventory/GetProjects', {
      'CompanyID': companyId,
      'UserId': userId,
      'ProjectType': projectType,
      'SearchText': search,
    }, ios: true);
    return extractRows(json);
  }

  Future<List<Map<String, dynamic>>> plots({
    required String projectId,
    String projectType = '',
    String facingId = '',
    String status = '-1',
    String buildingId = '',
    String floorId = '',
    String size = '',
  }) async {
    final json = await api.post('api/Inventory/GetPlots', {
      'CompanyID': companyId,
      'UserId': userId,
      'ProjectID': projectId,
      'FacingID': facingId,
      'Status': status,
      'BuildingId': buildingId,
      'FloorId': floorId,
      'ProjectType': projectType,
      'Size': size,
    }, ios: true);
    final data = json['Respdata'];
    return _flattenPlots(data);
  }

  /// The plot list can come back flat or grouped; keep only rows that have a PlotId.
  List<Map<String, dynamic>> _flattenPlots(dynamic data) {
    final out = <Map<String, dynamic>>[];
    void walk(dynamic v) {
      if (v is List) {
        for (final e in v) {
          walk(e);
        }
      } else if (v is Map) {
        if (v.containsKey('PlotId')) {
          out.add(Map<String, dynamic>.from(v));
        } else {
          for (final e in v.values) {
            if (e is List || e is Map) walk(e);
          }
        }
      }
    }

    walk(data);
    return out;
  }

  /// Unit detail: `Result` holds `Data`, `Permission` and `PdfUrl`.
  Future<Map<String, dynamic>> plotDetail({
    required String projectId,
    required String unitId,
    String unitType = '',
  }) async {
    final json = await api.post('api/v1/inventory', {
      'CompanyID': companyId,
      'UnitType': unitType,
      'ProjectID': projectId,
      'BuildingId': null,
      'UnitId': unitId,
    });
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  Future<InventoryFilters> filters() async {
    final json = await api.post('api/Comman/GetDropDown', {
      'UserID': userId,
      'CompanyID': companyId,
      'DropDownType': '2|13',
      'PreOffset': 0,
      'NextOffset': 40,
      'SearchText': '',
      'type': '',
    }, ios: true);
    final d = json['Respdata'];
    if (d is! Map) return InventoryFilters();
    List<CatalogOption> opts(Object? raw, String id, String name) => raw is List
        ? raw
              .whereType<Map>()
              .map((e) => CatalogOption('${e[id]}', '${e[name]}'))
              .toList()
        : const [];
    return InventoryFilters(
      facings: opts(d['facing'], 'facing_id', 'facing_name'),
      statuses: opts(d['Plot_Status'], 'PlotStatusId', 'PlotStatusName'),
    );
  }

  Future<List<CatalogOption>> buildings(String projectId) async {
    final json = await api.post(
      'api/InventoryAssign/GetBuildings_ForProject?ProjectId=$projectId&AssociateId=$userId',
      {},
    );
    final r = json['Result'];
    return r is List
        ? r
              .whereType<Map>()
              .map((e) => CatalogOption('${e['Value']}', '${e['Text']}'))
              .toList()
        : const [];
  }

  Future<List<CatalogOption>> floors(String buildingId) async {
    final json = await api.post('api/getDDlist/floor/$buildingId/0', {});
    final r = json['Result'];
    return r is List
        ? r
              .whereType<Map>()
              .map((e) => CatalogOption('${e['id']}', '${e['name']}'))
              .toList()
        : const [];
  }

  Future<List<CatalogOption>> sizes(String projectId) async {
    final json = await api.get('api/v1/ProjectDDllistForSize/$projectId');
    final r = json['Result'];
    return r is List
        ? r
              .whereType<Map>()
              .map((e) => CatalogOption('${e['key']}', '${e['value']}'))
              .toList()
        : const [];
  }

  List<Map<String, dynamic>> _list(Object? r) => r is List
      ? r.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const [];
}
