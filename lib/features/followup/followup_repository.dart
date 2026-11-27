import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/app_log.dart';
import '../common/list_filter.dart';
import '../leads/leads_repository.dart';

enum FollowupTab { all, today, pending }

extension on FollowupTab {
  int get leadType => switch (this) {
    FollowupTab.all => 0,
    FollowupTab.today => 1,
    FollowupTab.pending => 2,
  };
}

class InquiryStatus {
  InquiryStatus(this.id, this.code, this.name);
  final String id;
  final String code;
  final String name;
}

class FollowupRepository {
  FollowupRepository(this.api, this.userId, this.companyId);

  final ApiClient api;
  final String userId;
  final String companyId;

  Future<List<Map<String, dynamic>>> list(
    FollowupTab tab, {
    int leadsVisit = 0,
    int start = 1,
    int pageSize = 20,
    String search = '',
    String inquiryStatus = '',
    bool downline = false,
    ListFilter? filter,
  }) async {
    // JJ20261023: same status mapping as the lead/visit lists.
    var status = '1';
    var type = tab.leadType;
    final fs = filter?.status ?? '';
    if (fs.isNotEmpty) {
      if (fs == '99') {
        status = '';
      } else if (fs == '999' || fs == 'all') {
        status = '';
      } else {
        status = fs;
      }
    }
    final json = await api.post('api/Followup/GetFollowup', {
      'Self': downline ? 1 : 0,
      'CompanyID': companyId,
      'PreOffset': pageSize,
      'NextOffset': start,
      'UserID': userId,
      'LeadsVisit': leadsVisit,
      'LeadType': type,
      // Today must send 0 (like All): with 1 the server returns every row dated today (16),
      // with 0 it returns the same rows the dashboard's Today's Agenda counts.
      'FollowupDetail': tab == FollowupTab.pending ? tab.leadType : 0,
      'InquiryStatus': inquiryStatus,
      'SearchText': search,
      'Status': status,
      'Project': filter?.ids(F.project) ?? '',
      'Source': filter?.ids(F.source) ?? '',
      'InterestedIn': filter?.ids(F.interested) ?? '',
      'LeadDate': filter?.from ?? '',
      'LeadToDate': filter?.to ?? '',
      'LeadCreatedBy': filter?.ids(F.createdBy) ?? '',
      'LeadAssignBy': filter?.ids(F.assignTo) ?? '',
      'BudgetTo': filter?.ids(F.budget) ?? '',
      'NextFollowupDate': filter?.next ?? '',
    }, ios: true);
    final rows = extractRows(json);
    AppLog.add('Followup list Self=${downline ? 1 : 0} -> ${rows.length} rows');
    return rows;
  }

  /// Exact number of rows behind a tab: pages through the list until a short page.
  Future<int> total(
    FollowupTab tab, {
    int leadsVisit = 0,
    bool downline = false,
  }) async {
    const page = 500;
    var n = 0;
    var start = 1;
    for (var i = 0; i < 40; i++) {
      final rows = await list(
        tab,
        leadsVisit: leadsVisit,
        start: start,
        pageSize: page,
        downline: downline,
      );
      n += rows.length;
      start += rows.length;
      if (rows.length < page) break;
    }
    return n;
  }

  /// Exact number of follow-ups (leads + visits) whose next follow-up falls on [day],
  /// asked from the server for that one date so it is not capped like the dashboard lists.
  Future<int> countOn(DateTime day) async {
    final f = ListFilter(nextFollowup: day);
    var n = 0;
    for (final kind in [0, 1]) {
      try {
        final rows = await list(
          FollowupTab.all,
          leadsVisit: kind,
          pageSize: 200,
          filter: f,
        );
        for (final r in rows) {
          final at = DateTime.tryParse(
            '${r['next_followup_schedule_at'] ?? ''}',
          );
          // Count only rows really due that day, in case the server ignores the filter.
          if (at != null &&
              at.year == day.year &&
              at.month == day.month &&
              at.day == day.day) {
            n++;
          }
        }
      } catch (_) {}
    }
    return n;
  }

  /// [kind]: 1 = lead, 2 = visit. Same source as the RN Add Followup screen:
  /// the shared dropdown API, keys `inquiry_status_Lead` / `inquiry_status_Visit`.
  Future<List<InquiryStatus>> statuses(int kind) async {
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
    final raw = data is Map
        ? data[kind == 2 ? 'inquiry_status_Visit' : 'inquiry_status_Lead']
        : null;
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .where((e) => e['inquiry_status_code'] != 'ALL')
        .map(
          (e) => InquiryStatus(
            e['inquiry_status_id'].toString(),
            (e['inquiry_status_code'] ?? '').toString(),
            (e['inquiry_status_name'] ?? '').toString(),
          ),
        )
        .toList();
  }

  /// [type]: 1 = lead, 2 = visit, 3 = booking. Returns an error message, or null on success.
  Future<String?> add({
    required String refNo,
    required int type,
    required String remark,
    required String statusId,
    required DateTime next,
    String project = '',
    String budgetTo = '',
    int stage = 1,
  }) async {
    final now = DateTime.now();
    final when = next.isBefore(now) ? now : next;
    final Map<String, dynamic> json;
    try {
      json = await api.post(
        'api/followup',
        _followupBody(
          now: now,
          when: when,
          type: type,
          remark: remark,
          refNo: refNo,
          statusId: statusId,
          project: project,
          budgetTo: budgetTo,
          stage: stage,
        ),
        retry: false,
        timeout: const Duration(seconds: 5),
      );
    } on SessionExpired {
      rethrow;
    } catch (e) {
      AppLog.add('Add followup failed: $e');
      return networkMessage(e);
    }
    return json['StatusCode'] == 200
        ? null
        : json['Message']?.toString() ?? 'Failed';
  }

  Map<String, dynamic> _followupBody({
    required DateTime now,
    required DateTime when,
    required int type,
    required String remark,
    required String refNo,
    required String statusId,
    required String project,
    required String budgetTo,
    required int stage,
  }) {
    return {
      'followup_id': '0',
      'followup_date': DateFormat('MM-dd-yyyy, hh:mm a').format(now),
      'followup_type': type,
      'customer_remark': remark,
      'ref_no': refNo,
      'next_schdule_date': DateFormat('MM-dd-yyyy,hh:mm a').format(when),
      'followup_status': statusId,
      'IsAPICalling': true,
      'next_schdule_time': DateFormat('hh:mm a').format(when),
      'project_name': project,
      'budget_to': budgetTo,
      'stage': stage,
    };
  }
}
