import 'package:flutter/material.dart';
import '../../core/last_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/search_field.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Loads a paged list of lead/visit/follow-up rows and renders them as cards.
class RecordList extends ConsumerStatefulWidget {
  const RecordList({
    super.key,
    required this.loader,
    required this.isVisit,
    this.pageSize = 20,
  });

  final Future<List<Map<String, dynamic>>> Function(int start, String search)
  loader;
  final bool isVisit;
  final int pageSize;

  @override
  ConsumerState<RecordList> createState() => _RecordListState();
}

class _RecordListState extends ConsumerState<RecordList> {
  final _rows = <Map<String, dynamic>>[];
  final _scroll = ScrollController();
  String _search = '';
  bool _loading = false;
  bool _done = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300) _load();
    });
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (_done && !reset)) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _rows.clear();
        _done = false;
      }
    });
    try {
      final page = await widget.loader(_rows.length + 1, _search);
      _rows.addAll(page);
      if (page.length < widget.pageSize) _done = true;
    } catch (e) {
      _error = e;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _call(Map<String, dynamic> row, String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final refNo = (widget.isVisit ? row['visit_id'] : row['lead_id'])
        .toString();
    await callThenFollowup(phone, {
      'refNo': refNo,
      'type': widget.isVisit ? 2 : 1,
      'statusName': row['inquiry_status_name'],
      'project': row['project_name'],
      'customer': row['customer_name'],
    });
  }

  void _addFollowup(Map<String, dynamic> row) {
    final refNo = (widget.isVisit ? row['visit_id'] : row['lead_id'])
        .toString();
    openAddFollowup(context, {
      'refNo': refNo,
      'type': widget.isVisit ? 2 : 1,
      'statusName': row['inquiry_status_name'],
      'project': row['project_name'],
      'customer': row['customer_name'],
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            style: compactSearchTextStyle,
            decoration: compactSearchDecoration('Search name, phone, project'),
            onSubmitted: (v) {
              _search = v.trim();
              _load(reset: true);
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: _rows.isEmpty && !_loading
                ? ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            _error != null
                                ? 'Could not load. Pull to retry.'
                                : 'No records',
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    itemCount: _rows.length + (_loading ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i >= _rows.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      final r = _rows[i];
                      final phone = (r['dial_phone'] ?? r['customer_phone'])
                          ?.toString();
                      final name = r['customer_name']?.toString() ?? '-';
                      final status = r['inquiry_status_name']?.toString() ?? '';
                      final meta = [
                        r['project_name'],
                        r['source_name'],
                      ].where((e) => e != null && '$e'.isNotEmpty).join(' • ');
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        child: SoftCard(
                          child: Row(
                            children: [
                              InitialAvatar(name),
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
                                    if (meta.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          meta,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: Brand.ink.withValues(
                                              alpha: 0.55,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (status.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: StatusChip(
                                          status,
                                          bg: parseHex(r['colorcode']),
                                          fg: parseHex(r['textcolor']),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  CallIconButton(onTap: () => _call(r, phone)),
                                  const SizedBox(height: 8),
                                  _RoundAction(
                                    icon: Icons.edit_note_rounded,
                                    color: Brand.violet,
                                    onTap: () => _addFollowup(r),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: 21),
    ),
  );
}
