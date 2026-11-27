part of 'dashboard_screen.dart';

// Graphs and the appointments calendar of the compact dashboard.

String _initials(String n) {
  final parts = n
      .trim()
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((e) => e[0].toUpperCase()).join();
}

Color _pillColor(String status) =>
    Brand.accents[status.hashCode.abs() % Brand.accents.length];

/// Fresh leads: total, new today, a bar per day for the last 8 days and Today / Week / Month.
class _FreshLeadsCard extends ConsumerWidget {
  const _FreshLeadsCard({required this.d});

  final DashboardData d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ins = ref.watch(insightsProvider).value;
    final today = ins?.freshIn(Period.today) ?? 0;
    final bars = ins?.dailyLeads(8) ?? List.filled(8, 0);
    final maxBar = bars.fold<int>(1, (m, e) => e > m ? e : m);
    return _MCard(
      icon: Icons.groups_2_outlined,
      iconColor: _mBlue,
      iconBg: _mIce,
      title: 'Fresh Leads'.tr,
      onViewAll: () => context.push('/leads', extra: {'tab': 3}),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              PulseCount(
                d.freshLeads,
                color: _mBlue,
                fontSize: 24,
                weight: FontWeight.w800,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Total fresh leads\nwaiting for contact'.tr,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Brand.ink,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (today > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Brand.isDark
                            ? const Color(0xFF12301F)
                            : const Color(0xFFE6F7EE),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.trending_up_rounded,
                            size: 13,
                            color: Color(0xFF14935B),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$today new today',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF14935B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (i, b) in bars.indexed)
                          Padding(
                            padding: const EdgeInsets.only(left: 5),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 6 + 42 * b / maxBar),
                              duration: Duration(milliseconds: 500 + i * 90),
                              curve: Curves.easeOutCubic,
                              builder: (_, h, _) => Container(
                                width: 10,
                                height: h,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  gradient: LinearGradient(
                                    colors: i == bars.length - 1
                                        ? [Color(0xFF1E48E8), Brand.royalLight]
                                        : [Brand.royalPale, Color(0xFFC8D9FF)],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (label, p) in [
                ('Today', Period.today),
                ('This Week', Period.week),
                ('This Month', Period.month),
              ])
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: p == Period.month ? 0 : 8),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: _mIce,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${ins?.freshIn(p) ?? 0}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _mBlue,
                          ),
                        ),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Brand.ink.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _statBox(String value, String label) => Container(
  padding: const EdgeInsets.symmetric(vertical: 9),
  decoration: BoxDecoration(
    color: _mIce,
    borderRadius: BorderRadius.circular(14),
  ),
  child: Column(
    children: [
      Text(
        value,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: _mBlue,
        ),
      ),
      Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          color: Brand.ink.withValues(alpha: 0.55),
        ),
      ),
    ],
  ),
);

Widget _statRow(List<(String, String)> items) => Row(
  children: [
    for (final (i, e) in items.indexed) ...[
      if (i > 0) const SizedBox(width: 8),
      Expanded(child: _statBox(e.$2, e.$1)),
    ],
  ],
);

/// Previously enquired customers coming back, per period.
class _ReInquiryCard extends ConsumerWidget {
  const _ReInquiryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until the server endpoint exists the card shows "-" instead of invented numbers.
    final r = ref.watch(reInquiryProvider).value;
    String v(String k) => r == null ? '–' : '${r[k] ?? 0}';
    return _MAccordion(
      icon: Icons.sync_rounded,
      iconColor: const Color(0xFF6B4EE6),
      iconBg: Brand.isDark ? const Color(0xFF2A2350) : const Color(0xFFEDE8FF),
      title: 'Re-Inquiry'.tr,
      subtitle: 'Previously enquired customers'.tr,
      value: v('today'),
      caption: 'Today',
      child: _statRow([
        ('Today', v('today')),
        ('This Week', v('week')),
        ('This Month', v('month')),
      ]),
    );
  }
}

/// Lead assignment overview: self assigned / assigned by others / total for a period.
class _AssignLeadsCard extends ConsumerStatefulWidget {
  const _AssignLeadsCard();

  @override
  ConsumerState<_AssignLeadsCard> createState() => _AssignLeadsCardState();
}

