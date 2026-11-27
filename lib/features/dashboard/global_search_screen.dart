import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/repositories.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

/// Search across leads and visits (`api/GlobalSearch/SearchLead`).
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  bool _loading = false;
  bool _searched = false;

  Future<void> _run(String text) async {
    if (text.trim().length < 2) return;
    setState(() {
      _loading = true;
      _searched = true;
    });
    try {
      final rows = await ref
          .read(dashboardRepositoryProvider)
          .search(text.trim());
      if (mounted) setState(() => _rows = rows);
    } catch (_) {
      if (mounted) setState(() => _rows = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          decoration: InputDecoration(
            hintText: 'Search name, phone, remark'.tr,
            filled: false,
            border: InputBorder.none,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => _run(_controller.text),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
          ? _empty()
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: _rows.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(2, 6, 2, 6),
                    child: Text(
                      '${_rows.length} ${'results'.tr}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                  );
                }
                return _card(context, _rows[i - 1]);
              },
            ),
    );
  }

  Widget _empty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: Brand.heroGradient,
              boxShadow: [
                BoxShadow(
                  color: Brand.violet.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              _searched
                  ? Icons.search_off_rounded
                  : Icons.manage_search_rounded,
              size: 40,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _searched ? 'No results'.tr : 'Search leads & visits'.tr,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Brand.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _searched
                ? 'Try a different name, phone or remark'.tr
                : 'Type at least 2 letters'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: Brand.ink.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _chip(IconData icon, String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Brand.ink.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _card(BuildContext context, Map<String, dynamic> r) {
    // JJ20261023: the API sends the name as customer_associate_name (customer or associate).
    final name = _s(
      r['customer_associate_name'] ??
          r['customer_name'] ??
          r['full_name'] ??
          r['name'],
    );
    final phone = _s(r['mobile_no']);
    final isVisit =
        _s(r['ref_type']).toLowerCase().contains('visit') ||
        _s(r['search_type']).toLowerCase().contains('visit');
    final id = _s(
      isVisit ? (r['visit_id'] ?? r['ref_id']) : (r['lead_id'] ?? r['ref_id']),
    );
    final accent = isVisit ? Brand.amber : Brand.violet;
    final refType = _s(r['ref_type']);
    final remark = _s(r['lead_followup_remark']);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Brand.line),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: id.isEmpty
                ? null
                : () => context.push(
                    '/lead-detail',
                    extra: {'id': id, 'visit': isVisit},
                  ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 5, color: accent),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              InitialAvatar(name, size: 38),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty ? '-' : name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: Brand.ink,
                                      ),
                                    ),
                                    Text(
                                      phone.isEmpty ? '-' : phone,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Brand.ink.withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (refType.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    refType,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              if (phone.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: CallIconButton(
                                    onTap: () => launchUrl(
                                      Uri(scheme: 'tel', path: phone),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (_s(r['search_type']).isNotEmpty ||
                              _s(r['source_name']).isNotEmpty ||
                              _s(r['site_leaded_by']).isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (_s(r['search_type']).isNotEmpty)
                                  _chip(
                                    Icons.label_rounded,
                                    _s(r['search_type']),
                                    accent,
                                  ),
                                if (_s(r['source_name']).isNotEmpty)
                                  _chip(
                                    Icons.campaign_rounded,
                                    _s(r['source_name']),
                                    Brand.blue,
                                  ),
                                if (_s(r['site_leaded_by']).isNotEmpty)
                                  _chip(
                                    Icons.person_rounded,
                                    _s(r['site_leaded_by']),
                                    Brand.teal,
                                  ),
                              ],
                            ),
                          ],
                          if (remark.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Brand.fill,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.format_quote_rounded,
                                    size: 14,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      remark,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Brand.ink.withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
