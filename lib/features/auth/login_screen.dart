import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/l10n.dart';
import '../../core/providers.dart';
import '../../flavor.dart';
import '../../ui/skyline.dart';
import '../../ui/theme.dart';
import 'auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  // One controller drives the staged entrance (header, hero, chips, form), as in the Figma prototype.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..forward();

  final _domain = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _hide = true;
  bool _remember = true;
  bool _guestMode = false; // "Guest Login" tab: company URL only
  String? _error;

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    _domain.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    for (final c in [_domain, _email, _password]) {
      c.addListener(() {
        if (_error != null && mounted) setState(() => _error = null);
      });
    }
    _domain.text = Flavor.defaultDomain;
    AuthRepository().savedForm().then((f) {
      if (!mounted) return;
      setState(() {
        // A client build always signs in to its own company; only SellXpert asks.
        if (!Flavor.hasFixedDomain) _domain.text = f.domain;
        _email.text = f.email;
        _password.text = f.password;
        _remember = f.remember;
      });
    });
  }

  Future<void> _submit() async {
    if (_domain.text.trim().isEmpty ||
        _email.text.trim().isEmpty ||
        _password.text.isEmpty) {
      setState(
        () => _error = _domain.text.trim().isEmpty
            ? 'Enter the company URL.'.tr
            : _email.text.trim().isEmpty
            ? 'Enter your email.'.tr
            : 'Enter your password.'.tr,
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await AuthRepository().login(
        _domain.text.trim(),
        _email.text.trim(),
        _password.text,
        remember: _remember,
      );
      ref.read(sessionProvider.notifier).state = session;
      if (mounted) context.go('/home');
    } on LoginException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Could not sign in. Check your connection.'.tr);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _guest() async {
    final domain = _domain.text.trim();
    if (domain.isEmpty) {
      setState(() => _error = 'Enter the company URL to continue as guest.'.tr);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await AuthRepository().guestLogin(domain);
      ref.read(sessionProvider.notifier).state = session;
      if (mounted) context.go('/guest');
    } on LoginException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(
        () => _error = 'Could not sign in as guest. Check your connection.'.tr,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Fades [child] in while it slides from [from] (fraction of its own size) between
  /// [begin] and [end] of the entrance timeline.
  Widget _reveal(
    double begin,
    double end,
    Widget child, {
    Offset from = const Offset(0, 0.18),
    bool scale = false,
  }) {
    final a = CurvedAnimation(
      parent: _intro,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    Widget out = SlideTransition(
      position: Tween<Offset>(begin: from, end: Offset.zero).animate(a),
      child: child,
    );
    if (scale) {
      out = ScaleTransition(
        scale: Tween<double>(begin: 0.7, end: 1).animate(a),
        child: out,
      );
    }
    return FadeTransition(opacity: a, child: out);
  }

  static final _blue = Flavor.primary;

  /// White washed toward the flavor's primary colour, for soft backgrounds.
  static Color _tint(double t) => Color.lerp(Colors.white, Flavor.primary, t)!;
  static final _bg = _tint(0.08);
  static const _line = Color(0xFFE1E7F2);

  InputDecoration _dec(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: Brand.inkLight.withValues(alpha: 0.4),
        fontSize: 14,
      ),
      prefixIcon: Icon(
        icon,
        size: 20,
        color: Brand.inkLight.withValues(alpha: 0.5),
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: b(_line),
      enabledBorder: b(_line),
      focusedBorder: b(_blue, 1.6),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: Brand.inkLight,
      ),
    ),
  );

  Widget _segment(String text, bool selected, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _blue : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _blue.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: selected
                ? Colors.white
                : Brand.inkLight.withValues(alpha: 0.6),
          ),
        ),
      ),
    ),
  );

  /// Animated skyline used until a photo is added at `assets/images/login_hero.jpg`.
  Widget _skylineHero() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [Flavor.ink, Flavor.primary, Flavor.secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        // Soft sun glow, drifting a little with the loop.
        AnimatedBuilder(
          animation: _loop,
          builder: (_, _) => Stack(
            children: [
              Positioned(
                right: 26 + math.sin(_loop.value * math.pi * 2) * 8,
                top: 14,
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFFFE9A8).withValues(alpha: 0.85),
                        const Color(0xFFFFE9A8).withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        AnimatedBuilder(
          animation: Listenable.merge([_intro, _loop]),
          builder: (_, _) {
            final rise = Curves.easeOut.transform(
              ((_intro.value - 0.3) / 0.45).clamp(0.0, 1.0),
            );
            return CustomPaint(
              painter: SkylinePainter(rise: rise, glow: _loop.value),
            );
          },
        ),
      ],
    ),
  );

  /// Property photo with two floating chips. Drop a photo at `assets/images/login_hero.jpg`
  /// to use it; until then a drawn skyline placeholder is shown.
  Widget _hero() => SizedBox(
    height: 140,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/login_hero.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _skylineHero(),
        ),
        Positioned(
          left: 14,
          top: 22,
          child: _reveal(
            0.5,
            0.74,
            from: const Offset(-0.7, 0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 9, color: Brand.amber),
                  SizedBox(width: 6),
                  Text(
                    'Premium Property'.tr,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Brand.inkLight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 40,
          child: _reveal(
            0.62,
            0.86,
            from: const Offset(0.7, 0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Smarter Real Estate'.tr,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _blue,
                    ),
                  ),
                  Text(
                    'Sales'.tr,
                    style: TextStyle(fontSize: 10.5, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Rounded top of the white sheet that overlaps the photo.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            height: 28,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    // The login page stays light in dark mode, so keep the status bar icons dark.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemOverlay(dark: false),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(24, top + 6, 24, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_tint(0.2), _bg],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.elliptical(500, 46),
                  ),
                ),
                child: Column(
                  children: [
                    _reveal(
                      0.0,
                      0.3,
                      Image.asset(
                        Flavor.logoAsset,
                        height: Flavor.logoIsSquare ? 84 : 52,
                      ),
                      from: const Offset(0, -0.2),
                      scale: true,
                    ),
                    const SizedBox(height: 8),
                    _reveal(
                      0.12,
                      0.4,
                      Text(
                        'Welcome 👋'.tr,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Brand.inkLight,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    _reveal(
                      0.2,
                      0.48,
                      Text(
                        'Login to continue to your account.'.tr,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Brand.inkLight.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                ),
              ),
              _reveal(0.25, 0.6, _hero(), from: const Offset(0, 0.12)),
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _reveal(
                      0.45,
                      0.7,
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _tint(0.1),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            _segment(
                              'Login'.tr,
                              !_guestMode,
                              () => setState(() {
                                _guestMode = false;
                                _error = null;
                              }),
                            ),
                            _segment(
                              'Guest Login'.tr,
                              _guestMode,
                              () => setState(() {
                                _guestMode = true;
                                _error = null;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!Flavor.hasFixedDomain)
                      _reveal(
                        0.52,
                        0.76,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _label('Company URL'.tr),
                            TextField(
                              controller: _domain,
                              keyboardType: TextInputType.url,
                              autocorrect: false,
                              style: TextStyle(color: Brand.inkLight),
                              decoration: _dec(
                                'Enter your company URL'.tr,
                                Icons.language_rounded,
                              ),
                            ),
                          ],
                        ),
                      ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        transitionBuilder: (c, a) =>
                            FadeTransition(opacity: a, child: c),
                        child: _guestMode
                            ? Column(
                                key: const ValueKey('guest'),
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Text(
                                      'Browse projects and inventory without an account. Enter your company URL to continue.'
                                          .tr,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: Brand.inkLight.withValues(
                                          alpha: 0.6,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : _reveal(
                                0.58,
                                0.9,
                                Column(
                                  key: const ValueKey('login'),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _label('Email / Mobile Number'.tr),
                                    TextField(
                                      controller: _email,
                                      keyboardType: TextInputType.emailAddress,
                                      autocorrect: false,
                                      style: TextStyle(color: Brand.inkLight),
                                      decoration: _dec(
                                        'Enter your email or mobile number'.tr,
                                        Icons.mail_outline_rounded,
                                      ),
                                    ),
                                    _label('Password'.tr),
                                    TextField(
                                      controller: _password,
                                      obscureText: _hide,
                                      style: TextStyle(color: Brand.inkLight),
                                      decoration: _dec(
                                        'Enter your password'.tr,
                                        Icons.lock_outline_rounded,
                                        suffix: IconButton(
                                          icon: Icon(
                                            _hide
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            size: 20,
                                            color: Brand.inkLight.withValues(
                                              alpha: 0.5,
                                            ),
                                          ),
                                          onPressed: () =>
                                              setState(() => _hide = !_hide),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        SizedBox(
                                          width: 26,
                                          height: 26,
                                          child: Checkbox(
                                            value: _remember,
                                            onChanged: (v) => setState(
                                              () => _remember = v ?? true,
                                            ),
                                            activeColor: _blue,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            materialTapTargetSize:
                                                MaterialTapTargetSize
                                                    .shrinkWrap,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Keep me logged in'.tr,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: Brand.inkLight.withValues(
                                              alpha: 0.75,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            minimumSize: const Size(0, 30),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          onPressed: () => context.push(
                                            '/forgot-password',
                                            extra: _domain.text.trim(),
                                          ),
                                          child: Text(
                                            'Forgot Password?'.tr,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: _blue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: Brand.rose,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _reveal(
                      0.76,
                      1.0,
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: _blue.withValues(alpha: 0.35),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _blue,
                            minimumSize: const Size.fromHeight(52),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _loading
                              ? null
                              : (_guestMode ? _guest : _submit),
                          child: _loading
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                )
                              : AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: Text(
                                    _guestMode
                                        ? 'Continue as Guest'.tr
                                        : 'Login'.tr,
                                    key: ValueKey(_guestMode),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (_, snap) => Text(
                          snap.hasData
                              ? 'Version ${snap.data!.version} (${snap.data!.buildNumber})'
                              : '',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Brand.inkLight.withValues(alpha: 0.5),
                          ),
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
    );
  }
}
