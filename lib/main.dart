import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'components/splash_screen.dart';
import 'services/settings_service.dart';
import 'services/ad_service.dart';
import 'services/support_service.dart';
import 'services/service.dart';
import 'services/notification_service.dart';
import 'components/dua.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SettingsService.init();
  await AdService.initDailyState();
  await SupportService.loadSupportState();
  SupportService.init();
  await NotificationService.init();
  if (SettingsService.notificationsEnabled.value) {
    await NotificationService.scheduleDailyDuaNotification();
  }
  try {
    prophets = await DuaService.fetchProphets();
  } catch (e) {
    debugPrint('Error preloading prophets: $e');
  }
  runApp(const DuaApp());
  if (!kIsWeb) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AdService.initializeAds();
    });
  }
}

class DuaApp extends StatefulWidget {
  const DuaApp({super.key});

  @override
  State<DuaApp> createState() => _DuaAppState();
}

class _DuaAppState extends State<DuaApp> with WidgetsBindingObserver {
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AdService.recordAppOpenStreak();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: SettingsService.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'Dua App',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1F7A5A),
              primary: const Color(0xFF1F7A5A),
              secondary: const Color(0xFFC68B2C),
              surface: const Color(0xFFFFFCF6),
            ),
            scaffoldBackgroundColor: const Color(0xFFFFFCF6),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1F7A5A),
              primary: const Color(0xFF1F7A5A),
              secondary: const Color(0xFFC68B2C),
              surface: const Color(0xFF1E1E1E),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color(0xFF121212),
            useMaterial3: true,
          ),
          themeMode: mode,
          home: const SplashScreen(),
        );
      },
    );
  }
}
