import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

/// Today's birthdays / anniversaries for associates (1) and customers (2).
class BirthdayScreen extends ConsumerWidget {
  const BirthdayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          'Birthday'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        bottom: TabBar(
          labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          labelColor: Brand.ink,
          unselectedLabelColor: Brand.ink.withValues(alpha: 0.55),
          indicatorColor: Brand.blue,
          tabs: const [
            Tab(text: 'Associate'),
            Tab(text: 'Customer'),
          ],
        ),
      ),
      body: const TabBarView(
        children: [_BirthdayList(kind: 1), _BirthdayList(kind: 2)],
      ),
    ),
  );
}

class _BirthdayList extends ConsumerStatefulWidget {
  const _BirthdayList({required this.kind});

  final int kind;

  @override
  ConsumerState<_BirthdayList> createState() => _BirthdayListState();
}

class _BirthdayListState extends ConsumerState<_BirthdayList>
    with AutomaticKeepAliveClientMixin {
  late Future<List<Map<String, dynamic>>> _future = _load();

  @override
  bool get wantKeepAlive => true;

  Future<List<Map<String, dynamic>>> _load() async {
    final s = ref.read(sessionProvider)!;
    final json = await ref.read(apiProvider).post(
      'api/Comman/GetBirthdayAnniversary',
      {
        'CompanyID': s.companyId,
        'UserId': s.userId,
        'AssociateCustomer': widget.kind,
      },
      ios: true,
    );
    final r = json['Respdata'];
    return r is List
        ? r.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [];
  }

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not open'.tr)));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snap.data ?? [];
        if (rows.isEmpty) {
          return Center(
            child: Text(
              'No birthdays today'.tr,
              style: TextStyle(color: Brand.ink.withValues(alpha: 0.7)),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _future = _load());
            await _future;
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final r = rows[i];
              final name = '${r['full_name'] ?? ''}';
              final phone = '${r['phone1'] ?? ''}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  child: Row(
                    children: [
                      InitialAvatar(name, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Brand.ink,
                              ),
                            ),
                            if (phone.isNotEmpty)
                              Text(
                                'Phone: $phone',
                                style: TextStyle(
                                  color: Brand.ink.withValues(alpha: 0.75),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (phone.isNotEmpty) ...[
                        CallIconButton(onTap: () => _open('tel:$phone')),
                        IconButton(
                          icon: Icon(Icons.sms_rounded, color: Brand.blue),
                          onPressed: () => _open('sms:$phone'),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.chat_rounded,
                            color: Colors.green,
                          ),
                          onPressed: () => _open(
                            'https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
