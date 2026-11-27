import '../../core/app_log.dart';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api_client.dart';
import '../../core/session.dart';
import '../common/modules_repository.dart';
import 'dashboard_insights.dart';

class StatusCount {
  StatusCount(this.id, this.code, this.name, this.count);
  final String id;
  final String code;
  final String name;
  final int count;
}

class AgendaBlock {
  AgendaBlock({
    this.siteVisit = 0,
    this.followUp = 0,
    this.leadStatuses = const [],
    this.visitStatuses = const [],
  });
  final int siteVisit;
  final int followUp;
  final List<StatusCount> leadStatuses;
  final List<StatusCount> visitStatuses;
}

class DashboardData {
  DashboardData({
    this.banners = const [],
    required this.today,
    required this.pending,
    this.freshLeads = 0,
    this.projects = 0,
    this.bookings = 0,
  });
  final List<String> banners;
  final AgendaBlock today;
  final AgendaBlock pending;
  final int freshLeads;
  final int projects;
  final int bookings;
}

class NotificationItem {
  NotificationItem(
    this.senderId,
    this.senderName,
    this.message,
    this.read,
    this.when, [
    this.raw = const {},
  ]);
  final Map<String, dynamic> raw;
  final String senderId;
  final String senderName;
  final String message;
  final bool read;
  final String when;
}

class CompanyOption {
  CompanyOption(this.id, this.name);
  final String id;
  final String name;
}

/// Dashboard, notifications, search, profile, company switch and logout.
class DashboardRepository {
  DashboardRepository(this.api, this.session);

  final ApiClient api;
  final Session session;

  static const _notificationBase = 'http://finalnotification.siplcloud.com/';
  static const _syncKey = 'last_sync_dash';

  int _int(Object? v) => int.tryParse('${v ?? 0}') ?? 0;

  // The API has used both `inquiry_status_Id` and `inquiry_status_id` spellings.
  Object? _pick(Map e, List<String> keys) {
    for (final k in keys) {
      if (e[k] != null) return e[k];
    }
    final lower = {for (final k in e.keys) '$k'.toLowerCase(): e[k]};
    for (final k in keys) {
      final v = lower[k.toLowerCase()];
      if (v != null) return v;
    }
    return null;
  }

  List<StatusCount> _statuses(Object? raw) => raw is List
      ? raw
            .whereType<Map>()
            .map(
              (e) => StatusCount(
                '${_pick(e, ['inquiry_status_Id', 'inquiry_status_id']) ?? ''}',
                '${_pick(e, ['inquiry_status_Code', 'inquiry_status_code']) ?? ''}',
                '${_pick(e, ['inquiry_status_name']) ?? ''}',
                _int(_pick(e, ['Count', 'count'])),
              ),
            )
            .toList()
      : const [];

  AgendaBlock _block(Object? raw) {
    final m = raw is Map ? raw : const {};
    final lead = _statuses(_pick(m, ['LeadFollowUpDetailCount']));
    final visit = _statuses(_pick(m, ['VisitFollowUpDetailCount']));
    var followUp = _int(_pick(m, ['FollowUpCount']));
    // Some roles (e.g. associates) get the per-status breakdown but no total: add it up.
    if (followUp == 0) {
      followUp =
          lead.fold<int>(0, (a, b) => a + b.count) +
          visit.fold<int>(0, (a, b) => a + b.count);
    }
    return AgendaBlock(
      siteVisit: _int(_pick(m, ['SiteVisitCount'])),
      followUp: followUp,
      leadStatuses: lead,
      visitStatuses: visit,
    );
  }

