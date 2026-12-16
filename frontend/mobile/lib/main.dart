import 'package:clean_ops/core/di/dependency_injection.dart';
import 'package:clean_ops/core/routing/app_router.dart';
import 'package:clean_ops/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  configureDependencies();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const CleanOpsApp());
}

class CleanOpsApp extends StatelessWidget {
  const CleanOpsApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    debugShowCheckedModeBanner: false,
    title: 'CleanOps',
    theme: AppTheme.lightTheme,
    locale: const Locale('en'),
    supportedLocales: const [Locale('en')],
    routerConfig: AppRouter.router,
  );
}
