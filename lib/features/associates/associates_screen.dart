import 'package:flutter/material.dart';
import '../../ui/fancy_menu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/detail_kit.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../common/list_filter.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

/// First non-empty value among [keys] (the API names the photo differently per endpoint).
String _first(Map<String, dynamic> r, List<String> keys) {
  for (final k in keys) {
    final v = _s(r[k]);
    if (v.isNotEmpty && v != 'null') return v;
  }
  return '';
}

class AssociatesScreen extends ConsumerStatefulWidget {
  const AssociatesScreen({super.key});

  @override
  ConsumerState<AssociatesScreen> createState() => _AssociatesScreenState();
}

class _AssociatesScreenState extends ConsumerState<AssociatesScreen> {
  int _status = 1; // 1 = active, 0 = inactive
  int _reload = 0;
  ListFilter _filter = ListFilter(); // JJ20261023

  Future<void> _toggle(Map<String, dynamic> r) async {
    final active = _s(r['user_status']) == '1';
    final ok = await confirm(
      context,
      'Do you want to ${active ? 'deactivate' : 'activate'} the associate?',
    );
    if (!ok || !mounted) return;
    final res = await ref
        .read(associateRepositoryProvider)
        .setActive(_s(r['associate_id']), !active);
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Done' : 'Failed') : res.message,
    );
    if (res.ok) setState(() => _reload++);
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    if (!await confirm(context, 'Are you sure you want to delete?') ||
        !mounted) {
      return;
    }
    final res = await ref
        .read(associateRepositoryProvider)
        .delete(_s(r['associate_id']));
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Deleted' : 'Failed') : res.message,
    );
    if (res.ok) setState(() => _reload++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(associateRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Associates'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          HeaderAddButton(
            onTap: () async {
              final saved = await context.push<bool>('/associates/form');
              if (saved == true) setState(() => _reload++);
            },
          ),
        ],
      ),
      body: PagedList(
        reloadKey: '$_status-$_reload-${_filter.signature}',
        searchHint: 'Search associate',
        searchTrailing: FilterButton(
          kind: FilterKind.associate,
          filter: _filter,
          onChanged: (f) => setState(() => _filter = f),
        ),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 1, label: Text('Active'.tr)),
                    ButtonSegment(value: 0, label: Text('Inactive'.tr)),
                  ],
                  selected: {_status},
                  onSelectionChanged: (s) => setState(() => _status = s.first),
                ),
              ),
            ],
          ),
        ),
        loader: (start, search) => repo.list(
          start: start,
          search: search,
          status: _status,
          filter: _filter,
        ),
        itemBuilder: (context, r, reload) {
          final name = _s(r['full_name']);
          final phone = _s(r['phone1']);
          final active = _s(r['user_status']) == '1';
          final isOwner = _s(r['associate_id']) == '1';
          // Nobody can delete or deactivate their own account from this list.
          final me = ref.read(sessionProvider);
          final isSelf =
              me != null &&
              ([
                    'associate_id',
                    'user_id',
                    'id',
                    'uid',
                  ].any((k) => _s(r[k]).isNotEmpty && _s(r[k]) == me.userId) ||
                  (me.userName.isNotEmpty &&
                      _s(r['full_name']).trim().toLowerCase() ==
                          me.userName.trim().toLowerCase()));
          return Container(
            decoration: BoxDecoration(
              color: Brand.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Brand.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => context.push(
                  '/associates/detail',
                  extra: {'id': _s(r['associate_id']), 'name': name},
                ),
                child: Container(
                  // Plain white card: no tint / shadow.
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Row(
                    children: [
                      InitialAvatar(
                        name,
                        imageUrl: _first(r, const [
                          'associate_profile_pic',
                          'profile_pic_url',
                          'profile_pic',
                          'profile_image_path',
                        ]),
                      ),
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
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Brand.ink,
                              ),
                            ),
                            if (phone.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.phone_rounded,
                                      size: 13,
                                      color: Brand.ink.withValues(alpha: 0.5),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      phone,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Brand.ink.withValues(
                                          alpha: 0.75,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (_s(r['role_name']).isNotEmpty)
                                  StatusChip(_s(r['role_name'])),
                                if (_s(
                                  r['applicant_designation_name'],
                                ).isNotEmpty)
                                  StatusChip(
                                    _s(r['applicant_designation_name']),
                                    bg: Brand.blue.withValues(alpha: 0.14),
                                    fg: Brand.blue,
                                  ),
                                StatusChip(
                                  active ? 'Active' : 'Inactive',
                                  bg: (active ? Brand.teal : Brand.rose)
                                      .withValues(alpha: 0.15),
                                  fg: active ? Brand.teal : Brand.rose,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (phone.isNotEmpty)
                        CallIconButton(
                          onTap: () =>
                              launchUrl(Uri(scheme: 'tel', path: phone)),
                        ),
                      if (!isOwner)
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'toggle') _toggle(r);
                            if (v == 'delete') _delete(r);
                            if (v == 'edit') {
                              final saved = await context.push<bool>(
                                '/associates/form',
                                extra: {'id': _s(r['associate_id'])},
                              );
                              if (saved == true) reload();
                            }
                          },
                          itemBuilder: (_) => [
                            if (active) fancyMenuItem('edit', 'Edit'.tr),
                            if (!isSelf) ...[
                              fancyMenuItem(
                                'toggle',
                                active
                                    ? 'Deactivate associate'
                                    : 'Activate associate',
                              ),
                              fancyMenuItem('delete', 'Delete'.tr),
                            ],
                          ],
                        ),
                    ],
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

class AssociateDetailScreen extends ConsumerWidget {
  const AssociateDetailScreen({
    super.key,
    required this.id,
    required this.name,
  });

  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: ref.read(associateRepositoryProvider).detail(id),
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
              DetailHero(
                name: name,
                lines: [
                  _af(snap.data!, ['associate_email', 'email']),
                ],
                chips: [
                  if (_af(snap.data!, ['associate_id', 'id']).isNotEmpty)
                    metaChip(
                      '#${_af(snap.data!, ['associate_id', 'id'])}',
                      icon: Icons.tag_rounded,
                    ),
                  if (_af(snap.data!, [
                    'associate_type_name',
                    'designation',
                  ]).isNotEmpty)
                    metaChip(
                      _af(snap.data!, ['associate_type_name', 'designation']),
                      icon: Icons.workspace_premium_rounded,
                    ),
                ],
              ),
              PhoneBar(findPhone(snap.data!)),
              const SizedBox(height: 14),
              InfoSection('Associate details', Icons.badge_rounded, [
                ('Name', name),
                ('Company', _af(snap.data!, ['company_name', 'firm_name'])),
                ('PAN', _af(snap.data!, ['pan_no', 'pan'])),
                ('Joined', _af(snap.data!, ['created_at', 'joining_date'])),
              ]),
              InfoSection('Contact information', Icons.phone_rounded, [
                ('Phone', findPhone(snap.data!)),
                ('Email', _af(snap.data!, ['associate_email', 'email'])),
                (
                  'Address',
                  _af(snap.data!, [
                    'address',
                    'associate_address',
                    'city_name',
                  ]),
                ),
              ]),
              SoftCard(child: DetailFields(snap.data!, collapsible: true)),
            ],
          );
        },
      ),
    );
  }
}

String _af(Map<String, dynamic> d, List<String> keys) {
  for (final k in keys) {
    final v = '${d[k] ?? ''}'.trim();
    if (v.isNotEmpty && v != 'null') return v;
  }
  return '';
}
