import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/views/login_view.dart';
import '../features/chat/views/workspace_view.dart';
import '../features/settings/views/update_banner.dart';
import '../data/models/app_preferences.dart';
import '../ui/core/splash_view.dart';
import '../ui/core/profile_image_bytes.dart';
import '../core/migration/device_data.dart';
import '../ui/core/theme/app_theme.dart';
import '../ui/core/window_caption.dart';
import '../data/services/window/window_service.dart';
import 'dependencies.dart';

class BerilyonApp extends StatefulWidget {
  const BerilyonApp({
    super.key,
    required this.dependencies,
    this.showStartupSplash = false,
  });
  final AppDependencies dependencies;
  final bool showStartupSplash;
  @override
  State<BerilyonApp> createState() => _BerilyonAppState();
}

class _BerilyonAppState extends State<BerilyonApp> {
  late final GoRouter _router;
  final WindowService _window = WindowService();
  bool _customFrame = false;

  // Yeni ana sayfa seçiliyken pencerenin kendi başlık şeridi kalkar; yerine
  // uygulamanın kendi çubuğu çizilir. Klasik seçilince eski başlık geri gelir.
  void _syncFrame(bool on) {
    if (on == _customFrame) return;
    _customFrame = on;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _window.setCustomFrame(on),
    );
  }

  Widget _withCaption(Widget body, bool custom) => !custom
      ? body
      : Column(
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: pageOwnsCaption,
              builder: (_, owns, _) =>
                  owns ? const SizedBox.shrink() : WindowStrip(window: _window),
            ),
            Expanded(child: body),
          ],
        );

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
                r'^/(home|chats|friends|groups|(?:chat|group|conversation)/[a-f0-9-]{36}|invite/[a-f0-9]{48})$',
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
              '/chats',
              '/friends',
              '/groups',
              '/chat/:id',
              '/group/:id',
              '/conversation/:id',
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
      title: 'Berilyon',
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
        final custom =
            _window.supported &&
            widget.dependencies.preferences.value.homeStyle == HomeStyle.modern;
        _syncFrame(custom);
        if (widget.showStartupSplash || widget.dependencies.auth.restoring) {
          return _withCaption(const SplashView(), custom);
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
          child: ProfileImagesScope(
            transport: widget.dependencies.api.transport,
            account: widget.dependencies.auth.person?.id,
            child: _withCaption(
              Column(
                children: [
                  UpdateBanner(model: widget.dependencies.updates),
                  Expanded(child: child!),
                ],
              ),
              custom,
            ),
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
      await migrateLegacyDeviceData();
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
      return BerilyonApp(
        dependencies: d,
        showStartupSplash: _showStartupSplash,
      );
    }
    return MaterialApp(
      title: 'Berilyon',
      theme: appTheme(Brightness.light),
      home: SplashView(failed: _failed, onRetry: _load),
    );
  }
}
