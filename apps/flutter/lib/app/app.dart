import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/views/login_view.dart';
import '../features/chat/views/workspace_view.dart';
import '../features/settings/views/update_banner.dart';
import '../data/models/app_preferences.dart';
import '../ui/core/splash_view.dart';
import '../ui/core/theme/app_theme.dart';
import 'dependencies.dart';

class QubeCordApp extends StatefulWidget {
  const QubeCordApp({
    super.key,
    required this.dependencies,
    this.showStartupSplash = false,
  });
  final AppDependencies dependencies;
  final bool showStartupSplash;
  @override
  State<QubeCordApp> createState() => _QubeCordAppState();
}

class _QubeCordAppState extends State<QubeCordApp> {
  late final GoRouter _router;
  @override
  void initState() {
    super.initState();
    final d = widget.dependencies;
    _router = GoRouter(
      initialLocation: '/home',
      refreshListenable: d.auth,
      redirect: (_, state) {
        final login = state.matchedLocation == '/login';
        if (d.auth.person == null) {
          return login
              ? null
              : Uri(
                  path: '/login',
                  queryParameters: {'from': state.uri.path},
                ).toString();
        }
        if (login) {
          final from = state.uri.queryParameters['from'];
          if (from != null &&
              RegExp(
                r'^/(home|friends|groups|(?:chat|group)/[a-f0-9-]{36}|invite/[a-f0-9]{48})$',
              ).hasMatch(from)) {
            return from;
          }
          return '/home';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (_, _) =>
              LoginView(model: d.auth, testEnvironment: d.config.isLocal),
        ),
        ShellRoute(
          builder: (context, state, child) => WorkspaceHost(
            key: ValueKey(d.auth.person!.id),
            dependencies: d,
            path: state.uri.path,
          ),
          routes: [
            for (final path in [
              '/home',
              '/friends',
              '/groups',
              '/chat/:id',
              '/group/:id',
              '/invite/:token',
            ])
              GoRoute(path: path, builder: (_, _) => const SizedBox.shrink()),
          ],
        ),
      ],
    );
    unawaited(d.auth.initialize());
    unawaited(d.preferencesRepository.initialize());
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.dependencies.preferences,
      widget.dependencies.auth,
    ]),
    builder: (_, _) => MaterialApp.router(
      title: 'QubeCord',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light, widget.dependencies.preferences.value),
      darkTheme: appTheme(
        Brightness.dark,
        widget.dependencies.preferences.value,
      ),
      themeMode: switch (widget.dependencies.preferences.value.theme) {
        AppThemePreference.system => ThemeMode.system,
        AppThemePreference.light => ThemeMode.light,
        AppThemePreference.dark => ThemeMode.dark,
      },
      themeAnimationDuration: widget.dependencies.preferences.value.reduceMotion
          ? Duration.zero
          : kThemeAnimationDuration,
      builder: (context, child) {
        // Oturum geri yüklenirken giriş ekranı yerine yüklenme ekranı görünür.
        if (widget.showStartupSplash || widget.dependencies.auth.restoring) {
          return const SplashView();
        }
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(
              media.textScaler.scale(1) *
                  widget.dependencies.preferences.value.uiScale,
            ),
            disableAnimations:
                media.disableAnimations ||
                widget.dependencies.preferences.value.reduceMotion,
          ),
          child: Column(
            children: [
              UpdateBanner(model: widget.dependencies.updates),
              Expanded(child: child!),
            ],
          ),
        );
      },
      routerConfig: _router,
    ),
  );
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});
  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  AppDependencies? _dependencies;
  bool _failed = false;
  bool _showStartupSplash = true;
  Timer? _splashTimer;
  @override
  void initState() {
    super.initState();
    // Count visible time from the first frame, while services load in parallel.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _splashTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _showStartupSplash = false);
      });
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final config = await resolveServiceConfig();
      if (mounted) setState(() => _dependencies = AppDependencies(config));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    _dependencies?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dependencies case final AppDependencies d) {
      return QubeCordApp(
        dependencies: d,
        showStartupSplash: _showStartupSplash,
      );
    }
    return MaterialApp(
      title: 'QubeCord',
      theme: appTheme(Brightness.light),
      home: SplashView(failed: _failed, onRetry: _load),
    );
  }
}
