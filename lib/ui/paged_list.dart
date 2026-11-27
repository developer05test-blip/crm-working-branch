import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/app_log.dart';

import 'search_field.dart';
import 'theme.dart';
import '../core/l10n.dart';

/// Search + infinite-scroll + pull-to-refresh list used by the module screens.
/// [loader] receives the 1-based start row and the search text.
class PagedList extends StatefulWidget {
  const PagedList({
    super.key,
    required this.loader,
    required this.itemBuilder,
    this.pageSize = 20,
    this.searchHint = 'Search',
    this.header,
    this.reloadKey,
    this.gridColumns = 1,
    this.gridAspect = 1.0,
    this.rowFilter,
    this.searchTrailing,
    this.onRowsChanged,
  });

  /// Client-side filter (age filters). Paging still counts the rows the server sent.
  final bool Function(Map<String, dynamic> row)? rowFilter;

  final Future<List<Map<String, dynamic>>> Function(int start, String search)
  loader;
  final Widget Function(BuildContext, Map<String, dynamic>, VoidCallback reload)
  itemBuilder;
  final int pageSize;
  final String searchHint;
  final Widget? header;

  /// Shown beside the search box (e.g. a filter button), as in the lead list design.
  final Widget? searchTrailing;

  /// Called with the rows loaded so far, after every (re)load.
  final void Function(List<Map<String, dynamic>> rows)? onRowsChanged;

  /// >1 shows the rows as a grid with this many columns.
  final int gridColumns;
  final double gridAspect;

  /// Changing this value reloads the list from the first page (e.g. a filter changed).
  final Object? reloadKey;

  @override
  State<PagedList> createState() => _PagedListState();
}

