part of 'dashboard_screen.dart';

// "Sellxpert RN" dashboard style: the layout of the React Native app's home screen
// (crm/src/Screens/DashBoard/Dashboard.js) - five sections, each with a title row and
// white count cards; the Follow-up card expands into Lead / Visit tabs and status groups.

const _rnTint = Color(0xFFEAF2FE);
const _rnBorder = Color(0xFFA0C8F0);
const _rnExpandBorder = Color(0xFF69A2F7);
const _rnGreenTint = Color(0xFFCCF6E1);

Color get _rnText => Brand.isDark ? Brand.ink : const Color(0xFF4F4A4A);

class _RnBody extends StatelessWidget {
  const _RnBody({required this.d});

  final DashboardData d;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        children: [
          _RnSection(
            icon: Icons.today_rounded,
            title: 'Today’s Agenda'.tr,
            subtitle: 'Get, Set, Action!'.tr,
            cards: [
              _RnCountCard(
                icon: Icons.place_outlined,
                label: 'Today visit'.tr,
                count: d.today.siteVisit,
                onTap: () => context.push('/leads', extra: {'tab': 4}),
              ),
            ],
            followUp: _RnFollowUp(block: d.today, today: true),
          ),
          _RnSection(
            icon: Icons.pending_actions_rounded,
            title: 'Pending Tasks'.tr,
            subtitle: 'The less you leave, the more you live!'.tr,
            cards: [
              _RnCountCard(
                icon: Icons.place_outlined,
                label: 'Pending visit'.tr,
                count: d.pending.siteVisit,
                onTap: () => context.push('/leads', extra: {'tab': 5}),
              ),
            ],
            followUp: _RnFollowUp(block: d.pending, today: false),
          ),
          _RnSection(
            icon: Icons.bolt_rounded,
            title: 'Fresh Leads'.tr,
            subtitle: 'The less you leave, the more you live!'.tr,
            cards: [
              _RnCountCard(
                icon: Icons.place_outlined,
                label: 'Fresh Leads'.tr,
                count: d.freshLeads,
                onTap: () => context.push('/leads', extra: {'tab': 3}),
              ),
            ],
          ),
          _RnSection(
            icon: Icons.apartment_rounded,
            title: 'Projects'.tr,
            subtitle: 'Collaboration is key..'.tr,
            cards: [
              _RnCountCard(
                icon: Icons.place_outlined,
                label: 'Projects'.tr,
                count: d.projects,
                onTap: () => context.push('/projects'),
              ),
            ],
          ),
          _RnSection(
            icon: Icons.verified_rounded,
            title: 'Bookings'.tr,
            subtitle: 'All your bookings under one umbrella'.tr,
            cards: [
              _RnCountCard(
                icon: Icons.place_outlined,
                label: 'Bookings'.tr,
                count: d.bookings,
                onTap: () => context.push('/bookings'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Icon + bold title + subtitle, followed by the white cards.
class _RnSection extends StatelessWidget {
  const _RnSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.cards,
    this.followUp,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> cards;
  final Widget? followUp;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 24, color: _mBlue),
            const SizedBox(width: 9),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _rnText,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: Text(subtitle, style: TextStyle(fontSize: 12, color: _rnText)),
        ),
        ...cards,
        if (followUp != null) ...[const SizedBox(height: 10), followUp!],
      ],
    ),
  );
}

BoxDecoration _rnCardDecoration({Color? border}) => BoxDecoration(
  color: Brand.card,
  borderRadius: BorderRadius.circular(8),
  border: border == null ? null : Border.all(color: border),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: Brand.isDark ? 0 : 0.12),
      blurRadius: 5,
      offset: const Offset(0, 2),
    ),
  ],
);

