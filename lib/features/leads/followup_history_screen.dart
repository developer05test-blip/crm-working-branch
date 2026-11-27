import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/repositories.dart';
import '../../ui/detail_kit.dart';
import '../../ui/theme.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _dt(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy, hh:mm a').format(d);
}

class FollowupHistoryScreen extends ConsumerWidget {
  const FollowupHistoryScreen({
    super.key,
    required this.refNo,
    required this.type,
    required this.name,
  });

  final String refNo;
  final int type;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          type == 2 ? 'Visit Followup History' : 'Lead Followup History',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: ref.read(leadApiProvider).followupHistory(refNo, type),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Could not load history'.tr));
          }
          final rows = snap.data ?? [];
          if (rows.isEmpty) return Center(child: Text('No follow-ups yet'.tr));
          String by(Map<String, dynamic> r) {
            for (final k in [
              'followup_by_name',
              'created_by_name',
              'followup_by',
              'user_name',
              'added_by',
              'employee_name',
            ]) {
              if (_s(r[k]).isNotEmpty && _s(r[k]) != 'null') return _s(r[k]);
            }
            return name;
          }

          final tag = type == 2 ? 'Visit' : 'Lead';
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(2, 14, 14, 24),
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final r = rows[i];
              final status = _s(r['inquiry_status_name']).trim();
              final next = _dt(
                r['next_followup_schedule_at'] ?? r['next_schdule_date'],
              );
              final created = _dt(
                r['created_at'] ?? r['created_date'] ?? r['followup_date'],
              );
              final remark = _s(r['customer_remark']).trim();
              final createdBy = _s(r['created_by_name']).trim().isNotEmpty
                  ? _s(r['created_by_name']).trim()
                  : by(r);
              return HistoryTile(
                name: '',
                time: '',
                tag: tag,
                tagColor: type == 2 ? Brand.amber : Brand.blue,
                prefix: status,
                text: remark,
                nextDate: next,
                by: createdBy,
                createdAt: created,
                first: i == 0,
                last: i == rows.length - 1,
              );
            },
          );
        },
      ),
    );
  }
}
