import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/repositories.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../leads/lead_api.dart';
import 'modules_repository.dart';
import '../../core/l10n.dart';

// JJ20261023: shared filter model + sheet, with the same filter fields per list as the RN
// Filter screen (FilterPages/Filter.js).

enum FilterKind { lead, fresh, closed, visit, customer, associate, booking }

/// Keys for the multi-select fields.
class F {
  static const project = 'project';
  static const source = 'source';
  static const budget = 'budget';
  static const interested = 'interested';
  static const assignTo = 'assignTo';
  static const createdBy = 'createdBy';
  static const profession = 'profession';
  static const role = 'role';
  static const designation = 'designation';
  static const associate = 'associate';
}

/// Age buckets in days: id -> (label, min, max). max null = open ended.
const ageBuckets = <String, (String, int, int?)>{
  '0': ('Today', 0, 0),
  '1-3': ('1 - 3 days', 1, 3),
  '4-7': ('4 - 7 days', 4, 7),
  '8-15': ('8 - 15 days', 8, 15),
  '16-30': ('16 - 30 days', 16, 30),
  '31-60': ('31 - 60 days', 31, 60),
  '61+': ('Over 60 days', 61, null),
};

/// Days between [from] and today (never negative), or null when unknown.
int? _daysSince(Object? raw) {
  final t = DateTime.tryParse('${raw ?? ''}'.trim());
  if (t == null) return null;
  final now = DateTime.now();
  final d = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  return d < 0 ? 0 : d;
}

/// Parses the server text such as "5 DAYS AGO", "1 WEEK AGO", "3 MONTHS AGO".
int? _parseAgeText(Object? raw) {
  final t = '${raw ?? ''}'.trim().toLowerCase();
  if (t.isEmpty || t == 'null') return null;
  if (t.contains('today') || t.contains('just') || t.contains('now')) return 0;
  if (t.contains('yesterday')) return 1;
  final m = RegExp(
    r'(\d+)\s*(minute|min|hour|hr|day|week|month|year)',
  ).firstMatch(t);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  return switch (m.group(2)!) {
    'day' => n,
    'week' => n * 7,
    'month' => n * 30,
    'year' => n * 365,
    _ => 0,
  };
}

int? leadAgeDays(Map<String, dynamic> r) =>
    _parseAgeText(r['lead_age']) ??
    _daysSince(r['lead_date'] ?? r['customer_registration_date']);

int? visitAgeDays(Map<String, dynamic> r) =>
    _parseAgeText(r['visit_age']) ?? _daysSince(r['visit_date']);

int? followupAgeDays(Map<String, dynamic> r) =>
    _parseAgeText(r['followup_age']) ??
    _daysSince(r['followup_date'] ?? r['last_followup_date']);

/// A row with an unknown age never matches an active age filter.
bool ageInBucket(int? days, String bucket) {
  if (bucket.isEmpty) return true;
  final b = ageBuckets[bucket];
  if (b == null) return true;
  if (days == null) return false;
  return days >= b.$2 && (b.$3 == null || days <= b.$3!);
}

class _Field {
  const _Field(this.key, this.label);
  final String key;
  final String label;
}

/// Which fields each list offers, in RN's order.
const _multiFields = {
  FilterKind.lead: [
    _Field(F.project, 'Project'),
    _Field(F.source, 'Source'),
    _Field(F.budget, 'Budget upto'),
    _Field(F.interested, 'Interested in'),
    _Field(F.assignTo, 'Assign to'),
    _Field(F.createdBy, 'Lead created by'),
  ],
  FilterKind.fresh: [
    _Field(F.project, 'Project'),
    _Field(F.source, 'Source'),
    _Field(F.budget, 'Budget upto'),
    _Field(F.interested, 'Interested in'),
    _Field(F.assignTo, 'Assign to'),
    _Field(F.createdBy, 'Lead created by'),
  ],
  FilterKind.closed: [
    _Field(F.project, 'Project'),
    _Field(F.source, 'Source'),
    _Field(F.budget, 'Budget upto'),
    _Field(F.interested, 'Interested in'),
    _Field(F.assignTo, 'Assign to'),
    _Field(F.createdBy, 'Lead created by'),
  ],
  FilterKind.visit: [
    _Field(F.project, 'Project'),
    _Field(F.source, 'Source'),
    _Field(F.budget, 'Budget upto'),
    _Field(F.interested, 'Interested in'),
    _Field(F.assignTo, 'Site visit by'),
  ],
  FilterKind.customer: [
    _Field(F.createdBy, 'Created by'),
    _Field(F.profession, 'Profession'),
  ],
  FilterKind.associate: [
    _Field(F.associate, 'Associate'),
    _Field(F.role, 'Role'),
    _Field(F.designation, 'Applicant designation'),
  ],
  FilterKind.booking: [
    _Field(F.project, 'Project'),
    _Field(F.associate, 'Associate'),
  ],
};

