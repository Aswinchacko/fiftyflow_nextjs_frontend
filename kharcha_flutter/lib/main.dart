import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kharcha_flutter/providers/auth_provider.dart';
import 'package:kharcha_flutter/providers/data_provider.dart';
import 'package:kharcha_flutter/screens/splash_screen.dart';
import 'package:kharcha_flutter/screens/login_screen.dart';
import 'package:kharcha_flutter/screens/register_screen.dart';
import 'package:kharcha_flutter/screens/onboarding_screen.dart';
import 'package:kharcha_flutter/screens/dashboard_screen.dart';
import 'package:kharcha_flutter/screens/transactions_screen.dart';
import 'package:kharcha_flutter/screens/add_expense_screen.dart';
import 'package:kharcha_flutter/screens/settings_screen.dart';
import 'package:kharcha_flutter/utils/app_theme.dart';
import 'package:provider/provider.dart';

TextTheme _buildTextTheme() {
  final base = ThemeData.dark().textTheme;
  final jakarta = GoogleFonts.plusJakartaSansTextTheme(base);
  return jakarta.copyWith(
    // Display / balance amount: -0.04em, weight 800
    displayLarge: jakarta.displayLarge?.copyWith(letterSpacing: -1.6, height: 1.05),
    displayMedium: jakarta.displayMedium?.copyWith(letterSpacing: -1.2, height: 1.05),
    displaySmall: jakarta.displaySmall?.copyWith(letterSpacing: -0.8, height: 1.05),
    // Headings: -0.03em
    headlineLarge: jakarta.headlineLarge?.copyWith(letterSpacing: -0.9, height: 1.2),
    headlineMedium: jakarta.headlineMedium?.copyWith(letterSpacing: -0.72, height: 1.2),
    headlineSmall: jakarta.headlineSmall?.copyWith(letterSpacing: -0.6, height: 1.2),
    // Titles: -0.02em
    titleLarge: jakarta.titleLarge?.copyWith(letterSpacing: -0.4),
    titleMedium: jakarta.titleMedium?.copyWith(letterSpacing: -0.32),
    titleSmall: jakarta.titleSmall?.copyWith(letterSpacing: -0.28),
    // Body
    bodyLarge: jakarta.bodyLarge?.copyWith(letterSpacing: -0.15),
    bodyMedium: jakarta.bodyMedium?.copyWith(letterSpacing: -0.14),
    bodySmall: jakarta.bodySmall?.copyWith(letterSpacing: -0.1),
    // Labels
    labelLarge: jakarta.labelLarge?.copyWith(letterSpacing: -0.1),
    labelMedium: jakarta.labelMedium?.copyWith(letterSpacing: -0.08),
    labelSmall: jakarta.labelSmall?.copyWith(letterSpacing: 0.4),
  );
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Color(0xFF0F0F12),
    systemNavigationBarDividerColor: Colors.transparent,
  ));
  runApp(const KharchaApp());
}

class KharchaApp extends StatelessWidget {
  const KharchaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, DataProvider>(
          create: (ctx) => DataProvider(auth: ctx.read<AuthProvider>()),
          update: (_, auth, prev) => prev ?? DataProvider(auth: auth),
        ),
      ],
      child: _SplashGate(
        child: MaterialApp.router(
          title: 'FiftyFlow',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: AppTheme.bg,
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.accent,
              secondary: AppTheme.accentHover,
              surface: AppTheme.bg,
              error: AppTheme.danger,
              onPrimary: Colors.white,
              onSecondary: Colors.white,
              onSurface: AppTheme.text,
              onError: Colors.white,
            ),
            textTheme: _buildTextTheme(),
          ),
          routerConfig: _router,
        ),
      ),
    );
  }
}

class _SplashGate extends StatefulWidget {
  final Widget child;

  const _SplashGate({required this.child});

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  static bool _splashDoneThisProcess = false;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    if (_splashDoneThisProcess) {
      _showSplash = false;
      return;
    }
    _runSplash();
  }

  Future<void> _runSplash() async {
    final auth = context.read<AuthProvider>();
    await Future.wait([
      Future.delayed(const Duration(milliseconds: 2200)),
      auth.checkAuth(),
    ]);
    if (!mounted) return;
    _splashDoneThisProcess = true;
    setState(() => _showSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_showSplash) {
      return MaterialApp(
        title: 'FiftyFlow',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: AppTheme.bg),
        home: const SplashScreen(),
      );
    }
    return widget.child;
  }
}