class _AssignLeadsCardState extends ConsumerState<_AssignLeadsCard> {
  Period _p = Period.today;

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(assignSummaryProvider).value;
    String n(List<int>? l, int i) => l == null ? '–' : '${l[i]}';
    final cur = r?[_p.name];
    final today = r?['today'];
    return _MAccordion(
      icon: Icons.person_add_alt_1_rounded,
      iconColor: _mBlue,
      iconBg: _mIce,
      title: 'Assign Leads'.tr,
      subtitle: 'Lead assignment overview'.tr,
      value: n(today, 2),
      caption: 'Today',
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _mIce,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                for (final p in Period.values)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _p = p),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p == _p ? Brand.card : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          p.tab,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: p == _p
                                ? _mBlue
                                : Brand.ink.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _statRow([
            ('Self Assigned', n(cur, 0)),
            ('Assigned By Others', n(cur, 1)),
            ('Total Assigned', n(cur, 2)),
          ]),
        ],
      ),
    );
  }
}

/// Today / This Week / This Month switch used by the conversion and source cards.
class _PeriodSwitch extends ConsumerWidget {
  const _PeriodSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cur = ref.watch(periodProvider);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _mIce,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final p in Period.values)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => ref.read(periodProvider.notifier).state = p,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p == cur ? Brand.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: p == cur
                        ? [
                            BoxShadow(
                              color: Brand.navy.withValues(alpha: 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    p.tab,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: p == cur
                          ? _mBlue
                          : Brand.ink.withValues(alpha: 0.5),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConversionCard extends ConsumerWidget {
  const _ConversionCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(periodProvider);
    final remote = ref.watch(funnelProvider(p));
    // Server funnel first; if it fails fall back to the numbers derived from the lists.
    final ins = ref.watch(insightsProvider).value;
    final c = remote.value ?? (remote.hasError ? ins?.conversion(p) : null);
    if (c == null && !remote.hasError) {
      // Same widget type as the loaded card, so the open/closed state survives a period change.
      return _MAccordion(
        icon: Icons.filter_alt_outlined,
        iconColor: _mBlue,
        iconBg: _mIce,
        title: 'Lead-to-Visit Conversion'.tr,
        subtitle: p.label,
        child: Column(
          children: [
            const _PeriodSwitch(),
            const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      );
    }
    if (c == null) {
      return _MAccordion(
        icon: Icons.filter_alt_outlined,
        iconColor: _mBlue,
        iconBg: _mIce,
        title: 'Lead-to-Visit Conversion'.tr,
        subtitle: p.label,
        child: Column(
          children: [
            const _PeriodSwitch(),
            const SizedBox(height: 24),
            Icon(
              Icons.insights_outlined,
              size: 34,
              color: Brand.ink.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 8),
            Text(
              'No data'.tr,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Brand.ink.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      );
    }
    final ok = c.total > 0;
    return _MAccordion(
      icon: Icons.filter_alt_outlined,
      iconColor: _mBlue,
      iconBg: _mIce,
      title: 'Lead-to-Visit Conversion'.tr,
      subtitle: p.label,
      child: Column(
        children: [
          const _PeriodSwitch(),
          const SizedBox(height: 14),
          TweenAnimationBuilder<double>(
            key: ValueKey(p),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeOutCubic,
            builder: (_, t, _) => _Funnel(stats: c, progress: t),
          ),
          const SizedBox(height: 10),
          const SizedBox(height: 4),
          Text(
            ok
                ? (c.summary.isNotEmpty
                      ? c.summary
                      : '${c.converted} of ${c.total} leads added ${p.phrase} have a site visit and ${c.booked} converted.')
                : 'No leads were added ${p.phrase}, so a conversion rate can’t be calculated yet.',
            style: TextStyle(
              fontSize: 11.5,
              color: Brand.ink.withValues(alpha: 0.6),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tapered three-stage funnel: all leads -> converted to a visit -> visit scheduled.
/// Each stage is a rounded, glossy trapezoid whose width follows its count; the pill between
/// stages shows how many continue and the drop-off.
class _Funnel extends StatefulWidget {
  const _Funnel({required this.stats, required this.progress});

  final ConversionStats stats;
  final double progress;

  @override
  State<_Funnel> createState() => _FunnelState();
}

class _FunnelState extends State<_Funnel> with SingleTickerProviderStateMixin {
  // Drives the glowing droplets that keep flowing down through the funnel.
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..repeat();

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = widget.stats;
    return Column(
      children: [
        SizedBox(
          height: _FunnelPainter.heightFor(stats.stages.length),
          width: double.infinity,
          child: AnimatedBuilder(
            animation: _flow,
            builder: (_, _) => CustomPaint(
              painter: _FunnelPainter(
                counts: [for (final e in stats.stages) e.$2],
                labels: [for (final e in stats.stages) e.$1],
                progress: widget.progress.clamp(0.0, 1.0),
                flow: _flow.value,
                textColor: Brand.ink,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF3B6CF5), Color(0xFF22A06B)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            stats.total == 0
                ? 'Overall conversion —'
                : 'Overall conversion ${(stats.rate * 100).round()}%',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _FunnelPainter extends CustomPainter {
  const _FunnelPainter({
    required this.counts,
    required this.labels,
    required this.progress,
    required this.flow,
    required this.textColor,
  });

  final List<int> counts;
  final List<String> labels;
  final double progress;
  final double flow;
  final Color textColor;

  static const _bandH = 34.0;
  static const _rimRy = 14.0;
  // Rim centre + three bands + the curve under the last band.
  static double heightFor(int n) => _rimRy + n * _bandH + 22;
  static const _colors = [
    [Color(0xFFE59A0C), Color(0xFFFFC23D)], // amber
    [Color(0xFFD9485B), Color(0xFFFF8A98)], // rose
    [Color(0xFF5E9E2E), Color(0xFF9BD65A)], // green
    [Color(0xFF1F7A93), Color(0xFF45B7D1)], // teal
    [Color(0xFF6D4BD8), Color(0xFFA48BFF)], // violet
    [Color(0xFF2B55D6), Color(0xFF6F95FF)], // blue
  ];

  // Funnel radius at depth t (0 = rim, 1 = bottom): wide cone, then a short straight neck.
  static double _r(double t, double rTop) {
    final neck = rTop * 0.2;
    if (t <= 0.8) return rTop + (neck - rTop) * (t / 0.8);
    return neck - neck * 0.08 * ((t - 0.8) / 0.2);
  }

  TextPainter _tp(
    String t,
    TextStyle st,
    double maxW, {
    TextAlign align = TextAlign.left,
  }) => TextPainter(
    text: TextSpan(text: t, style: st),
    textDirection: ui.TextDirection.ltr,
    textAlign: align,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: maxW);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final rTop = size.width * 0.2;
    double ryOf(double r) => r * 0.17;
    final y0 = ryOf(rTop) + 2;
    final top = counts.first == 0 ? 1 : counts.first;
    final n = counts.length;
    final total = n * _bandH;

    // Soft glow behind the funnel.
    final glowC = Offset(cx, y0 + total * 0.45);
    canvas.drawCircle(
      glowC,
      rTop * 1.7,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFB020).withValues(alpha: 0.16 * progress),
            const Color(0xFFFFB020).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: glowC, radius: rTop * 1.7)),
    );

    // Rim: outer lip and the dark opening.
    final rimRect = Rect.fromCenter(
      center: Offset(cx, y0),
      width: rTop * 2,
      height: ryOf(rTop) * 2,
    );
    final rimAlpha = progress.clamp(0.0, 1.0);
    canvas.drawOval(
      rimRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB87408), Color(0xFFFFD36B), Color(0xFFB87408)],
        ).createShader(rimRect)
        ..color = Colors.white.withValues(alpha: rimAlpha),
    );
    final hole = Rect.fromCenter(
      center: Offset(cx, y0 + 1),
      width: rTop * 1.78,
      height: ryOf(rTop) * 1.62,
    );
    canvas.drawOval(
      hole,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A1A05), Color(0xFF5A3A0C)],
        ).createShader(hole),
    );

    for (var i = 0; i < n; i++) {
      final a = ((progress * (n * 0.5 + 1.7)) - i * 0.5).clamp(0.0, 1.0);
      if (a <= 0) continue;
      final c0 = i * _bandH, c1 = c0 + _bandH;
      final t0 = c0 / total, t1 = c1 / total;
      final r0 = _r(t0, rTop), r1 = _r(t1, rTop);
      final ya = y0 + c0, yb = y0 + c1;
      final ry0 = ryOf(r0), ry1 = ryOf(r1);
      final path = Path()
        ..moveTo(cx - r0, ya)
        ..arcTo(
          Rect.fromCenter(
            center: Offset(cx, ya),
            width: r0 * 2,
            height: ry0 * 2,
          ),
          3.14159265,
          -3.14159265,
          false,
        )
        ..lineTo(cx + r1, yb)
        ..arcTo(
          Rect.fromCenter(
            center: Offset(cx, yb),
            width: r1 * 2,
            height: ry1 * 2,
          ),
          0,
          3.14159265,
          false,
        )
        ..close();
      final box = Rect.fromLTRB(cx - r0, ya, cx + r0, yb + ry1);
      final base = _colors[i % _colors.length];
      final fill = Paint()
        ..shader = LinearGradient(
          colors: [
            base[0],
            Color.lerp(base[0], base[1], 0.55)!,
            base[1],
            Color.lerp(base[0], base[1], 0.35)!,
            base[0],
          ],
          stops: const [0, 0.28, 0.45, 0.75, 1],
        ).createShader(box);
      canvas.saveLayer(
        box.inflate(6),
        Paint()..color = Colors.white.withValues(alpha: a),
      );
      canvas.drawShadow(path, Colors.black.withValues(alpha: 0.5), 3, false);
      canvas.drawPath(path, fill);
      // Glossy streak on the right-hand side.
      canvas.save();
      canvas.clipPath(path);
      final streak = Path()
        ..moveTo(cx + r0 * 0.34, ya)
        ..lineTo(cx + r0 * 0.5, ya)
        ..lineTo(cx + r1 * 0.5, yb + ry1)
        ..lineTo(cx + r1 * 0.3, yb + ry1)
        ..close();
      canvas.drawPath(
        streak,
        Paint()..color = Colors.white.withValues(alpha: 0.22),
      );
      canvas.restore();
      canvas.restore();

      // Stage number inside the band.
      final num = _tp(
        (i + 1).toString().padLeft(2, '0'),
        TextStyle(
          color: Colors.white,
          fontSize: r1 < 24 ? 12 : 15,
          fontWeight: FontWeight.w800,
          shadows: [Shadow(color: Color(0x66000000), blurRadius: 3)],
        ),
        80,
        align: TextAlign.center,
      );
      final cy = (ya + yb) / 2 + ryOf((r0 + r1) / 2) * 0.5;
      if (a > 0.6) {
        num.paint(canvas, Offset(cx - num.width / 2, cy - num.height / 2));
      }

      // Caption on the left, detail on the right, hugging the funnel edge at this height.
      final rm = _r((t0 + t1) / 2, rTop);
      final labelAlpha = ((progress - 0.35) / 0.65).clamp(0.0, 1.0);
      if (labelAlpha > 0) {
        final left = _tp(
          labels[i].toUpperCase(),
          TextStyle(
            color: textColor.withValues(alpha: labelAlpha),
            fontSize: 11.5,
            letterSpacing: 0.3,
            fontWeight: FontWeight.w800,
          ),
          (cx - rm - 12).clamp(40.0, size.width),
          align: TextAlign.right,
        );
        left.paint(
          canvas,
          Offset(cx - rm - 8 - left.width, cy - left.height / 2),
        );
        final detail = '${counts[i]} (${(counts[i] / top * 100).round()}%)';
        final right = _tp(
          detail,
          TextStyle(
            color: textColor.withValues(alpha: 0.85 * labelAlpha),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
          (size.width - (cx + rm + 12)).clamp(40.0, size.width),
        );
        right.paint(canvas, Offset(cx + rm + 8, cy - right.height / 2));
      }
    }

    // Glowing droplets flowing down through the funnel, then a drip at the spout.
    if (progress > 0.9) {
      const n = 6;
      for (var k = 0; k < n; k++) {
        final f = (flow + k / n) % 1.0;
        final r = _r(f, rTop);
        final y = y0 + f * total + ryOf(r) * 0.6;
        final x = cx + math.sin((f * 1.6 + k * 0.37) * 6.2831853) * r * 0.5;
        final a = math.sin(f * 3.14159265).clamp(0.0, 1.0);
        canvas.drawCircle(
          Offset(x, y),
          6,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.18 * a)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawCircle(
          Offset(x, y),
          2.6,
          Paint()..color = Colors.white.withValues(alpha: 0.85 * a),
        );
      }
      final bottomR = _r(1, rTop);
      final dropStart = y0 + total + ryOf(bottomR) + 2;
      final d = (flow * 2) % 1.0;
      final dy = dropStart + d * 14;
      canvas.drawCircle(
        Offset(cx, dy),
        3.4 * (1 - d * 0.4),
        Paint()..color = const Color(0xFF45B7D1).withValues(alpha: 1 - d),
      );
    }
  }

  @override
  bool shouldRepaint(_FunnelPainter old) =>
      old.progress != progress ||
      old.flow != flow ||
      old.textColor != textColor ||
      old.counts.join() != counts.join() ||
      old.labels.join() != labels.join();
}

class _SourceCard extends ConsumerWidget {
  const _SourceCard();

  static const _shades = [
    Color(0xFF142B5A),
    Color(0xFF1C3FD0),
    Color(0xFF315CFD),
    Color(0xFF5C86FF),
    Color(0xFF8FB0FF),
    Color(0xFFC3D5FF),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ins = ref.watch(insightsProvider).value;
    if (ins == null) return const SizedBox.shrink();
    final p = ref.watch(periodProvider);
    final all = ins.sources(p);
    final total = all.fold<int>(0, (a, e) => a + e.$2);
    // Top five sources, everything else is folded into "Other".
    final rows = <(String, int)>[
      ...all.take(5),
      ('Other', all.skip(5).fold<int>(0, (a, e) => a + e.$2)),
    ];
    return _MCard(
      icon: Icons.pie_chart_outline_rounded,
      iconColor: _mBlue,
      iconBg: _mIce,
      title: 'Lead Source Analysis'.tr,
      subtitle: '${p.label} • $total lead${total == 1 ? '' : 's'}',
      child: Column(
        children: [
          const _PeriodSwitch(),
          const SizedBox(height: 14),
          if (total == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 30,
                    color: Brand.ink.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'No leads from any source'.tr,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Brand.ink,
                    ),
                  ),
                  Text(
                    'Leads added ${p.phrase} will appear here by source.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Brand.ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 112,
                  height: 112,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('$p-$total'),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size.square(112),
                          painter: _DonutPainter(
                            values: [for (final r in rows) r.$2.toDouble()],
                            colors: _shades,
                            track: Brand.isDark
                                ? Brand.line
                                : const Color(0xFFE6ECF6),
                            progress: t,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(total * t).round()}',
                              style: TextStyle(
                                fontSize: 22,
                                height: 1.05,
                                fontWeight: FontWeight.w800,
                                color: Brand.ink,
                              ),
                            ),
                            Text(
                              'Total leads'.tr,
                              style: TextStyle(
                                fontSize: 10,
                                color: Brand.ink.withValues(alpha: 0.55),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      for (final (i, r) in rows.indexed)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.5),
                          child: Opacity(
                            opacity: r.$2 == 0 ? 0.5 : 1,
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _shades[i],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    r.$1,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Brand.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${r.$2}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Brand.ink,
                                  ),
                                ),
                                SizedBox(
                                  width: 36,
                                  child: Text(
                                    '${(r.$2 / total * 100).round()}%',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Brand.ink.withValues(alpha: 0.55),
                                    ),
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
            ),
        ],
      ),
    );
  }
}

/// Collapsible "Recent Activity": newest leads, follow-ups and site visits.
class _ActivityCard extends ConsumerStatefulWidget {
  const _ActivityCard();

  @override
  ConsumerState<_ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends ConsumerState<_ActivityCard> {
  bool _open = false;

  String _ago(DateTime d) {
    final now = DateTime.now();
    final m = now.difference(d).inMinutes;
    if (m < 1) return 'Just now';
    if (m < 60) return '${m}m ago';
    if (sameDay(d, now)) return '${m ~/ 60}h ago';
    if (sameDay(d, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday, ${DateFormat('hh:mm a').format(d)}';
    }
    return DateFormat('d MMM, hh:mm a').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final ins = ref.watch(insightsProvider).value;
    if (ins == null) return const SizedBox.shrink();
    final rows = ins.activity;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Brand.isDark ? Brand.line : Colors.white),
        boxShadow: [
          BoxShadow(
            color: Brand.navy.withValues(alpha: Brand.isDark ? 0 : 0.09),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _open = !_open),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _mIce,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.history_rounded, size: 20, color: _mBlue),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent Activity'.tr,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Brand.ink,
                        ),
                      ),
                      Text(
                        'Latest CRM updates'.tr,
                        style: TextStyle(
                          fontSize: 12,
                          color: Brand.ink.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: Brand.ink.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: rows.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              'New leads and follow-ups will show up here.'.tr,
                              style: TextStyle(
                                color: Brand.ink.withValues(alpha: 0.55),
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              for (final e in rows)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: _mIce,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          switch (e.kind) {
                                            'lead' =>
                                              Icons.person_add_alt_1_rounded,
                                            'visit' => Icons.place_outlined,
                                            _ =>
                                              Icons.chat_bubble_outline_rounded,
                                          },
                                          size: 18,
                                          color: _mBlue,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              e.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: Brand.ink,
                                              ),
                                            ),
                                            Text(
                                              e.text,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Brand.ink.withValues(
                                                  alpha: 0.65,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: _mIce,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                e.tag,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: _mBlue,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _ago(e.at),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Brand.ink.withValues(
                                            alpha: 0.5,
                                          ),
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

// -------------------------------------------------------- appointments calendar

/// Opens the month calendar; tapping a date lists its follow-ups above the calendar.
Future<void> showAppointments(BuildContext context, WidgetRef ref) async {
  ref
      .read(insightsProvider.future)
      .ignore(); // warm the data while the sheet opens
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Brand.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _CalendarSheet(),
  );
}

class _CalendarSheet extends ConsumerStatefulWidget {
  const _CalendarSheet();

  @override
  ConsumerState<_CalendarSheet> createState() => _CalendarSheetState();
}

class _CalendarSheetState extends ConsumerState<_CalendarSheet> {
  final _now = DateTime.now();
  late int _y = _now.year;
  late int _m = _now.month;
  late DateTime _sel = _now;
  int _filter = 0; // 0 All, 1 Lead, 2 Visit, 3 Bookings

  static const _wk = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  void _go(int delta) => setState(() {
    _m += delta;
    if (_m < 1) {
      _m = 12;
      _y--;
    } else if (_m > 12) {
      _m = 1;
      _y++;
    }
    _sel = (_y == _now.year && _m == _now.month) ? _now : DateTime(_y, _m, 1);
  });

  Future<void> _pick(DateTime d, Map<String, List<CalendarItem>> map) async {
    setState(() {
      _sel = d;
      _y = d.year;
      _m = d.month;
    });
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _DaySheet(date: d, items: map[dayKey(d)] ?? const []),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ins = ref.watch(insightsProvider);
    final all = ins.value?.calendar ?? const <String, List<CalendarItem>>{};
    bool keep(CalendarItem i) => switch (_filter) {
      1 => !i.isVisit && !i.isBooking,
      2 => i.isVisit,
      3 => i.isBooking,
      _ => true,
    };
    final map = <String, List<CalendarItem>>{
      for (final e in all.entries)
        if (e.value.any(keep)) e.key: e.value.where(keep).toList(),
    };
    final first = DateTime(_y, _m, 1);
    final lead = first.weekday % 7; // Sunday = 0
    final days = DateTime(_y, _m + 1, 0).day;
    final cells = ((lead + days) / 7).ceil() * 7;
    Widget navBtn(IconData i, VoidCallback f) => InkWell(
      onTap: f,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _mIce,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(i, color: _mBlue),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _mIce,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.event_note_rounded, size: 20, color: _mBlue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appointments'.tr,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Brand.ink,
                      ),
                    ),
                    Text(
                      'Tap a date to see its follow-ups and bookings'.tr,
                      style: TextStyle(
                        fontSize: 12,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _mIce,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded, color: _mBlue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              navBtn(Icons.chevron_left_rounded, () => _go(-1)),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Brand.card,
                    border: Border.all(color: Brand.line),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    DateFormat('MMMM yyyy').format(first),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              navBtn(Icons.chevron_right_rounded, () => _go(1)),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() {
                  _y = _now.year;
                  _m = _now.month;
                  _sel = _now;
                }),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _mBlue,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Today'.tr,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _mIce,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                for (final (i, label) in const [
                  'All',
                  'Lead',
                  'Visit',
                  'Bookings',
                ].indexed)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _filter = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _filter == i ? Brand.card : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: _filter == i
                              ? [
                                  BoxShadow(
                                    color: Brand.navy.withValues(alpha: 0.12),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _filter == i
                                ? _mBlue
                                : Brand.ink.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final w in _wk)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Brand.ink.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (ins.isLoading)
            LinearProgressIndicator(minHeight: 2, color: _mBlue),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.05,
            children: [
              for (var i = 0; i < cells; i++)
                Builder(
                  builder: (_) {
                    final d = DateTime(_y, _m, 1 - lead + i);
                    final n = map[dayKey(d)]?.length ?? 0;
                    final other = d.month != _m;
                    final sel = sameDay(d, _sel);
                    final today = sameDay(d, _now);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _pick(d, map),
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 42,
                          height: 44,
                          decoration: BoxDecoration(
                            color: sel ? _mBlue : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: !sel && today
                                ? Border.all(color: _mBlue, width: 1.5)
                                : null,
                            boxShadow: sel
                                ? [
                                    BoxShadow(
                                      color: _mBlue.withValues(alpha: 0.4),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${d.day}',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: sel
                                      ? Colors.white
                                      : other
                                      ? Brand.ink.withValues(alpha: 0.3)
                                      : Brand.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: n == 0
                                      ? Colors.transparent
                                      : sel
                                      ? Colors.white
                                      : _mBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Follow-ups of one date, as a bottom sheet over the calendar.
class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.date, required this.items});

  final DateTime date;
  final List<CalendarItem> items;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * 0.7,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 10),
          width: 42,
          height: 4,
          decoration: BoxDecoration(
            color: Brand.line,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appointments'.tr,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: Brand.ink,
                      ),
                    ),
                    Text(
                      '${DateFormat('EEEE, d MMMM yyyy').format(date)} • ${items.length} '
                      '${items.length == 1 ? 'record' : 'records'}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Brand.ink.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _mIce,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded, color: _mBlue),
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.event_busy_rounded,
                        size: 34,
                        color: Brand.ink.withValues(alpha: 0.35),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Nothing scheduled on this date'.tr,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Brand.ink,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: Brand.line),
                  itemBuilder: (_, i) => _DayRow(item: items[i]),
                ),
        ),
      ],
    ),
  );
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.item});

  final CalendarItem item;

  @override
  Widget build(BuildContext context) {
    final it = item;
    final color = _pillColor(it.status);
    return InkWell(
      onTap: it.id.isEmpty
          ? null
          : () {
              Navigator.pop(context);
              Navigator.pop(context);
              if (it.isBooking) {
                context.push(
                  '/bookings/detail',
                  extra: {'id': it.id, 'name': it.name},
                );
              } else {
                context.push(
                  '/lead-detail',
                  extra: {'id': it.id, 'visit': it.isVisit},
                );
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _mBlue),
              child: Text(
                _initials(it.name),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    it.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                  if (it.phone.isNotEmpty)
                    GestureDetector(
                      onTap: () =>
                          launchUrl(Uri(scheme: 'tel', path: it.phone)),
                      child: Text(
                        it.phone,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _mBlue,
                        ),
                      ),
                    ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _mIce,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          it.isBooking
                              ? 'Booking'
                              : (it.isVisit ? 'Site Visit' : 'Follow-up'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _mBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          it.project,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Brand.ink.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!it.isBooking)
                  Text(
                    DateFormat('hh:mm a').format(it.at),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Brand.ink,
                    ),
                  ),
                if (it.status.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    constraints: const BoxConstraints(maxWidth: 110),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      it.status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