const _statusOptions = {
  FilterKind.lead: [
    ('999', 'All'),
    ('1', 'Pending'),
    ('2', 'Visited'),
    ('4', 'Closed after visit'),
    ('99', 'Assigned lead'),
  ],
  FilterKind.visit: [
    ('all', 'All'),
    ('1', 'Pending'),
    ('2', 'Booked'),
    ('3', 'Closed'),
  ],
  FilterKind.associate: [('2', 'All'), ('1', 'Active'), ('0', 'Deactive')],
  // Same ids as the RN booking filter (9999 = approval pending, 8888 = rejected).
  FilterKind.booking: [
    ('0', 'All'),
    ('2', 'Hold'),
    ('3', 'Booked'),
    ('5', 'Registry'),
    ('6', 'Cancelled'),
    ('9999', 'Pending'),
    ('8888', 'Rejected'),
  ],
};

bool _hasNextFollowup(FilterKind k) =>
    k == FilterKind.lead || k == FilterKind.visit || k == FilterKind.booking;
bool _hasRange(FilterKind k) => true;

/// Age filters offered per list: lead lists get lead + follow-up age,
/// visit lists get visit + lead + follow-up age.
bool _hasLeadAge(FilterKind k) =>
    k == FilterKind.lead || k == FilterKind.fresh || k == FilterKind.visit;
bool _hasFollowupAge(FilterKind k) =>
    k == FilterKind.lead || k == FilterKind.fresh || k == FilterKind.visit;
bool _hasVisitAge(FilterKind k) => k == FilterKind.visit;

String _rangeLabel(FilterKind k) =>
    k == FilterKind.closed ? 'Created date' : 'From - to date';

class ListFilter {
  ListFilter({
    Map<String, Map<String, String>>? picks,
    this.range,
    this.nextFollowup,
    this.status = '',
    this.leadAge = '',
    this.followupAge = '',
    this.visitAge = '',
  }) : picks = picks ?? {};

  /// Age bucket ids (see [ageBuckets]); empty = any.
  String leadAge;
  String followupAge;
  String visitAge;

  /// key -> (id -> name)
  final Map<String, Map<String, String>> picks;
  DateTimeRange? range;
  DateTime? nextFollowup;
  String status;

  ListFilter copy() => ListFilter(
    picks: {for (final e in picks.entries) e.key: Map.of(e.value)},
    range: range,
    nextFollowup: nextFollowup,
    status: status,
    leadAge: leadAge,
    followupAge: followupAge,
    visitAge: visitAge,
  );

  String ids(String key) => (picks[key]?.keys ?? const <String>[]).join(',');

  static final _f = DateFormat('yyyy/MM/dd');
  String get from => range == null ? '' : _f.format(range!.start);
  String get to => range == null ? '' : _f.format(range!.end);
  String get next => nextFollowup == null ? '' : _f.format(nextFollowup!);

  int get activeCount =>
      picks.values.where((m) => m.isNotEmpty).length +
      (range != null ? 1 : 0) +
      (nextFollowup != null ? 1 : 0) +
      (status.isNotEmpty ? 1 : 0) +
      (leadAge.isNotEmpty ? 1 : 0) +
      (followupAge.isNotEmpty ? 1 : 0) +
      (visitAge.isNotEmpty ? 1 : 0);

  bool get hasAge =>
      leadAge.isNotEmpty || followupAge.isNotEmpty || visitAge.isNotEmpty;

  /// Client-side age filters: the server has no age parameter, so rows are checked here.
  bool matchesAge(Map<String, dynamic> row) {
    if (!hasAge) return true;
    return ageInBucket(leadAgeDays(row), leadAge) &&
        ageInBucket(followupAgeDays(row), followupAge) &&
        ageInBucket(visitAgeDays(row), visitAge);
  }

  /// Stable text used as a reload key for lists.
  String get signature =>
      '${picks.entries.map((e) => '${e.key}:${e.value.keys.join('.')}').join('|')}#$from#$to#$next#$status#$leadAge#$followupAge#$visitAge';
}

class _Options {
  _Options(this.lead, this.roles, this.designations);
  final LeadFormLists lead;
  final List<LeadChoice> roles;
  final List<LeadChoice> designations;

  List<LeadChoice> forKey(String key) => switch (key) {
    F.project => lead.projects,
    F.source => lead.sources,
    F.budget => lead.budgets,
    F.interested => lead.interestedIn,
    F.assignTo || F.createdBy || F.associate => lead.assignees,
    F.profession => lead.professions,
    F.role => roles,
    F.designation => designations,
    _ => const [],
  };
}