final _shellNavigatorKeys = [
  GlobalKey<NavigatorState>(),
  GlobalKey<NavigatorState>(),
  GlobalKey<NavigatorState>(),
  GlobalKey<NavigatorState>(),
];

final _router = GoRouter(
  initialLocation: '/',
  redirect: (context, state) async {
    final auth = context.read<AuthProvider>();
    final isShellRoute = state.matchedLocation == '/' ||
        state.matchedLocation.startsWith('/transactions') ||
        state.matchedLocation.startsWith('/add') ||
        state.matchedLocation.startsWith('/settings');
    // Only block on API for auth/login flows; skip for tab switches (already in shell)
    if (!isShellRoute || !auth.isAuthenticated) {
      await auth.checkAuth();
    }
    if (!context.mounted) return null;

    final isLoggingIn = state.matchedLocation == '/login' || state.matchedLocation == '/register';
    if (!auth.isAuthenticated && !isLoggingIn) return '/login';
    if (auth.isAuthenticated && isLoggingIn) return '/';

    if (auth.isAuthenticated) {
      final location = state.matchedLocation;
      final isShellRoute = location == '/' || location.startsWith('/transactions') || location.startsWith('/add') || location.startsWith('/settings');
      if (isShellRoute) {
        final data = context.read<DataProvider>();
        if (!data.hasInitiallyLoaded) await data.fetchData();
        if (!context.mounted) return null;
        final name = auth.user?['name'] as String?;
        final hasName = name != null && name.trim().isNotEmpty;
        final hasBudget = data.monthlyBudget > 0;
        if (!hasName || !hasBudget) return '/onboarding';
      }
    }
    return null;
  },
  routes: [
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => _DataErrorHandler(child: _MainLayoutShell(navigationShell: navigationShell)),
      branches: [
        StatefulShellBranch(
          navigatorKey: _shellNavigatorKeys[0],
          routes: [GoRoute(path: '/', builder: (_, __) => const DashboardScreen())],
        ),
        StatefulShellBranch(
          navigatorKey: _shellNavigatorKeys[1],
          routes: [GoRoute(path: '/transactions', builder: (_, __) => const TransactionsScreen())],
        ),
        StatefulShellBranch(
          navigatorKey: _shellNavigatorKeys[2],
          routes: [
            GoRoute(
              path: '/add',
              builder: (_, state) {
                final cat = state.uri.queryParameters['category'] ?? state.extra as String?;
                return AddExpenseScreen(initialCategory: (cat != null && ['needs', 'wants', 'savings'].contains(cat)) ? cat : null);
              },
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _shellNavigatorKeys[3],
          routes: [GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen())],
        ),
      ],
    ),
  ],
);

class _DataErrorHandler extends StatefulWidget {
  final Widget child;

  const _DataErrorHandler({required this.child});

  @override
  State<_DataErrorHandler> createState() => _DataErrorHandlerState();
}

class _DataErrorHandlerState extends State<_DataErrorHandler> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DataProvider>().onError = (msg) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: AppTheme.danger));
      };
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _MainLayoutShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _MainLayoutShell({required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: navigationShell,
      bottomNavigationBar: Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 10, top: 10, left: 12, right: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F12).withOpacity(0.9),
          border: Border(top: BorderSide(color: AppTheme.border)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 24, offset: const Offset(0, -4))],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(icon: Icons.home_rounded, label: 'Home', index: 0, navigationShell: navigationShell),
              _NavItem(icon: Icons.receipt_long_rounded, label: 'Transactions', index: 1, navigationShell: navigationShell),
              _NavItem(icon: Icons.add_circle_rounded, label: 'Add', index: 2, navigationShell: navigationShell),
              _NavItem(icon: Icons.settings_rounded, label: 'Settings', index: 3, navigationShell: navigationShell),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final StatefulNavigationShell navigationShell;

  const _NavItem({required this.icon, required this.label, required this.index, required this.navigationShell});

  static const double _itemWidth = 80;
  static const double _itemHeight = 52;

  @override
  Widget build(BuildContext context) {
    final isActive = navigationShell.currentIndex == index;
    return GestureDetector(
      onTap: () => navigationShell.goBranch(index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: _itemWidth,
        height: _itemHeight,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive ? AppTheme.accentGlass : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: isActive ? AppTheme.accentLight : AppTheme.muted),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: isActive ? FontWeight.w600 : FontWeight.w500, color: isActive ? AppTheme.accentLight : AppTheme.muted), overflow: TextOverflow.ellipsis, maxLines: 1),
            ],
          ),
        ),
      ),
    );
  }
}
