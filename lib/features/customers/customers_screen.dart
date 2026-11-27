import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import '../../ui/fancy_menu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/detail_kit.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../common/list_filter.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _date(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? '' : DateFormat('dd MMM yyyy').format(d);
}

/// The id the customer APIs expect (RN: `customer_master_id`; `uid` is only a phone-visibility flag).
String _customerId(Map<String, dynamic> r) =>
    _s(r['customer_master_id']).isNotEmpty
    ? _s(r['customer_master_id'])
    : _s(r['uid']);

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  int _reload = 0;
  ListFilter _filter = ListFilter(); // JJ20261023
  Map<String, bool> _perm = {};

  bool _can(String key) => _perm.isEmpty || _perm[key] == true;

  Future<void> _delete(Map<String, dynamic> r) async {
    if (!await confirm(context, 'Are you sure you want to delete?')) return;
    final res = await ref
        .read(customerRepositoryProvider)
        .delete(_customerId(r));
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Deleted' : 'Failed') : res.message,
    );
    if (res.ok) setState(() => _reload++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(customerRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Customers'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_can('Add'))
            HeaderAddButton(
              onTap: () async {
                final saved = await context.push<bool>('/customers/form');
                if (saved == true) setState(() => _reload++);
              },
            ),
        ],
      ),
      body: PagedList(
        reloadKey: '$_reload-${_filter.signature}',
        searchHint: 'Search customer name or phone',
        searchTrailing: FilterButton(
          kind: FilterKind.customer,
          filter: _filter,
          onChanged: (f) => setState(() => _filter = f),
        ),
        // The customer API is zero-based: offset = rows already loaded.
        loader: (start, search) async {
          final rows = await repo.list(
            start: start - 1,
            search: search,
            filter: _filter,
          );
          if (repo.permission.isNotEmpty &&
              mounted &&
              !mapEquals(_perm, repo.permission)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _perm = Map.of(repo.permission));
            });
          }
          return rows;
        },
        itemBuilder: (context, r, reload) {
          final name = _s(r['customer_name']);
          final phone = _s(r['customer_phone']);
          // RN shows the number only when uid == 1; otherwise it is masked.
          final canSeePhone = _s(r['uid']) == '1';
          // Cards use the brand blue only (no per-letter colours).
          final accent = Brand.violet; // the original blue accent
          final regDate = _date(r['customer_register_date']);
          final by = _s(r['customer_created_by']);
          Widget chip(IconData icon, String text, {Color? color}) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: (color ?? Brand.ink).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 12,
                  color: color ?? Brand.ink.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: color ?? Brand.ink.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ],
            ),
          );
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              color: Brand.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Brand.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.push(
                    '/customers/detail',
                    extra: {'id': _customerId(r), 'name': name},
                  ),
                  child: Container(
                    // Plain white card: no tint / shadow.
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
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
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: Brand.ink,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (phone.isNotEmpty)
                                    chip(
                                      Icons.phone_rounded,
                                      canSeePhone ? phone : '**********',
                                      color: accent,
                                    ),
                                  if (regDate.isNotEmpty)
                                    chip(Icons.event_rounded, regDate),
                                  if (by.isNotEmpty)
                                    chip(Icons.person_rounded, by),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (phone.isNotEmpty && canSeePhone)
                          CallIconButton(
                            onTap: () =>
                                launchUrl(Uri(scheme: 'tel', path: phone)),
                          ),
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') {
                              final saved = await context.push<bool>(
                                '/customers/form',
                                extra: {'id': _customerId(r)},
                              );
                              if (saved == true) reload();
                            } else if (v == 'lead') {
                              context.push(
                                '/lead-form',
                                extra: {
                                  'visit': false,
                                  'phone': phone,
                                  'name': name,
                                  'customerId': _customerId(r),
                                  'whatsapp': _s(r['customer_whatsapp']),
                                },
                              );
                            } else if (v == 'delete') {
                              _delete(r);
                            }
                          },
                          itemBuilder: (_) => [
                            if (_can('AddLead'))
                              fancyMenuItem('lead', 'Add new Lead'.tr),
                            if (_can('Edit')) fancyMenuItem('edit', 'Edit'.tr),
                            if (_can('Delete'))
                              fancyMenuItem('delete', 'Delete'.tr),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.id, required this.name});

  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: ref.read(customerRepositoryProvider).detail(id),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || (snap.data ?? {}).isEmpty) {
            return Center(child: Text('Could not load details'.tr));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ..._sections(snap.data!, name),
              SoftCard(child: DetailFields(snap.data!, collapsible: true)),
            ],
          );
        },
      ),
    );
  }
}

String _f(Map<String, dynamic> d, List<String> keys) {
  for (final k in keys) {
    final v = '${d[k] ?? ''}'.trim();
    if (v.isNotEmpty && v != 'null') return v;
  }
  return '';
}

List<Widget> _sections(Map<String, dynamic> d, String name) {
  final phone = findPhone(d);
  return [
    DetailHero(
      name: name,
      lines: [
        _f(d, ['customer_email_id', 'email']),
      ],
      chips: [
        if (_f(d, ['customer_id', 'id']).isNotEmpty)
          metaChip('#${_f(d, ['customer_id', 'id'])}', icon: Icons.tag_rounded),
        if (_f(d, ['source_name']).isNotEmpty)
          metaChip(_f(d, ['source_name']), icon: Icons.campaign_rounded),
      ],
    ),
    PhoneBar(phone),
    const SizedBox(height: 14),
    InfoSection('Customer details', Icons.badge_rounded, [
      ('Name', name),
      ('Profession', _f(d, ['profession_name', 'profession'])),
      ('Birth date', _f(d, ['birth_date', 'customer_birth_date', 'dob'])),
      ('Registered', _f(d, ['customer_registration_date', 'created_at'])),
    ]),
    InfoSection('Contact information', Icons.phone_rounded, [
      ('Phone', phone),
      ('WhatsApp', _f(d, ['customer_whatsapp', 'whatsapp_no'])),
      ('Email', _f(d, ['customer_email_id', 'email'])),
      ('Address', _f(d, ['customer_address', 'address', 'city_name'])),
    ]),
  ];
}
