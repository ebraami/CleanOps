import 'package:cleanops_admin_web/core/network/admin_api_client.dart';
import 'package:cleanops_admin_web/core/state/admin_session.dart';
import 'package:cleanops_admin_web/core/theme/admin_theme.dart';
import 'package:cleanops_admin_web/screens/applications_screen.dart';
import 'package:cleanops_admin_web/screens/categories_screen.dart';
import 'package:cleanops_admin_web/screens/companies_screen.dart';
import 'package:cleanops_admin_web/screens/login_screen.dart';
import 'package:cleanops_admin_web/screens/overview_screen.dart';
import 'package:cleanops_admin_web/screens/profile_screen.dart';
import 'package:cleanops_admin_web/screens/tickets_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(CleanOpsAdminApp(session: AdminSession(api: AdminApiClient())));
}

class CleanOpsAdminApp extends StatefulWidget {
  const CleanOpsAdminApp({required this.session, super.key});

  final AdminSession session;

  @override
  State<CleanOpsAdminApp> createState() => _CleanOpsAdminAppState();
}

class _CleanOpsAdminAppState extends State<CleanOpsAdminApp> {
  late final GoRouter _router = GoRouter(
    initialLocation: '/admin/login',
    refreshListenable: widget.session,
    redirect: (context, state) {
      final loggedIn = widget.session.isAuthenticated;
      final isLogin = state.matchedLocation == '/admin/login';
      if (!loggedIn && !isLogin) return '/admin/login';
      if (loggedIn && isLogin) return '/admin/overview';
      if (state.matchedLocation == '/') {
        return loggedIn ? '/admin/overview' : '/admin/login';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/admin/login',
        builder: (_, _) => AdminLoginScreen(session: widget.session),
      ),
      GoRoute(
        path: '/admin/overview',
        builder: (_, _) => OverviewScreen(session: widget.session),
      ),
      GoRoute(
        path: '/admin/applications',
        builder: (_, _) => ApplicationsScreen(session: widget.session),
      ),
      GoRoute(
        path: '/admin/companies',
        builder: (_, _) => CompaniesScreen(session: widget.session),
      ),
      GoRoute(
        path: '/admin/categories',
        builder: (_, _) => CategoriesScreen(session: widget.session),
      ),
      GoRoute(
        path: '/admin/tickets',
        builder: (_, _) => TicketsScreen(session: widget.session),
      ),
      GoRoute(
        path: '/admin/profile',
        builder: (_, _) => ProfileScreen(session: widget.session),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'CleanOps Admin Console',
      theme: AdminTheme.light(),
      routerConfig: _router,
    );
  }
}
