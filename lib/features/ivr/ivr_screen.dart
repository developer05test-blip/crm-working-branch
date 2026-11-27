import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/last_page.dart';
import '../../core/providers.dart';
import '../../ui/dialogs.dart';
import '../../ui/sheet_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

/// IVR call log (`api/IVRCalling/GetIVRCalling/{userId}`), as in the RN IVR screen.
final _ivrProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((
  ref,
) async {
  final api = ref.watch(apiProvider);
  final s = ref.watch(sessionProvider)!;
  final json = await api.post('api/IVRCalling/GetIVRCalling/${s.userId}', {});
  final r = json['Result'];
  final list = r is List ? r : (r is Map ? (r['Data'] ?? r['data']) : null);
  return list is List
      ? list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
});

String _ago(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  if (diff.inDays < 30)
    return '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
  return DateFormat('dd MMM yyyy').format(d);
}

class IvrScreen extends ConsumerWidget {
  const IvrScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.watch(_ivrProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'IVR Calls'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(_ivrProvider.future),
        child: calls.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: Text(
                    e is SessionExpired
                        ? 'Session expired. Please sign in again.'
                        : 'Could not load. Pull to retry.',
                    style: TextStyle(color: Brand.ink.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            ],
          ),
          data: (rows) => rows.isEmpty
              ? ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Text(
                          'No calls'.tr,
                          style: TextStyle(
                            color: Brand.ink.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: rows.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _CallTile(row: rows[i]),
                  ),
                ),
        ),
      ),
    );
  }
}

class _CallTile extends StatelessWidget {
  const _CallTile({required this.row});

  final Map<String, dynamic> row;

  bool get _missed => _s(row['CallStatus']).toLowerCase() == 'missed';

  @override
  Widget build(BuildContext context) {
    final when = DateTime.tryParse(_s(row['FromDateTime']));
    final seconds = int.tryParse(_s(row['Duration'])) ?? -1;
    final color = _missed ? Brand.rose : Brand.violet;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      onTap: () => _showActions(context),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _missed ? Icons.call_missed_rounded : Icons.call_received_rounded,
              color: color,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _s(row['FromNumber']),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _missed ? Brand.rose : Brand.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (when != null) DateFormat('hh:mm a').format(when),
                    if (when != null) _ago(when),
                    if (!_missed && seconds >= 0)
                      '${seconds ~/ 60} min ${(seconds % 60).toString().padLeft(2, '0')} sec',
                  ].join(' • '),
                  style: TextStyle(
                    fontSize: 12,
                    color: Brand.ink.withValues(alpha: 0.6),
                  ),
                ),
                Text(
                  [
                    if (when != null) DateFormat('dd MMM yyyy').format(when),
                    if (_s(row['ToNumber']).isNotEmpty)
                      'To ${_s(row['ToNumber'])}',
                  ].join(' • '),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Brand.ink.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.info_outline_rounded,
              color: Brand.ink.withValues(alpha: 0.6),
            ),
            onPressed: () => _showActions(context),
          ),
        ],
      ),
    );
  }

  void _showActions(BuildContext context) {
    final number = _s(row['FromNumber']);
    final digits = number.replaceAll(RegExp(r'[^0-9]'), '');
    final local = digits.length > 10
        ? digits.substring(digits.length - 10)
        : digits;
    final leadId = _s(row['Lead_Id']);
    final hasLead = leadId.isNotEmpty && leadId != '0';
    final recording = _s(row['Recording']);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheet) {
        Widget action(IconData icon, String label, VoidCallback onTap) =>
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SheetOption(
                icon: icon,
                label: label,
                onTap: () {
                  Navigator.pop(sheet);
                  onTap();
                },
              ),
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHeader(
                icon: Icons.phone_in_talk_rounded,
                title: number,
                subtitle: 'Choose an action',
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              ),
              action(Icons.call_rounded, 'Call', () {
                if (hasLead) {
                  callThenFollowup(number, {
                    'refNo': leadId,
                    'type': 1,
                    'statusName': row['inquiry_status_name'],
                    'project': row['project_name'],
                    'customer': row['customer_name'] ?? number,
                  });
                } else {
                  launchUrl(Uri(scheme: 'tel', path: number));
                }
              }),
              if (!hasLead)
                action(Icons.group_add_rounded, 'Add new Lead', () {
                  context.push(
                    '/lead-form',
                    extra: {'visit': false, 'phone': local, 'name': ''},
                  );
                }),
              if (hasLead)
                action(Icons.add_alarm_rounded, 'Add follow-up', () {
                  openAddFollowup(context, {
                    'refNo': leadId,
                    'type': 1,
                    'statusName': row['inquiry_status_name'],
                    'project': row['project_name'],
                    'customer': row['customer_name'] ?? number,
                  });
                }),
              if (recording.isNotEmpty)
                action(
                  Icons.play_circle_outline_rounded,
                  'Play recording',
                  () async {
                    final ok = await launchUrl(
                      Uri.parse(recording),
                      mode: LaunchMode.externalApplication,
                    );
                    if (!ok && context.mounted)
                      toast(context, 'Could not open recording'.tr);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}
