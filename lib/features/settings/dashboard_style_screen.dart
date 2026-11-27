import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_settings.dart';
import '../../ui/theme.dart';
import '../../core/l10n.dart';

/// Pick which dashboard layout the Home tab shows.
class DashboardStyleScreen extends ConsumerWidget {
  const DashboardStyleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(dashboardStyleProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Dashboard style'.tr,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12, left: 4),
            child: Text(
              'Choose how your Home screen looks. The numbers are the same in every style.'
                  .tr,
              style: TextStyle(color: Brand.ink.withValues(alpha: 0.65)),
            ),
          ),
          for (final style in DashboardStyle.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: _StyleCard(
                style: style,
                selected: style == current,
                onTap: () {
                  ref.read(dashboardStyleProvider.notifier).state = style;
                  AppSettings.saveDashboard(style);
                  // Show the chosen layout right away.
                  context.go('/home');
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final DashboardStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    decoration: BoxDecoration(
      color: Brand.card,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: selected ? Brand.violet : Brand.line,
        width: selected ? 2 : 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Brand.violet.withValues(alpha: selected ? 0.18 : 0.04),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _Preview(style: style),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      style.title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Brand.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      style.subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Brand.ink.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? Brand.violet : Colors.transparent,
                  border: Border.all(
                    color: selected ? Brand.violet : Brand.line,
                    width: 2,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Tiny drawing of each layout so the choice is visible before picking it.
class _Preview extends StatelessWidget {
  const _Preview({required this.style});

  final DashboardStyle style;

  Widget _bar(double w, Color c, {double h = 8}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)),
  );

  @override
  Widget build(BuildContext context) {
    final soft = Brand.violet.withValues(alpha: 0.25);
    Widget body;
    switch (style) {
      case DashboardStyle.classic:
        body = Column(
          children: [
            Container(
              height: 26,
              decoration: BoxDecoration(
                gradient: Brand.heroGradient,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 5),
            Container(
              height: 22,
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final c in [Brand.blue, Brand.teal, Brand.rose])
                  Expanded(
                    child: Container(
                      height: 18,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      case DashboardStyle.compact:
        body = Column(
          children: [
            Container(
              height: 16,
              decoration: BoxDecoration(
                gradient: Brand.heroGradient,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 5),
            for (var r = 0; r < 2; r++) ...[
              Row(
                children: [
                  for (var c = 0; c < 3; c++)
                    Expanded(
                      child: Container(
                        height: 21,
                        margin: EdgeInsets.only(
                          right: c < 2 ? 4 : 0,
                          bottom: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Brand
                              .accents[(r * 3 + c) % Brand.accents.length]
                              .withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      case DashboardStyle.focus:
        body = Column(
          children: [
            Container(
              height: 16,
              decoration: BoxDecoration(
                gradient: Brand.heroGradient,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(
                value: 0.65,
                strokeWidth: 6,
                backgroundColor: soft,
                valueColor: AlwaysStoppedAnimation(Brand.violet),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _bar(20, Brand.amber.withValues(alpha: 0.6), h: 6),
                const SizedBox(width: 4),
                _bar(20, Brand.teal.withValues(alpha: 0.6), h: 6),
                const SizedBox(width: 4),
                _bar(20, Brand.rose.withValues(alpha: 0.6), h: 6),
              ],
            ),
          ],
        );
      case DashboardStyle.rn:
        body = Column(
          children: [
            Container(
              height: 18,
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(height: 5),
            for (var i = 0; i < 3; i++) ...[
              Row(
                children: [
                  _bar(14, Brand.violet.withValues(alpha: 0.5), h: 5),
                  const SizedBox(width: 4),
                  _bar(26, Brand.violet.withValues(alpha: 0.25), h: 5),
                ],
              ),
              const SizedBox(height: 3),
              Container(
                height: 10,
                decoration: BoxDecoration(
                  color: Brand.card,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: Brand.line),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ],
        );
      case DashboardStyle.calls:
        body = Column(
          children: [
            Container(
              height: 18,
              decoration: BoxDecoration(
                gradient: Brand.heroGradient,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                for (final c in [Brand.teal, Brand.rose])
                  Expanded(
                    child: Container(
                      height: 14,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: c.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final h in [10.0, 18.0, 8.0, 26.0, 14.0])
                  _bar(8, Brand.violet.withValues(alpha: 0.55), h: h),
              ],
            ),
          ],
        );
    }
    return Container(
      width: 96,
      height: 92,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: Brand.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: body,
    );
  }
}
