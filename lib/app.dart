import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/locale_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/app_snackbar.dart';
import 'modules/auth/model.dart';
import 'modules/auth/provider.dart';
import 'modules/notification/provider.dart';

class JahrisApp extends ConsumerStatefulWidget {
  const JahrisApp({super.key});

  @override
  ConsumerState<JahrisApp> createState() => _JahrisAppState();
}

class _JahrisAppState extends ConsumerState<JahrisApp>
    with WidgetsBindingObserver {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Sesi yang dipulihkan saat app dibuka juga perlu mendaftarkan push.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(authProvider).status == AuthStatus.authenticated) {
        ref.read(pushProvider.notifier).attach();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final auth = ref.read(authProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      auth.markActive();
    } else if (state == AppLifecycleState.resumed) {
      auth.checkIdle().catchError((Object _) {});
      ref.read(workReminderProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    // Aktifkan alarm/notifikasi jadwal kerja (ikut status login).
    ref.watch(workReminderProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    ref.listen<AuthStatus>(authProvider.select((state) => state.status), (
      previous,
      next,
    ) {
      if (next == AuthStatus.authenticated &&
          previous != AuthStatus.authenticated) {
        ref.read(pushProvider.notifier).attach();
      }
    });
    ref.listen<PushState>(pushProvider, (_, next) {
      final route = next.pendingRoute;
      if (route != null &&
          ref.read(authProvider).status == AuthStatus.authenticated) {
        ref.read(pushProvider.notifier).consumeRoute();
        router.push(route);
      }
      final message = next.foregroundMessage;
      // Konteks Navigator agar notifikasi tampil di Overlay (atas layar).
      final toastContext =
          router.routerDelegate.navigatorKey.currentContext ??
          _messengerKey.currentContext;
      if (message != null && toastContext != null) {
        ref.read(pushProvider.notifier).consumeMessage();
        showAppSnackBar(toastContext, message);
      }
    });

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'JAHRIS',
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: supportedAppLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