/// White 44px row: tinted icon box, bold label, bordered count and a "See more" pill.
class _RnRow extends StatelessWidget {
  const _RnRow({
    required this.icon,
    required this.iconBg,
    required this.label,
    required this.count,
    required this.action,
    this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final String label;
  final int count;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Container(
      height: 48,
      decoration: _rnCardDecoration(),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 28,
            margin: const EdgeInsets.only(left: 8),
            decoration: BoxDecoration(
              color: Brand.isDark ? Brand.line : iconBg,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(icon, size: 17, color: _mBlue),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _rnText,
              ),
            ),
          ),
          Container(
            height: 24,
            padding: const EdgeInsets.only(left: 12, right: 22),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: _rnBorder, width: 0.8),
                top: BorderSide(color: _rnBorder, width: 0.8),
                bottom: BorderSide(color: _rnBorder, width: 0.8),
              ),
              borderRadius: BorderRadius.horizontal(left: Radius.circular(2)),
            ),
            child: PulseCount(
              count,
              color: _rnText,
              fontSize: 13,
              weight: FontWeight.w700,
            ),
          ),
          Container(
            height: 26,
            width: 56,
            margin: const EdgeInsets.only(left: 6, right: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Brand.isDark ? Brand.line : _rnTint,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              action,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w500,
                color: _rnText,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RnCountCard extends StatelessWidget {
  const _RnCountCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _RnRow(
    icon: icon,
    iconBg: _rnTint,
    label: label,
    count: count,
    action: 'See more',
    onTap: onTap,
  );
}

/// Follow-up row that opens into Lead / Visit tabs and the status groups.
class _RnFollowUp extends StatefulWidget {
  const _RnFollowUp({required this.block, required this.today});

  final AgendaBlock block;
  final bool today;

  @override
  State<_RnFollowUp> createState() => _RnFollowUpState();
}

class _RnFollowUpState extends State<_RnFollowUp> {
  bool _open = false;
  bool _lead = true;

  static (String, Color) _group(String code, String name) {
    final c = (code.isEmpty ? name : code).toUpperCase().replaceAll(' ', '_');
    if (c.contains('VERY_INTERESTED')) {
      return ('Very Interested', const Color(0xFF60D669));
    }
    if (c.contains('LESS_INTERESTED')) {
      return ('Less Interested', const Color(0xFF48B6F3));
    }
    if (c.contains('INTERESTED')) {
      return ('Interested', const Color(0xFFFF8F27));
    }
    return ('Other', const Color(0xFF8A94A6));
  }

  Widget _tab(String label, int n, bool lead) {
    final on = _lead == lead;
    return GestureDetector(
      onTap: () => setState(() => _lead = lead),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 5),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: on ? (Brand.isDark ? Brand.line : _rnTint) : Brand.card,
          border: Border.all(color: _rnBorder),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _rnText,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Brand.card,
                borderRadius: BorderRadius.circular(2),
              ),
              child: Text(
                '$n',
                style: const TextStyle(fontSize: 11, color: Color(0xFFCC0D0D)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final leadTotal = b.leadStatuses.fold<int>(0, (a, e) => a + e.count);
    final visitTotal = b.visitStatuses.fold<int>(0, (a, e) => a + e.count);
    final statuses = _lead ? b.leadStatuses : b.visitStatuses;
    final total = leadTotal + visitTotal;
    final tab = widget.today ? 1 : 0;

    // Group statuses the way RN does: Very Interested / Interested / Less Interested.
    final groups = <String, (Color, List<StatusCount>)>{};
    for (final st in statuses) {
      final (name, color) = _group(st.code, st.name);
      groups.putIfAbsent(name, () => (color, []));
      groups[name]!.$2.add(st);
    }
    const order = ['Very Interested', 'Interested', 'Less Interested', 'Other'];

    final head = _RnRow(
      icon: Icons.chat_bubble_outline_rounded,
      iconBg: _rnGreenTint,
      label: 'Follow-up'.tr,
      count: total,
      action: _open ? 'Less' : 'See more',
      onTap: total == 0 ? null : () => setState(() => _open = !_open),
    );
    if (!_open) return head;

    return Container(
      decoration: _rnCardDecoration(border: _rnExpandBorder),
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          head,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                _tab('Lead', leadTotal, true),
                _tab('Visit', visitTotal, false),
              ],
            ),
          ),
          if (statuses.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'No follow-ups in this section'.tr,
                style: TextStyle(color: _rnText.withValues(alpha: 0.6)),
              ),
            )
          else
            for (final g in order)
              if (groups.containsKey(g)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 14,
                        decoration: BoxDecoration(
                          color: groups[g]!.$1,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        g,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: groups[g]!.$1,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    runSpacing: 8,
                    children: [
                      for (final st in groups[g]!.$2)
                        SizedBox(
                          width:
                              (MediaQuery.of(context).size.width - 40 - 28) / 3,
                          child: InkWell(
                            onTap: () => context.push(
                              '/followups',
                              extra: {
                                'tab': tab,
                                'kind': _lead ? 0 : 1,
                                'status': st.id,
                              },
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${st.count}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: _rnText,
                                  ),
                                ),
                                Text(
                                  st.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: _rnText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
        ],
      ),
    );
  }
}