Future<_Options> _load(WidgetRef ref, FilterKind kind) async {
  final lead = await ref.read(leadApiProvider).formLists();
  var roles = const <LeadChoice>[];
  var designations = const <LeadChoice>[];
  if (kind == FilterKind.associate) {
    try {
      final a = await ref.read(associateRepositoryProvider).formLists();
      roles = [for (final c in a.roles) LeadChoice(c.id, c.name)];
      designations = [for (final c in a.designations) LeadChoice(c.id, c.name)];
    } catch (_) {}
  }
  return _Options(lead, roles, designations);
}

/// Opens the filter sheet. Returns the new filter, or null when dismissed.
Future<ListFilter?> showListFilter(
  BuildContext context,
  WidgetRef ref,
  FilterKind kind,
  ListFilter current,
) {
  return showModalBottomSheet<ListFilter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Brand.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _FilterSheet(
      kind: kind,
      initial: current.copy(),
      loader: () => _load(ref, kind),
    ),
  );
}

/// Icon button with an "active filters" badge.
class FilterButton extends ConsumerWidget {
  const FilterButton({
    super.key,
    required this.kind,
    required this.filter,
    required this.onChanged,
  });

  final FilterKind kind;
  final ListFilter filter;
  final ValueChanged<ListFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = filter.activeCount;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final r = await showListFilter(context, ref, kind, filter);
            if (r != null) onChanged(r);
          },
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Brand.tint(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Brand.tint(0.25)),
            ),
            child: Icon(Icons.tune_rounded, size: 18, color: Brand.violet),
          ),
        ),
        if (n > 0)
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Brand.rose,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$n',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.kind,
    required this.initial,
    required this.loader,
  });

  final FilterKind kind;
  final ListFilter initial;
  final Future<_Options> Function() loader;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final ListFilter _f = widget.initial;
  late final Future<_Options> _options = widget.loader();

  String _summary(String key) {
    final m = _f.picks[key];
    if (m == null || m.isEmpty) return 'All';
    return m.values.join(', ');
  }

  Future<void> _pickMulti(_Field field, List<LeadChoice> items) async {
    final selected = Map<String, String>.from(_f.picks[field.key] ?? {});
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) =>
          _MultiPicker(title: field.label, items: items, selected: selected),
    );
    if (ok == true) setState(() => _f.picks[field.key] = selected);
  }

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      context: context,
      firstDate: DateTime(2018),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _f.range,
    );
    if (r != null) setState(() => _f.range = r);
  }

  Future<void> _pickNext() async {
    final d = await showDatePicker(
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      context: context,
      fieldHintText: "dd/mm/yyyy",
      fieldLabelText: "Enter date (dd/mm/yyyy)",
      initialDate: _f.nextFollowup ?? DateTime.now(),
      firstDate: DateTime(2018),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _f.nextFollowup = d);
  }

  Widget _ageRow(String title, String value, ValueChanged<String> onPick) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final e in ageBuckets.entries)
                  ChoiceChip(
                    label: Text(e.value.$1),
                    selected: value == e.key,
                    showCheckmark: false,
                    selectedColor: Brand.violet,
                    backgroundColor: Brand.violet.withValues(alpha: 0.06),
                    side: BorderSide(
                      color: value == e.key
                          ? Brand.violet
                          : Brand.violet.withValues(alpha: 0.18),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    labelStyle: TextStyle(
                      color: value == e.key ? Colors.white : Brand.ink,
                      fontWeight: FontWeight.w600,
                    ),
                    // Tapping the selected chip clears it.
                    onSelected: (_) => onPick(value == e.key ? '' : e.key),
                  ),
              ],
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final fields = _multiFields[widget.kind] ?? const [];
    final statuses = _statusOptions[widget.kind];
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: Brand.heroGradient,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filters'.tr,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Brand.ink,
                        ),
                      ),
                      Text(
                        _f.activeCount == 0
                            ? 'Narrow down the list'
                            : '${_f.activeCount} applied',
                        style: TextStyle(
                          fontSize: 12,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  onPressed: () => Navigator.pop(context, ListFilter()),
                  label: Text('Clear filter'.tr),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<_Options>(
              future: _options,
              builder: (context, snap) {
                final loading = snap.connectionState != ConnectionState.done;
                final opts = snap.data;
                return ListView(
                  controller: scroll,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    if (loading) const LinearProgressIndicator(),
                    for (final f in fields)
                      _FilterTile(
                        icon: Icons.filter_list_rounded,
                        title: f.label,
                        value: _summary(f.key),
                        active: (_f.picks[f.key] ?? {}).isNotEmpty,
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: Brand.ink.withValues(alpha: 0.4),
                        ),
                        onTap: opts == null
                            ? null
                            : () => _pickMulti(f, opts.forKey(f.key)),
                      ),
                    if (_hasNextFollowup(widget.kind))
                      _FilterTile(
                        icon: Icons.event_repeat_rounded,
                        title: 'Next follow-up date'.tr,
                        value: _f.nextFollowup == null
                            ? 'Any'
                            : DateFormat(
                                'dd MMM yyyy',
                              ).format(_f.nextFollowup!),
                        active: _f.nextFollowup != null,
                        trailing: _f.nextFollowup == null
                            ? Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                                color: Brand.ink.withValues(alpha: 0.4),
                              )
                            : InkWell(
                                onTap: () =>
                                    setState(() => _f.nextFollowup = null),
                                child: const Icon(Icons.close_rounded),
                              ),
                        onTap: _pickNext,
                      ),
                    if (_hasRange(widget.kind))
                      _FilterTile(
                        icon: Icons.date_range_rounded,
                        title: _rangeLabel(widget.kind),
                        value: _f.range == null
                            ? 'Any'
                            : '${DateFormat('dd MMM yyyy').format(_f.range!.start)} - ${DateFormat('dd MMM yyyy').format(_f.range!.end)}',
                        active: _f.range != null,
                        trailing: _f.range == null
                            ? Icon(
                                Icons.date_range_rounded,
                                size: 18,
                                color: Brand.ink.withValues(alpha: 0.4),
                              )
                            : InkWell(
                                onTap: () => setState(() => _f.range = null),
                                child: const Icon(Icons.close_rounded),
                              ),
                        onTap: _pickRange,
                      ),
                    if (_hasVisitAge(widget.kind))
                      _ageRow(
                        'Visit age',
                        _f.visitAge,
                        (v) => setState(() => _f.visitAge = v),
                      ),
                    if (_hasLeadAge(widget.kind))
                      _ageRow(
                        'Lead age',
                        _f.leadAge,
                        (v) => setState(() => _f.leadAge = v),
                      ),
                    if (_hasFollowupAge(widget.kind))
                      _ageRow(
                        'Follow-up age',
                        _f.followupAge,
                        (v) => setState(() => _f.followupAge = v),
                      ),
                    if (statuses != null) ...[
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
                        child: Text(
                          'Status'.tr,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final s in statuses)
                              ChoiceChip(
                                label: Text(s.$2),
                                selected: _f.status == s.$1,
                                showCheckmark: false,
                                selectedColor: Brand.violet,
                                backgroundColor: Brand.violet.withValues(
                                  alpha: 0.06,
                                ),
                                side: BorderSide(
                                  color: _f.status == s.$1
                                      ? Brand.violet
                                      : Brand.violet.withValues(alpha: 0.18),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                labelStyle: TextStyle(
                                  color: _f.status == s.$1
                                      ? Colors.white
                                      : Brand.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) =>
                                    setState(() => _f.status = s.$1),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: GradientButton(
              label: 'Show result'.tr,
              icon: Icons.search_rounded,
              onPressed: () => Navigator.pop(context, _f),
            ),
          ),
        ],
      ),
    );
  }
}

