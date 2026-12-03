import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'core/services/notification_service.dart';
import 'injection_container.dart' as di;
import 'presentation/cubits/settings_cubit.dart';
import 'presentation/cubits/settings_state.dart';
import 'presentation/cubits/wishlist_cubit.dart';
import 'presentation/pages/home_page.dart';
import 'presentation/pages/detail_page.dart';
import 'presentation/pages/player_page.dart';
import 'presentation/pages/main_page.dart';
import 'presentation/pages/settings_page.dart';
import 'presentation/pages/tv_shows_page.dart';
import 'presentation/pages/tv_show_detail_page.dart';
import 'presentation/pages/rooms_page.dart';
import 'presentation/pages/wishlist_page.dart';
import 'presentation/pages/watch_together_page.dart';
import 'presentation/pages/watch_room_page.dart';
import 'presentation/pages/splash_screen.dart';
import 'presentation/pages/notifications_page.dart';
import 'presentation/widgets/cinematic_backdrop.dart';

import 'core/utils/webview_registry.dart'
    if (dart.library.html) 'core/utils/webview_registry_web.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught async error: $error\n$stack');
    return true;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: const Color(0xFF141414),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.error_outline, color: Color(0xFFD4A843), size: 48),
              SizedBox(height: 12),
              Text(
                'Something went wrong while displaying this screen.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  };

  registerWebViewWeb();
  await EasyLocalization.ensureInitialized();
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('Failed to load .env: $e');
  }
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase already initialized: $e');
  }
  await di.init();
  try {
    await di.sl<NotificationService>().init();
  } catch (e) {
    debugPrint('NotificationService init failed: $e');
  }

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar'), Locale('fr')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (context) => di.sl<SettingsCubit>()),
          BlocProvider(create: (context) => di.sl<WishlistCubit>()),
        ],
        child: const WatchyApp(),
      ),
    ),
  );
}

CustomTransitionPage<void> _buildCinematicDetailPage(
  GoRouterState state,
  Widget child,
) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 600),
    reverseTransitionDuration: const Duration(milliseconds: 550),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: child,
      );
    },
  );
}

final GoRouter _router = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const SplashScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return MainPage(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/', builder: (context, state) => const HomePage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tv_shows',
              builder: (context, state) => const TvShowsPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/rooms',
              builder: (context, state) => const RoomsPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsPage(),
              routes: [
                GoRoute(
                  path: 'wishlist',
                  builder: (context, state) => const WishlistPage(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/detail/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
        final heroArgs = state.extra is DetailHeroArgs
            ? state.extra as DetailHeroArgs
            : null;
        return _buildCinematicDetailPage(
          state,
          DetailPage(movieId: id, heroArgs: heroArgs),
        );
      },
    ),
    GoRoute(
      path: '/tv_detail/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
        final heroArgs = state.extra is DetailHeroArgs
            ? state.extra as DetailHeroArgs
            : null;
        return _buildCinematicDetailPage(
          state,
          TvShowDetailPage(tvShowId: id, heroArgs: heroArgs),
        );
      },
    ),
    GoRoute(
      path: '/player/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
        return PlayerPage(id: id, isMovie: true);
      },
    ),
    GoRoute(
      path: '/player/tv/:id/:s/:e',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
        final s = int.tryParse(state.pathParameters['s'] ?? '') ?? 1;
        final e = int.tryParse(state.pathParameters['e'] ?? '') ?? 1;
        return PlayerPage(id: id, isMovie: false, season: s, episode: e);
      },
    ),
    GoRoute(
      path: '/watch-together/:contentType/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final contentType = state.pathParameters['contentType'] ?? 'movie';
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
        final s = int.tryParse(state.uri.queryParameters['s'] ?? '');
        final e = int.tryParse(state.uri.queryParameters['e'] ?? '');
        final sub = state.uri.queryParameters['sub'];
        final title = state.uri.queryParameters['title'];
        return WatchTogetherPage(
          contentId: id,
          contentType: contentType,
          season: s,
          episode: e,
          subOrDub: sub,
          contentTitle: title,
        );
      },
    ),
    GoRoute(
      path: '/room/:roomId',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) {
        final roomId = state.pathParameters['roomId']!;
        return WatchRoomPage(roomId: roomId);
      },
    ),
    GoRoute(
      path: '/notifications',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const NotificationsPage(),
    ),
  ],
);

class WatchyApp extends StatelessWidget {
  const WatchyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        return MaterialApp.router(
          title: 'Watchy',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: state.themeMode,
          localizationsDelegates: context.localizationDelegates,
          supportedLocales: context.supportedLocales,
          locale:
              context.locale, // Or state.locale if overriding EasyLocalization
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}
