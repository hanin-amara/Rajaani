import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/splash_screen.dart';
import 'screens/route_observer.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  ));
  runApp(const Rajja3niApp());
}

class Rajja3niApp extends StatelessWidget {
  const Rajja3niApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rajja3ni',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [routeObserver],
      theme: AppTheme.light,
      home: const SplashScreen(), // app starts here
    );
  }
}