class _PagedListState extends State<PagedList> {
  final _rows = <Map<String, dynamic>>[];
  final _scroll = ScrollController();
  String _search = '';
  int _fetched = 0; // rows received from the server (before rowFilter)
  bool _loading = false;
  bool _done = false;
  bool _failed = false;
  String? _reason;
  bool _refreshing =
      false; // reloading from page 1 while old rows stay on screen

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300) _load();
    });
    _load(reset: true);
  }

  @override
  void didUpdateWidget(PagedList old) {
    super.didUpdateWidget(old);
    if (old.reloadKey != widget.reloadKey) _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int _gen = 0; // bumped by every reset so an older in-flight page is discarded

  Future<void> _load({bool reset = false}) async {
    // A reset (filter changed, record added) must not be swallowed by a load in progress.
    if ((_loading && !reset) || (_done && !reset)) return;
    final gen = reset ? ++_gen : _gen;
    setState(() {
      _loading = true;
      _failed = false;
      _reason = null;
      _refreshing = reset && _rows.isNotEmpty;
      if (reset) _done = false;
    });
    try {
      var start = reset ? 1 : _fetched + 1;
      var added = 0;
      var first = true;
      // A client-side filter can hide a whole page: keep fetching until rows show up.
      for (var guard = 0; guard < 15; guard++) {
        final page = await widget.loader(start, _search);
        if (gen != _gen) return;
        // Replace only once the new page is in, so a reload doesn't flash an empty/skeleton list.
        if (reset && first) {
          _rows.clear();
          _fetched = 0;
        }
        first = false;
        final keep = widget.rowFilter == null
            ? page
            : page.where(widget.rowFilter!).toList();
        _rows.addAll(keep);
        added += keep.length;
        _fetched += page.length;
        start += page.length;
        if (page.length < widget.pageSize) {
          _done = true;
          break;
        }
        if (added > 0 || widget.rowFilter == null) break;
      }
    } catch (e) {
      if (gen != _gen) return;
      AppLog.add('LIST LOAD FAILED: $e');
      _failed = true;
      _reason = serverReason(e);
    } finally {
      if (mounted && gen == _gen) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
        widget.onRowsChanged?.call(List.of(_rows));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  style: compactSearchTextStyle,
                  decoration: compactSearchDecoration(widget.searchHint),
                  onSubmitted: (v) {
                    _search = v.trim();
                    _load(reset: true);
                  },
                ),
              ),
              if (widget.searchTrailing != null) ...[
                const SizedBox(width: 8),
                widget.searchTrailing!,
              ],
            ],
          ),
        ),
        ?widget.header,
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(reset: true),
            child: _rows.isEmpty && !_loading
                ? ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(40),
                        child: Center(
                          child: Text(
                            _failed
                                ? (_reason ?? 'Could not load. Pull to retry.')
                                : 'No records',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Brand.ink.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : widget.gridColumns > 1
                ? GridView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: widget.gridColumns,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: widget.gridAspect,
                    ),
                    itemCount: _rows.length,
                    itemBuilder: (context, i) => widget.itemBuilder(
                      context,
                      _rows[i],
                      () => _load(reset: true),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount:
                        _rows.length + (_loading && !_refreshing ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i >= _rows.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        child: widget.itemBuilder(
                          context,
                          _rows[i],
                          () => _load(reset: true),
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

/// Generic read-only "label: value" view for detail screens whose fields vary.
class DetailFields extends StatelessWidget {
  const DetailFields(
    this.data, {
    super.key,
    this.collapsible = false,
    this.skipKeys = const {},
  });

  final Map<String, dynamic> data;

  /// Lead / visit / booking / customer: drop the technical fields entirely and
  /// keep everything else behind a collapsed "Details" tile.
  final bool collapsible;

  /// Keys already shown elsewhere on the screen (avoids duplicates).
  final Set<String> skipKeys;

  @override
  Widget build(BuildContext context) {
    final seenCodes = <String>{};
    final entries = data.entries
        .where(
          (e) =>
              !(collapsible && _isHiddenKey(e.key)) &&
              !skipKeys.contains(e.key) &&
              !_isIdKey(e.key) &&
              e.value != null &&
              e.value is! Map &&
              e.value is! List &&
              '${e.value}'.trim().isNotEmpty &&
              !_rawCode(e.key, '${e.value}'),
        )
        // Country code is stored twice (mobile and WhatsApp); show each value once.
        .where(
          (e) =>
              !e.key.toLowerCase().contains('country_code') ||
              seenCodes.add('${e.value}'.trim()),
        )
        .toList();
    // The API repeats the same value under several keys (customer_phone / dial_phone...).
    final seenValues = <String>{};
    entries.removeWhere((e) {
      final v = '${e.value}'.trim().toLowerCase();
      return v.length > 3 && !seenValues.add(v);
    });
    // Technical fields stay out of the main list and sit behind an expandable.
    if (collapsible) {
      if (entries.isEmpty) return const SizedBox.shrink();
      return Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          initiallyExpanded: false,
          title: Text(
            'Details'.tr,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Brand.ink,
            ),
          ),
          children: [for (final e in entries) _row(e)],
        ),
      );
    }
    final extra = entries.where((e) => _isExtraKey(e.key)).toList();
    entries.removeWhere((e) => _isExtraKey(e.key));
    return Column(
      children: [
        for (final e in entries) _row(e),
        if (extra.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text(
                'More details'.tr,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              children: [for (final e in extra) _row(e)],
            ),
          ),
      ],
    );
  }

  Widget _row(MapEntry<String, dynamic> e) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 138,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              _label(e.key),
              style: TextStyle(
                fontSize: 12.5,
                color: Brand.ink.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            _show('${e.value}'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  static const _extraKeys = {
    'colorcode',
    'textcolor',
    'permission',
    'countrycode',
    'associateno',
    'filters',
    'leadsvisit',
  };

  static const _hiddenContains = {
    'colorcode',
    'textcolor',
    'countrycode',
    'associateno',
    'filters',
    'leadsvisit',
    'interestedin',
  };
  static const _hiddenExact = {'flattypename', 'bookingadd'};

  /// Fields removed completely from lead / visit / booking / customer details.
  static bool _isHiddenKey(String k) {
    final n = k.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return _hiddenExact.contains(n) || _hiddenContains.any(n.contains);
  }

  /// Colour codes, permission/filter payloads and similar are shown only when
  /// the details are expanded.
  static bool _isExtraKey(String k) {
    final n = k.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    return _extraKeys.any((x) => n.contains(x));
  }

  /// Numeric status / type / owner codes carry no meaning without their lookup name.
  static bool _rawCode(String key, String value) =>
      RegExp(r'^\d+$').hasMatch(value.trim()) &&
      RegExp(
        r'status|type|_by$|^showphone$|^gender$',
        caseSensitive: false,
      ).hasMatch(key);

  static final _isoDate = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::\d{2}(?:\.\d+)?)?Z?$',
  );
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// "2026-11-04T00:00:00" -> "04 Nov 2026", "...T14:42:00" -> "04 Nov 2026, 02:42 PM".
  static String _show(String v) {
    final m = _isoDate.firstMatch(v.trim());
    if (m == null) return v;
    final month = int.parse(m.group(2)!);
    if (month < 1 || month > 12) return v;
    final day = '${m.group(3)} ${_months[month - 1]} ${m.group(1)}';
    final h = int.parse(m.group(4)!);
    final min = m.group(5)!;
    if (h == 0 && min == '00') return day;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$day, ${h12.toString().padLeft(2, '0')}:$min ${h < 12 ? 'AM' : 'PM'}';
  }

  static final _idKey = RegExp(
    r'^(id|ids)$|_ids?$|master_?id',
    caseSensitive: false,
  );
  static final _camelId = RegExp(r'[a-z](Ids?|IDs?)$');

  /// Look like ids but are real values the user wants to see.
  static const _keep = {
    'email_id',
    'emailid',
    'mysponsor_id',
    'sponsor_mysponsor_id',
  };

  /// Internal record ids mean nothing to the user, so detail views hide them.
  static bool _isIdKey(String k) {
    final l = k.toLowerCase();
    if (_keep.contains(l)) return false;
    return _idKey.hasMatch(k) ||
        _camelId.hasMatch(k) ||
        l == 'id' ||
        l.replaceAll('_', '').contains('createdby');
  }

  static String _label(String k) {
    final s = k.replaceAll('_', ' ').trim();
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }
}
