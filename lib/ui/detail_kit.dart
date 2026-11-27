import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';
import 'widgets.dart';
import '../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

String _dt(Object? v) {
  final d = DateTime.tryParse(_s(v));
  return d == null ? _s(v) : DateFormat('dd MMM yyyy, hh:mm a').format(d);
}

/// One action of an [IconActionBar]; a null [onTap] renders it disabled.
class IconAction {
  const IconAction(this.icon, this.label, this.color, this.onTap);

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
}

/// All actions on ONE line, icon only (label is the tooltip), spread evenly.
class IconActionBar extends StatelessWidget {
  const IconActionBar(this.actions, {super.key});

  final List<IconAction> actions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final a in actions)
          Expanded(
            child: Tooltip(
              message: a.label,
              child: InkWell(
                onTap: a.onTap,
                borderRadius: BorderRadius.circular(14),
                child: Opacity(
                  opacity: a.onTap == null ? 0.3 : 1,
                  child: Center(
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            a.color.withValues(alpha: 0.22),
                            a.color.withValues(alpha: 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: a.color.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Icon(a.icon, color: a.color, size: 21),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Gradient hero card for detail pages: avatar, title, subtitle lines, chips and
/// an optional single-line icon action bar underneath.
class DetailHero extends StatelessWidget {
  const DetailHero({
    super.key,
    required this.name,
    this.lines = const [],
    this.chips = const [],
    this.actions = const [],
    this.imageUrl,
  });

  final String name;
  final List<String> lines;
  final List<Widget> chips;
  final List<IconAction> actions;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Brand.ink.withValues(alpha: 0.07),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: Brand.isDark
                    ? [const Color(0xFF1F3A5C), const Color(0xFF24506E)]
                    : [const Color(0xFFE3F1FC), const Color(0xFFF2F8FD)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: -42,
                  top: -48,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Brand.blue.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                Positioned(
                  right: 24,
                  bottom: -50,
                  child: Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Brand.violet.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Brand.card,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Brand.violet.withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: InitialAvatar(name, size: 58, imageUrl: imageUrl),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Brand.ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          for (final l in lines.where((l) => l.isNotEmpty))
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                l,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Brand.ink.withValues(alpha: 0.65),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          if (chips.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: chips,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: IconActionBar(actions),
            ),
        ],
      ),
    );
  }
}

/// Section heading with a small coloured icon.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, this.icon, {super.key, this.trailing});

  final String text;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Brand.violet.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: Brand.violet),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: Brand.ink,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

/// Label / value rows with an icon each, for summary facts.
class FactRows extends StatelessWidget {
  const FactRows(this.rows, {super.key});

  /// (label, value, icon)
  final List<(String, String, IconData)> rows;

  @override
  Widget build(BuildContext context) {
    final shown = rows.where((r) => r.$2.isNotEmpty).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return SoftCard(
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) Divider(height: 14, color: Brand.line),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  shown[i].$3,
                  size: 18,
                  color: Brand.violet.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 92,
                  child: Text(
                    shown[i].$1,
                    style: TextStyle(
                      fontSize: 13,
                      color: Brand.ink.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    shown[i].$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One follow-up as a timeline row (dot + rail on the left, content on the right).
class TimelineTile extends StatelessWidget {
  const TimelineTile({
    super.key,
    required this.status,
    required this.remark,
    required this.when,
    this.next = '',
    this.color,
    this.first = false,
    this.last = false,
    this.by = '',
  });

  final String status;
  final String remark;
  final String when;
  final String next;
  final String by;
  final Color? color;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Brand.violet;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 6,
                  color: first ? Colors.transparent : Brand.line,
                ),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(color: Brand.card, width: 3),
                    boxShadow: [
                      BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 6),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : Brand.line,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (status.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusChip(
                        status,
                        bg: c.withValues(alpha: 0.14),
                        fg: c,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 12,
                          color: Brand.ink.withValues(alpha: 0.45),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          when,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Brand.ink.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (remark.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(remark, style: const TextStyle(height: 1.3)),
                    ),
                  if (next.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_rounded,
                            size: 14,
                            color: Brand.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Next: $next',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Follow-up timeline: shows only the latest follow-up; tap to expand the full
/// history (newest first).
class FollowupTimeline extends StatefulWidget {
  const FollowupTimeline(this.items, {super.key, this.onHistory});

  final List<Map> items;
  final VoidCallback? onHistory;

  @override
  State<FollowupTimeline> createState() => _FollowupTimelineState();
}

class _FollowupTimelineState extends State<FollowupTimeline> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final items = [...widget.items];
    // Newest first, by follow-up date when parseable.
    items.sort((a, b) {
      final da = DateTime.tryParse(_s(a['followup_date']));
      final db = DateTime.tryParse(_s(b['followup_date']));
      if (da == null || db == null) return 0;
      return db.compareTo(da);
    });
    if (items.isEmpty) return const SizedBox.shrink();
    final shown = _open ? items : items.take(1).toList();
    return SoftCard(
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i++)
            TimelineTile(
              status: _s(shown[i]['inquiry_status_name']),
              remark: _s(shown[i]['customer_remark']),
              when: _dt(shown[i]['followup_date']),
              next: _dt(
                shown[i]['next_followup_schedule_at'] ??
                    shown[i]['next_schdule_date'],
              ),
              color: parseHex(shown[i]['colorcode']),
              first: i == 0,
              last: i == shown.length - 1,
            ),
          if (items.length > 1)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _open
                          ? 'Show less'
                          : 'View all ${items.length} follow-ups',
                      style: TextStyle(
                        color: Brand.violet,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Icon(
                      _open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: Brand.violet,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens the dialer / SMS / WhatsApp helpers shared by detail pages.
Future<void> openSms(String phone) =>
    launchUrl(Uri(scheme: 'sms', path: phone));

Future<void> openWhatsApp(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  return launchUrl(
    Uri.parse('https://wa.me/${digits.length == 10 ? '91$digits' : digits}'),
    mode: LaunchMode.externalApplication,
  );
}

Future<void> openDialer(String phone) =>
    launchUrl(Uri(scheme: 'tel', path: phone));

/// First phone-looking value in a record (customer_phone, mobile_no, ...).
String findPhone(Map<String, dynamic> d) {
  for (final k in d.keys) {
    final lk = k.toLowerCase();
    if ((lk.contains('phone') || lk.contains('mobile') || lk == 'contact_no') &&
        !lk.contains('country') &&
        _s(d[k]).trim().isNotEmpty &&
        _s(d[k]) != 'null') {
      return _s(d[k]);
    }
  }
  return '';
}

/// Dark phone strip: number on the left, call / sms / whatsapp / copy icons.
class PhoneBar extends StatelessWidget {
  const PhoneBar(this.phone, {super.key, this.onCall});

  final String phone;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    if (phone.isEmpty) return const SizedBox.shrink();
    Widget btn(IconData i, Color c, VoidCallback f, String tip) => Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Tooltip(
        message: tip,
        child: InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(i, color: Colors.white, size: 19),
          ),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0F14),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MOBILE NUMBER'.tr,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 9.5,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  phone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          btn(
            Icons.call_rounded,
            Brand.royal,
            onCall ?? () => openDialer(phone),
            'Call',
          ),
          btn(Icons.sms_rounded, Brand.blue, () => openSms(phone), 'SMS'),
          btn(
            Icons.chat_rounded,
            const Color(0xFF25D366),
            () => openWhatsApp(phone),
            'WhatsApp',
          ),
          btn(Icons.copy_rounded, const Color(0xFF475569), () {
            Clipboard.setData(ClipboardData(text: phone));
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Number copied'.tr)));
          }, 'Copy'),
        ],
      ),
    );
  }
}

/// Titled card of label / value rows (value right-aligned), like the web CRM.
class InfoSection extends StatelessWidget {
  const InfoSection(
    this.title,
    this.icon,
    this.rows, {
    super.key,
    this.keepEmpty = true,
  });

  final String title;
  final IconData icon;
  final List<(String, String)> rows;
  final bool keepEmpty;

  @override
  Widget build(BuildContext context) {
    final shown = keepEmpty
        ? rows
        : rows.where((r) => r.$2.isNotEmpty).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(
          color: Brand.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Brand.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: Brand.violet),
                const SizedBox(width: 7),
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: Brand.violet,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < shown.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shown[i].$1,
                      style: TextStyle(
                        fontSize: 13,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        shown[i].$2.isEmpty ? '—' : shown[i].$2,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (i < shown.length - 1) Divider(height: 1, color: Brand.line),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small pill used in the header meta row (id, source, date, budget...).
Widget metaChip(String text, {IconData? icon}) => ConstrainedBox(
  constraints: const BoxConstraints(maxWidth: 230),
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: Brand.violet.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: Brand.violet),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Brand.violet,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  ),
);

Widget _kv(String k, String v, {bool strong = false}) => Padding(
  padding: const EdgeInsets.only(top: 5),
  child: Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$k: ',
          style: TextStyle(color: Brand.ink.withValues(alpha: 0.5)),
        ),
        TextSpan(
          text: v,
          style: TextStyle(
            fontWeight: strong ? FontWeight.w600 : FontWeight.w700,
            color: Brand.ink.withValues(alpha: strong ? 0.9 : 0.75),
          ),
        ),
      ],
    ),
    style: const TextStyle(fontSize: 13.5, height: 1.3),
  ),
);

/// Rail entry used by follow-up history and notifications: green check circle,
/// green bold name + (time), optional type chip, bold prefix + text, "Created at".
class HistoryTile extends StatelessWidget {
  const HistoryTile({
    super.key,
    required this.name,
    required this.time,
    this.text = '',
    this.remark = '',
    this.nextDate = '',
    this.by = '',
    this.prefix = '',
    this.tag = '',
    this.tagColor,
    this.createdAt = '',
    this.first = false,
    this.last = false,
    this.unread = false,
    this.onTap,
  });

  final String name;
  final String time;
  final String text;
  final String remark;
  final String nextDate;
  final String by;
  final String prefix;
  final String tag;
  final Color? tagColor;
  final String createdAt;
  final bool first;
  final bool last;
  final bool unread;
  final VoidCallback? onTap;

  static const green = Color(0xFF27AE60);

  Widget _sentence() => Text.rich(
    TextSpan(
      children: [
        if (prefix.isNotEmpty)
          TextSpan(
            text: text.isEmpty ? prefix : '$prefix: ',
            style: TextStyle(fontWeight: FontWeight.w800, color: Brand.ink),
          ),
        TextSpan(text: text),
      ],
    ),
    style: TextStyle(fontSize: 12.5, height: 1.3, color: Brand.ink),
  );

  /// "Next Date: .. | By <name>, Created at: .." meta line (follow-up history).
  Widget _meta() {
    final grey = Brand.ink.withValues(alpha: 0.65);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(
          children: [
            if (nextDate.isNotEmpty) TextSpan(text: 'Next Date: $nextDate'),
            if (by.isNotEmpty) ...[
              if (nextDate.isNotEmpty)
                const TextSpan(
                  text: ' | ',
                  style: TextStyle(color: Color(0xFFE65100)),
                ),
              const TextSpan(
                text: 'By ',
                style: TextStyle(
                  color: Color(0xFFE65100),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const TextSpan(text: ''),
              TextSpan(
                text: by,
                style: const TextStyle(
                  color: green,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            if (createdAt.isNotEmpty)
              TextSpan(
                text:
                    '${nextDate.isNotEmpty || by.isNotEmpty ? ', ' : ''}Created at: $createdAt.',
              ),
          ],
        ),
        style: TextStyle(fontSize: 11, height: 1.4, color: grey),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tc = tagColor ?? Brand.blue;
    return InkWell(
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  Container(
                    width: 3,
                    height: 8,
                    color: first ? Colors.transparent : Brand.line,
                  ),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: unread ? Brand.rose : green,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      unread
                          ? Icons.notifications_active_rounded
                          : Icons.check_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 3,
                      color: last ? Colors.transparent : Brand.line,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: name.isEmpty
                              ? _sentence()
                              : Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: name,
                                        style: const TextStyle(
                                          color: green,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (time.isNotEmpty)
                                        TextSpan(
                                          text: ' ($time)',
                                          style: TextStyle(
                                            color: Brand.ink.withValues(
                                              alpha: 0.6,
                                            ),
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                        ),
                        if (tag.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: tc.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              tag.toUpperCase(),
                              style: TextStyle(
                                color: tc,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (name.isNotEmpty &&
                        (text.isNotEmpty || prefix.isNotEmpty))
                      Text.rich(
                        TextSpan(
                          children: [
                            if (prefix.isNotEmpty)
                              TextSpan(
                                text: '$prefix ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            TextSpan(text: text),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.3,
                          color: Brand.ink,
                        ),
                      ),
                    if (name.isEmpty) _meta(),
                    if (name.isNotEmpty && remark.isNotEmpty)
                      _kv('Remark', remark, strong: true),
                    if (name.isNotEmpty && nextDate.isNotEmpty)
                      _kv('Next follow-up', nextDate),
                    if (name.isNotEmpty && by.isNotEmpty) _kv('By', by),
                    if (name.isNotEmpty && createdAt.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Created at: ',
                                style: TextStyle(
                                  color: Brand.ink.withValues(alpha: 0.5),
                                ),
                              ),
                              TextSpan(
                                text: createdAt,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Brand.ink.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