class _MultiPicker extends StatefulWidget {
  const _MultiPicker({
    required this.title,
    required this.items,
    required this.selected,
  });

  final String title;
  final List<LeadChoice> items;
  final Map<String, String> selected;

  @override
  State<_MultiPicker> createState() => _MultiPickerState();
}

class _MultiPickerState extends State<_MultiPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.items
        .where((c) => c.name.toLowerCase().contains(_q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      gradient: Brand.heroGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.checklist_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(widget.selected.clear),
                    child: Text('Clear'.tr),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search'.tr,
                ),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text('No options'.tr))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final c = shown[i];
                        return CheckboxListTile(
                          activeColor: Brand.violet,
                          controlAffinity: ListTileControlAffinity.trailing,
                          value: widget.selected.containsKey(c.id),
                          title: Text(c.name),
                          onChanged: (v) => setState(() {
                            v == true
                                ? widget.selected[c.id] = c.name
                                : widget.selected.remove(c.id);
                          }),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: GradientButton(
                label: 'Apply'.tr,
                icon: Icons.check_rounded,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded row of the filter sheet: icon chip, title, current value and a trailing action.
class _FilterTile extends StatelessWidget {
  const _FilterTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.active,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final bool active;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = active ? Brand.violet : Brand.ink.withValues(alpha: 0.55);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: active ? Brand.violet.withValues(alpha: 0.07) : Brand.fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active ? Brand.violet.withValues(alpha: 0.35) : Brand.line,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 19, color: c),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.w600 : null,
                          color: active
                              ? Brand.violet
                              : Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
