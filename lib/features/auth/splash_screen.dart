import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../flavor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/last_page.dart';
import '../../core/providers.dart';
import '../../core/session.dart';
import '../../ui/skyline.dart';
import '../../ui/theme.dart';
import '../../core/l10n.dart';

/// Shown only on a cold start. Flutter keeps the activity/engine alive while the app is in
/// the background, so coming back from a call or another app resumes the screen as it was.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  // Entrance (skyline rises, logo pops in, tagline) plays once; the loop drives the ripples,
  // twinkling windows and loader dots.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final results = await Future.wait([
      Session.load(),
      Future<void>.delayed(const Duration(milliseconds: 2600)),
    ]);
    final session = results.first as Session?;
    if (!mounted) return;
    ref.read(sessionProvider.notifier).state = session;
    if (session == null) {
      context.go('/login');
      return;
    }
    // Reopen the add-follow-up page if the app was killed while it was open (e.g. during a call).
    final last = await takeLastAddFollowup();
    if (!mounted) return;
    final router = GoRouter.of(context);
    router.go('/home');
    if (last != null) openAddFollowupOn(router, last);
  }

  Animation<double> _stage(
    double begin,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final logoIn = _stage(0.3, 0.75, Curves.elasticOut);
    final logoFade = _stage(0.3, 0.5);
    final tagIn = _stage(0.65, 0.95);
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white,
              Color.lerp(Colors.white, Flavor.primary, 0.1)!,
              Color.lerp(Colors.white, Flavor.primary, 0.22)!,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            // Skyline growing from the bottom edge.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: size.height * 0.42,
              child: AnimatedBuilder(
                animation: Listenable.merge([_intro, _loop]),
                builder: (_, _) => CustomPaint(
                  painter: SkylinePainter(
                    rise: Curves.easeOut.transform(
                      (_intro.value / 0.8).clamp(0.0, 1.0),
                    ),
                    glow: _loop.value,
                    dark: false,
                  ),
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: size.height * 0.08),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Ripples spreading out from behind the logo.
                        SizedBox(
                          width: 1,
                          height: 1,
                          child: OverflowBox(
                            maxWidth: 600,
                            maxHeight: 600,
                            child: AnimatedBuilder(
                              animation: Listenable.merge([_intro, _loop]),
                              builder: (_, _) => CustomPaint(
                                size: const Size(600, 600),
                                painter: _RipplePainter(
                                  phase: _loop.value,
                                  strength: _stage(0.35, 0.7).value,
                                ),
                              ),
                            ),
                          ),
                        ),
                        FadeTransition(
                          opacity: logoFade,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.4,
                              end: 1,
                            ).animate(logoIn),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(26),
                                boxShadow: [
                                  BoxShadow(
                                    color: Brand.violet.withValues(alpha: 0.25),
                                    blurRadius: 30,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Image.asset(
                                Flavor.logoAsset,
                                width: Flavor.logoIsSquare ? 160 : 220,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    FadeTransition(
                      opacity: tagIn,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.6),
                          end: Offset.zero,
                        ).animate(tagIn),
                        child: Column(
                          children: [
                            Text(
                              'Close more deals,'.tr,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Brand.ink,
                              ),
                            ),
                            Text(
                              'one follow-up at a time.'.tr,
                              style: TextStyle(
                                fontSize: 15,
                                color: Brand.ink.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    FadeTransition(
                      opacity: tagIn,
                      child: _Dots(animation: _loop),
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

/// Three dots that bounce one after the other.
class _Dots extends StatelessWidget {
  const _Dots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (_, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: 9,
            height: 9,
            transform: Matrix4.translationValues(
              0,
              -6 *
                  math.max(
                    0,
                    math.sin((animation.value * 2 - i * 0.18) * math.pi),
                  ),
              0,
            ),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Brand.violet.withValues(
                alpha:
                    0.4 +
                    0.6 *
                        math.max(
                          0,
                          math.sin((animation.value * 2 - i * 0.18) * math.pi),
                        ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _RipplePainter extends CustomPainter {
  const _RipplePainter({required this.phase, required this.strength});

  final double phase;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final t = (phase + i / 3) % 1;
      final radius = 100 + t * (size.width / 2 - 100);
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Brand.violet.withValues(alpha: (1 - t) * 0.28 * strength),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) =>
      old.phase != phase || old.strength != strength;
}
