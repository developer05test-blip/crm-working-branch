import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_router.dart';
import 'core/app_log.dart';
import 'core/app_settings.dart';
import 'core/l10n.dart';
import 'core/last_page.dart';
import 'core/providers.dart';
import 'flavor.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.load();
  await LanguageSettings.load();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  FlutterError.onError = (d) {
    AppLog.add('FLUTTER ERROR ${d.exceptionAsString()}');
    FlutterError.presentError(d);
  };
  WidgetsBinding.instance.addObserver(CallFollowupObserver(appRouter));
  await SentryFlutter.init(
    (options) {
      options.dsn =
          'https://5ff80d0b7f94348023f9fc074addba9e@o4512254462066688.ingest.de.sentry.io/4512503999496272';
      options.tracesSampleRate = 0.2;
      options.sendDefaultPii = false;
      options.environment = kReleaseMode ? 'production' : 'debug';
    },
    appRunner: () =>
        runApp(const ProviderScope(child: SellXpertApp())),
  );
}

class SellXpertApp extends ConsumerStatefulWidget {
  const SellXpertApp({super.key});

  @override
  ConsumerState<SellXpertApp> createState() => _SellXpertAppState();
}

class _SellXpertAppState extends ConsumerState<SellXpertApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime? _pausedAt;

  // Coming back from the background: sockets opened before may be dead, so every screen's
  // request would hang on a loader. Start the pool afresh.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final at = _pausedAt;
      _pausedAt = null;
      final sess = ref.read(sessionProvider);
      if (sess != null) {
        // Lengths only, never the token itself.
        AppLog.add(
          'Resumed after ${at == null ? '?' : DateTime.now().difference(at).inSeconds}s: '
          'userToken=${sess.userToken.length} bearer=${sess.bearerToken.length}',
        );
      }
      if (at != null &&
          DateTime.now().difference(at) > const Duration(seconds: 3) &&
          ref.read(sessionProvider) != null) {
        ref.read(apiProvider).resetConnections();
      }
    }
  }

  bool? _lastDark;
  AppLanguage? _lastLang;

  // Screens kept alive by the router (tab pages) hold const widgets that would keep the
  // old palette after a live theme switch, so mark every element dirty once.
  void _rebuildAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(mark);
  }

  // "System" theme follows the phone, so rebuild when it flips.
  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final lang = ref.watch(languageProvider);
    final dark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
    final theme = buildTheme(
      dark: dark,
    ); // also tells Brand which palette is active
    if (_lastDark != null && _lastDark != dark) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    }
    _lastDark = dark;
    if (_lastLang != null && _lastLang != lang) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    }
    _lastLang = lang;
    return MaterialApp.router(
      title: Flavor.appName,
      theme: theme,
      routerConfig: appRouter,
      // en_GB makes every date picker take typed dates as dd/mm/yyyy.
      locale: lang.locale,
      supportedLocales: [for (final l in AppLanguage.values) l.locale],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Keeps bottom buttons, sheets and forms above the Android navigation bar /
      // gesture area. The top is left alone so headers can reach under the status bar.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        // Stops a large system font size from blowing up lists and cards.
        minScaleFactor: 0.9,
        maxScaleFactor: 1.1,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: systemOverlay(dark: dark),
          // The key rebuilds every screen when the theme flips, so no stale colours remain.
          child: KeyedSubtree(
            key: ValueKey(dark),
            child: ColoredBox(
              color: Brand.card,
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