  /// [self]: 1 when the "Downline" switch is on, else 0.
  Future<DashboardData> dashboard({int self = 0}) async {
    final json = await api.get(
      'api/Dashboard/GetDashboard?CompanyID=${session.companyId}&UserID=${session.userId}&Self=$self',
      ios: true,
    );
    final d = json['Respdata'];
    final map = d is Map ? d : const {};
    final counts = map['DashBoardCounts'] is Map
        ? map['DashBoardCounts'] as Map
        : const {};
    int single(String k) =>
        counts[k] is Map ? _int((counts[k] as Map)['SiteVisitCount']) : 0;
    final banner = map['Banner'];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_syncKey, DateTime.now().toIso8601String());
    return DashboardData(
      banners: banner is List
          ? banner.map((e) => '$e').where((e) => e.isNotEmpty).toList()
          : const [],
      today: _block(_pick(counts, ['TodayAgenda'])),
      pending: _block(_pick(counts, ['PendingTask', 'PendingTasks'])),
      freshLeads: single('FreshLead'),
      projects: single('Projects'),
      bookings: single('Bookings'),
    );
  }

  /// Lead-to-visit funnel. [period]: today | week | month | custom (then [from] / [to] as
  /// yyyy-MM-dd); [teamwise] adds the downline.
  Future<ConversionStats> leadFunnel(
    String period, {
    bool teamwise = false,
    String? from,
    String? to,
  }) async {
    final q = StringBuffer('period=$period');
    if (teamwise) q.write('&teamwise=1');
    if (period == 'custom') q.write('&fromdate=$from&todate=$to');
    final json = await api.get(
      'api/presale/LeadReport/GetLeadToVisitFunnel?$q',
    );
    final r = json['Result'];
    if (json['Status'] != true || r is! Map) {
      throw Exception('${json['Message'] ?? 'Funnel unavailable'}');
    }
    return ConversionStats.fromApi(r);
  }

  /// Re-inquiry counts per period: {today, week, month} -> count.
  Future<Map<String, int>> reInquirySummary({bool teamwise = false}) async {
    final json = await api.get(
      'api/presale/LeadReport/GetReInquirySummary${teamwise ? '?teamwise=1' : ''}',
    );
    final r = json['Result'];
    if (json['Status'] != true || r is! Map) {
      throw Exception('${json['Message'] ?? 'Re-inquiry unavailable'}');
    }
    int n(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    return {
      'today': n(r['Today']),
      'week': n(r['ThisWeek']),
      'month': n(r['ThisMonth']),
    };
  }

  /// Assign-lead counts per period: {today|week|month} -> [self, byOthers, total].
  Future<Map<String, List<int>>> assignLeadSummary({
    bool teamwise = false,
  }) async {
    final json = await api.get(
      'api/presale/LeadReport/GetAssignLeadSummary${teamwise ? '?teamwise=1' : ''}',
    );
    final r = json['Result'];
    if (json['Status'] != true || r is! Map) {
      throw Exception('${json['Message'] ?? 'Assign summary unavailable'}');
    }
    int n(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    List<int> one(Object? v) {
      final m = v is Map ? v : const {};
      return [
        n(m['SelfAssigned']),
        n(m['AssignedByOthers']),
        n(m['TotalAssigned']),
      ];
    }

    return {
      'today': one(r['Today']),
      'week': one(r['ThisWeek']),
      'month': one(r['ThisMonth']),
    };
  }

  Future<DateTime?> lastSync() async {
    final raw = (await SharedPreferences.getInstance()).getString(_syncKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  // ----------------------------------------------------------- notifications

  Future<Map<String, dynamic>> _notify(String path) async {
    final res = await Dio().get(
      '$_notificationBase$path',
      options: Options(
        headers: {
          'Authorization': 'Bearer ${session.bearerToken}',
          'User-Token': session.userToken,
          'Company-Id': session.companyId,
          'X-Request-Origin': '1',
        },
        // Decode the body ourselves so a non-JSON content type does not fail the call.
        responseType: ResponseType.plain,
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    final raw = res.data;
    final decoded = raw is String
        ? (raw.trim().isEmpty ? null : jsonDecode(raw))
        : raw;
    return decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};
  }

  String get _ids =>
      'OrgID=${session.orgId}&CityID=${session.cityId}&BranchID=${session.branchId}';

  Future<int> notificationCount() async {
    if (session.orgId.isEmpty) return 0;
    final json = await _notify(
      'Notification/GetNotificationCount?RefUserID=${session.userId}_${session.orgId}&$_ids',
    );
    final d = json['Respdata'];
    if (d is num) return d.toInt();
    if (d is List && d.isNotEmpty && d.first is Map) {
      final first = d.first as Map;
      return _int(first.values.isEmpty ? 0 : first.values.first);
    }
    if (d is Map && d.isNotEmpty) return _int(d.values.first);
    return _int(d);
  }

  Future<List<NotificationItem>> notifications() async {
    if (session.orgId.isEmpty) return const [];
    final json = await _notify(
      'Notification/GetNotificationLastDays?UserId=${session.userId}_${session.orgId}&$_ids&Days=10',
    );
    final d = json['Respdata'];
    final table = d is Map ? d['Table'] : null;
    if (table is! List) return const [];
    return table.whereType<Map>().map((e) {
      final read = e['ReadMsg'];
      return NotificationItem(
        '${e['SenderID']}',
        '${e['SenderName'] ?? ''}',
        '${e['MessageContent'] ?? e['NotificationKeys'] ?? ''}',
        read == true || '$read' == '1' || '$read'.toLowerCase() == 'true',
        '${e['entrydatetime'] ?? ''}',
        Map<String, dynamic>.from(e),
      );
    }).toList();
  }

  Future<void> markRead(String senderId) async {
    await _notify('Notification/ReadNotification?SenderID=$senderId&$_ids');
  }

  // ------------------------------------------------------------------ search

  Future<List<Map<String, dynamic>>> search(String text) async {
    final json = await api.post('api/GlobalSearch/SearchLead', {
      'search_text': text,
      'user_id': session.userId,
    }, ios: true);
    final r = json['Result'];
    return r is List
        ? r.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : const [];
  }

  // ----------------------------------------------------------------- profile

  Future<Map<String, dynamic>> profile() async {
    final json = await api.get('api/user/${session.userId}/mobile');
    final r = json['Result'];
    return r is Map ? Map<String, dynamic>.from(r) : {};
  }

  /// Switches the "Assign lead" availability flag (1 on, 0 off).
  Future<bool> setAssignLead(bool on) async {
    final json = await api.post('api/UpdateLeadUserMobile/${on ? 1 : 0}', {});
    AppLog.add('Assign lead ${on ? 'ON' : 'OFF'} -> $json');
    // RN never checks the reply, and the endpoint answers with different code fields, so
    // only an explicit failure code counts as failed.
    final code = json['StatusCode'] ?? json['RespCode'] ?? json['Status'];
    if (code == null) return true;
    return '$code' == '200' ||
        '$code' == '100' ||
        '$code'.toLowerCase() == 'true';
  }

  Future<bool> assignLeadEnabled() async {
    final date = DateTime.now();
    final d =
        '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}-${date.year}';
    final json = await api.get(
      'api/GetAttendancefordate?date=$d&userid=${session.userId}',
    );
    return '${json['RecordCount']}' == '1';
  }

  // ----------------------------------------------------------------- company

  Future<bool> multiCompany() async {
    final json = await api.get('api/mobile/companysetting');
    final r = json['Result'];
    if (json['RecordCount'] == 1) return true;
    if (r is List) {
      for (final e in r.whereType<Map>()) {
        if ('${e['key'] ?? e['Key'] ?? e['setting_key']}' == 'multi_company') {
          final v = e['value'] ?? e['Value'] ?? e['setting_value'];
          return '$v' == '1' || '$v'.toLowerCase() == 'true';
        }
      }
    }
    return false;
  }

  Future<List<CompanyOption>> companies() async {
    final json = await api.get('api/getddlCompany');
    final r = json['Result'];
    return r is List
        ? r.whereType<Map>().map((e) {
            final id = e['id'] ?? e['company_id'] ?? e['CompanyID'];
            final name =
                e['company_name'] ?? e['name'] ?? e['CompanyName'] ?? '';
            return CompanyOption('$id', '$name');
          }).toList()
        : const [];
  }

  /// Switches company. The server re-authenticates, so the password is needed; it is
  /// sent once and never stored. Returns the new session, or throws the server message.
  Future<Session> changeCompany(
    String companyId,
    String email,
    String password,
  ) async {
    final json = await api.post('api/change-company', {
      'email_id': email,
      'user_password': password,
      'company_id': companyId,
    });
    if (json['StatusCode'] != 200 || json['Result'] is! Map) {
      throw ApiResult(
        false,
        '${json['Message'] ?? 'Could not change company'}',
      );
    }
    final r = json['Result'] as Map;
    final user = (r['UserDetail'] ?? const {}) as Map;
    final next = Session(
      baseUrl: session.baseUrl,
      baseUrlIos: session.baseUrlIos,
      userToken: '${r['UserToken'] ?? session.userToken}',
      bearerToken: '${r['AccessToken']?['token'] ?? session.bearerToken}',
      userId: '${user['id'] ?? session.userId}',
      companyId: '${user['company_id'] ?? companyId}',
      userName: '${user['full_name'] ?? session.userName}',
      orgId: '${r['Notification']?['OrgID'] ?? session.orgId}',
      cityId: '${r['Notification']?['CityID'] ?? session.cityId}',
      branchId: '${r['Notification']?['BranchID'] ?? session.branchId}',
    );
    await next.save();
    return next;
  }

  Future<void> logout() async {
    try {
      await api.post('api/logout', {'user_id': session.userId});
    } catch (_) {}
  }
}
