import 'package:flutter/material.dart';
import '../../ui/fancy_menu.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/pdf_opener.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/paged_list.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

bool _can(Map<String, dynamic> perm, String key) =>
    perm[key] == true || perm[key] == 1;

/// Quotation list: search, mine/team toggle, print (PDF), edit and delete, as in RN.
class QuotationScreen extends ConsumerStatefulWidget {
  const QuotationScreen({super.key});

  @override
  ConsumerState<QuotationScreen> createState() => _QuotationScreenState();
}

class _QuotationScreenState extends ConsumerState<QuotationScreen> {
  int _reload = 0;
  int _team = 0;
  Map<String, dynamic> _perm = {};

  Future<void> _delete(Map<String, dynamic> r) async {
    if (!await confirm(context, 'Are you sure you want to delete?')) return;
    final res = await ref
        .read(quotationRepositoryProvider)
        .delete(_s(r['QuotationId']));
    if (!mounted) return;
    toast(
      context,
      res.message.isEmpty ? (res.ok ? 'Deleted' : 'Failed') : res.message,
    );
    if (res.ok) setState(() => _reload++);
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final saved = await context.push<bool>(
      '/quotation/form',
      extra: {'item': r},
    );
    if (saved == true) setState(() => _reload++);
  }

  Future<void> _print(Map<String, dynamic> r) => openPdf(
    context,
    _s(r['PDF_URL']),
    name: 'Quotation_${_s(r['QuotationNumber'])}',
  );

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(quotationRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Quotation'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (_perm.isEmpty || _can(_perm, 'is_add'))
            HeaderAddButton(
              onTap: () async {
                final saved = await context.push<bool>('/quotation/form');
                if (saved == true) setState(() => _reload++);
              },
            ),
        ],
      ),
      body: PagedList(
        reloadKey: '$_reload-$_team',
        pageSize: 10,
        searchHint: 'Search customer, project, unit',
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: SegmentedButton<int>(
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(
                value: 0,
                label: Text('My'.tr),
                icon: Icon(Icons.person_rounded),
              ),
              ButtonSegment(
                value: 1,
                label: Text('Team'.tr),
                icon: Icon(Icons.groups_rounded),
              ),
            ],
            selected: {_team},
            onSelectionChanged: (s) => setState(() => _team = s.first),
          ),
        ),
        loader: (start, search) async {
          final page = await repo.list(
            page: (start - 1) ~/ 10,
            search: search,
            team: _team,
          );
          if (page.permission.isNotEmpty && mounted && _perm.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _perm = page.permission);
            });
          }
          return page.rows;
        },
        itemBuilder: (context, r, reload) => _QuotationCard(
          row: r,
          perm: _perm,
          onEdit: () => _edit(r),
          onDelete: () => _delete(r),
          onPrint: () => _print(r),
        ),
      ),
    );
  }
}

class _QuotationCard extends StatelessWidget {
  const _QuotationCard({
    required this.row,
    required this.perm,
    required this.onEdit,
    required this.onDelete,
    required this.onPrint,
  });

  final Map<String, dynamic> row;
  final Map<String, dynamic> perm;
  final VoidCallback onEdit, onDelete, onPrint;

  @override
  Widget build(BuildContext context) {
    final d = row['QuotationDetail'] is Map
        ? Map<String, dynamic>.from(row['QuotationDetail'] as Map)
        : <String, dynamic>{};
    final date = DateTime.tryParse(_s(row['QuotationDate']));
    final unit = [
      d['Plot'],
      d['RowHouse'],
      d['Flat'],
    ].map(_s).firstWhere((e) => e.isNotEmpty, orElse: () => '');

    Widget pill(IconData icon, String text) => text.isEmpty
        ? const SizedBox.shrink()
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Brand.blue.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13, color: Brand.blue),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Brand.ink,
                    ),
                  ),
                ),
              ],
            ),
          );
    final cost = _s(row['TotalAmount']);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Brand.line),
        boxShadow: [
          BoxShadow(
            color: Brand.violet.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Gradient header: quotation number, date and the actions menu.
            Container(
              padding: const EdgeInsets.fromLTRB(12, 2, 2, 2),
              decoration: BoxDecoration(gradient: Brand.heroGradient),
              child: Row(
                children: [
                  const Icon(
                    Icons.request_quote_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _s(row['QuotationNumber']),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  if (date != null)
                    Text(
                      DateFormat('dd MMM yyyy').format(date),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                  Theme(
                    data: Theme.of(context).copyWith(
                      iconTheme: const IconThemeData(color: Colors.white),
                    ),
                    child: PopupMenuButton<String>(
                      iconColor: Colors.white,
                      padding: EdgeInsets.zero,
                      onSelected: (v) {
                        if (v == 'print') onPrint();
                        if (v == 'edit') onEdit();
                        if (v == 'delete') onDelete();
                      },
                      itemBuilder: (_) => [
                        if (_can(perm, 'is_print'))
                          fancyMenuItem('print', 'Print'.tr),
                        if (_can(perm, 'is_edit'))
                          fancyMenuItem('edit', 'Edit'.tr),
                        if (_can(perm, 'is_delete'))
                          fancyMenuItem('delete', 'Delete'.tr),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      InitialAvatar(_s(row['Customer']), size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _s(row['Customer']).toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Brand.ink,
                              ),
                            ),
                            Text(
                              _s(row['CustomerNumber']),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Brand.ink.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (cost.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF16A34A,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '₹ $cost',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF16A34A),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      pill(Icons.apartment_rounded, _s(d['Project'])),
                      pill(Icons.home_work_rounded, unit),
                      pill(Icons.badge_rounded, _s(row['Associate'])),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
