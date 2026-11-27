import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_log.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/repositories.dart';
import '../../ui/detail_kit.dart';
import 'dashboard_repository.dart';
import '../../core/l10n.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  late Future<List<NotificationItem>> _future = ref
      .read(dashboardRepositoryProvider)
      .notifications();

  /// Opens the screen a notification is about. The row's keys vary, so the target is read
  /// from whichever id / type fields are present, falling back to the message text.
  void _open(NotificationItem n) {
    final r = n.raw;
    AppLog.add('Notification tap: $r');
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = '${r[k] ?? ''}'.trim();
        if (v.isNotEmpty && v != '0' && v != 'null') return v;
      }
      return '';
    }

    // RN reads the target from NotificationKeys, e.g. "LeadID : 123" / "VisitID : 45".
    final key = RegExp(
      r'^\s*(\w+)\W+(\d+)',
    ).firstMatch('${r['NotificationKeys'] ?? ''}');
    if (key != null) {
      final kind = key.group(1)!;
      final kid = key.group(2)!;
      switch (kind) {
        case 'LeadID':
          context.push('/lead-detail', extra: {'id': kid, 'visit': false});
          return;
        case 'VisitID':
          context.push('/lead-detail', extra: {'id': kid, 'visit': true});
          return;
        case 'BookingID':
          context.push(
            '/bookings/detail',
            extra: {'id': kid, 'name': n.senderName},
          );
          return;
        case 'ProjectID':
          context.push('/projects');
          return;
      }
    }

    final text =
        '${pick(['NotificationKeys', 'NotificationType', 'ModuleName', 'Type'])} ${n.message}'
            .toLowerCase();
    final visitId = pick(['VisitID', 'VisitId', 'visit_id']);
    final leadId = pick(['LeadID', 'LeadId', 'lead_id']);
    final ref = pick(['RefNo', 'RefID', 'ReferenceID', 'ReferenceId', 'ID']);
    final isVisit = visitId.isNotEmpty || text.contains('visit');
    final id = isVisit
        ? (visitId.isNotEmpty ? visitId : ref)
        : (leadId.isNotEmpty ? leadId : ref);
    final bookingId = pick(['BookingID', 'BookingId', 'booking_id']);
    if (text.contains('booking') || bookingId.isNotEmpty) {
      final bid = bookingId.isNotEmpty ? bookingId : ref;
      if (bid.isNotEmpty) {
        context.push(
          '/bookings/detail',
          extra: {'id': bid, 'name': n.senderName},
        );
      } else {
        context.push('/bookings');
      }
      return;
    }
    // Lead / visit and their follow-ups all open that record's detail.
    if (id.isNotEmpty) {
      context.push('/lead-detail', extra: {'id': id, 'visit': isVisit});
      return;
    }
    if (text.contains('follow')) {
      context.push('/followups', extra: {'tab': 0, 'kind': isVisit ? 1 : 0});
      return;
    }
    if (isVisit) {
      context.push('/visits');
      return;
    }
    if (text.contains('lead')) {
      context.push('/leads');
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Notifications'.tr,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<List<NotificationItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            final e = snap.error;
            AppLog.add('Notifications failed: $e');
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  e is DioException
                      ? 'Could not load notifications\n(${e.response?.statusCode ?? e.type.name}: ${e.message})'
                      : 'Could not load notifications',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final rows = snap.data ?? [];
          if (rows.isEmpty)
            return Center(
              child: Text('No notifications in the last 10 days'.tr),
            );
          return RefreshIndicator(
            onRefresh: () async {
              final next = ref
                  .read(dashboardRepositoryProvider)
                  .notifications();
              setState(() {
                _future = next;
              });
              try {
                await next;
              } catch (_) {}
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final n = rows[i];
                final when = n.when.replaceFirst('T', ' ');
                return HistoryTile(
                  name: n.senderName,
                  time: '',
                  text: n.message,
                  createdAt: when,
                  unread: !n.read,
                  first: i == 0,
                  last: i == rows.length - 1,
                  onTap: () async {
                    try {
                      await ref
                          .read(dashboardRepositoryProvider)
                          .markRead(n.senderId);
                    } catch (_) {}
                    if (mounted) _open(n);
                    if (mounted) {
                      final next = ref
                          .read(dashboardRepositoryProvider)
                          .notifications();
                      setState(() {
                        _future = next;
                      });
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
